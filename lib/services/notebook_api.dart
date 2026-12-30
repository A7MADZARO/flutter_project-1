import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../models.dart';

const project = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://ebixyqrafcfxgfvwutkb.supabase.co',
);
const publicKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_h4U1HS9GzBPN4iCDW7Mn_w_Px2L_asj',
);
const bucket = 'notebook-images';

class Problem implements Exception {
  final String message;
  final int status;
  const Problem(this.message, [this.status = 0]);
  @override
  String toString() => message;
}

// Supabase manages refresh and sign-out. Keep the session in the same secure store.
class SessionStorage extends sb.LocalStorage {
  static const _storage = FlutterSecureStorage();
  String get _key => 'notebook.session.${Uri.parse(project).host}';

  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: _key);
  @override
  Future<String?> accessToken() async {
    final saved = await _storage.read(key: _key);
    if (saved == null) return null;
    try {
      final session = jsonDecode(saved) as Json;
      // Older installs stored the session without the SDK's token_type field.
      session['token_type'] ??= 'bearer';
      return jsonEncode(session);
    } on FormatException {
      await removePersistedSession();
      return null;
    } on TypeError {
      await removePersistedSession();
      return null;
    }
  }

  @override
  Future<void> persistSession(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}

class NotebookApi extends ChangeNotifier {
  final sb.SupabaseClient _supabase;
  late final StreamSubscription<sb.AuthState> _authChanges;
  NotebookApi(this._supabase) {
    _authChanges = _supabase.auth.onAuthStateChange.listen(
      (_) => notifyListeners(),
      onError: (Object error) => notifyListeners(),
    );
  }

  @override
  void dispose() {
    _authChanges.cancel();
    super.dispose();
  }

  String? get uid => _supabase.auth.currentUser?.id;
  String get email => _supabase.auth.currentUser?.email ?? '';
  String get name =>
      _supabase.auth.currentUser?.userMetadata?['full_name']?.toString() ?? email.split('@').first;

  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(const Duration(seconds: 30));
    } on sb.AuthException catch (e) {
      final status = int.tryParse(e.statusCode ?? '') ?? 0;
      if (status == 429) {
        throw const Problem('Too many attempts. Please wait before retrying.', 429);
      }
      const messages = {
        'email_not_confirmed': 'Confirm your email before signing in.',
        'weak_password': 'Choose a stronger password.',
        'user_already_exists': 'This email is registered. Try signing in.',
        'email_exists': 'This email is registered. Try signing in.',
        'invalid_credentials': 'Check your email and password.',
      };
      throw Problem(messages[e.code] ?? 'Authentication failed. Try again.', status);
    } on sb.PostgrestException catch (e) {
      if (e.code == '42501') throw const Problem('Access denied for this account.', 403);
      if (e.code == 'PGRST116') {
        throw const Problem('Item unavailable. Refresh and try again.', 404);
      }
      if (e.code == '23503') {
        throw const Problem('The course no longer exists. Refresh your list.', 409);
      }
      throw const Problem('Could not complete the request. Refresh and try again.');
    } on sb.StorageException catch (e) {
      final status = int.tryParse(e.statusCode ?? '') ?? 0;
      throw Problem(
        status == 413 ? 'Maximum image size is 3 MB.' : 'Image request failed. Try again.',
        status,
      );
    } on sb.FunctionException catch (e) {
      const messages = {
        401: 'Sign in again to use the assistant.',
        403: 'Sign in again to use the assistant.',
        404: 'The entry or assistant is unavailable. Refresh and try again.',
        413: 'Choose a shorter note (up to 6,000 characters).',
        429: 'Too many requests. Wait a moment before trying again.',
        503: 'Assistant unavailable. Check the server configuration.',
      };
      throw Problem(
        messages[e.status] ?? 'Could not reach the assistant. Try again later.',
        e.status,
      );
    } on TimeoutException {
      throw const Problem('Connection timed out. Refresh before retrying.');
    }
  }

  Future<void> authenticate(String email, String password, {String? fullName}) => _run(() async {
    if (fullName == null) {
      await _supabase.auth.signInWithPassword(email: email.trim(), password: password);
    } else {
      final result = await _supabase.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName.trim()},
      );
      if (result.session == null) {
        throw const Problem('Check your email to confirm registration, then sign in.');
      }
    }
  });

  Future<AiResult> assist(String action, {String? question, String? courseId, String? entryId}) =>
      _run(() async {
        final owner = uid;
        if (owner == null) throw const Problem('Sign in again.');
        final response = await _supabase.functions.invoke(
          'notebook-ai',
          body: {
            'action': action,
            if (question != null) 'question': question.trim(),
            if (courseId != null) 'courseId': courseId,
            if (entryId != null) 'entryId': entryId,
            'offsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
          },
        );
        if (uid != owner) throw const Problem('Account changed.');
        final data = response.data as Json;
        return AiResult(data['answer'] as String, List<String>.from(data['sources']));
      });

  Future<void> logout() => _run(() => _supabase.auth.signOut(scope: sb.SignOutScope.local));

  Future<List<Json>> _rows(String table, String? courseId) async {
    const size = 250;
    final rows = <Json>[];
    final owner = uid;
    if (owner == null) throw const Problem('Sign in again.');
    while (true) {
      var query = _supabase.from(table).select();
      if (courseId != null) {
        final column = table == 'courses' ? 'id' : 'course_id';
        query = query.eq(column, courseId);
      }
      final batch = await query
          .order('created_at', ascending: false)
          .order('id', ascending: true)
          .range(rows.length, rows.length + size - 1);
      if (owner != uid) throw const Problem('Account changed.');
      rows.addAll(batch);
      if (batch.length < size) return rows;
    }
  }

  Future<List<Course>> load({String? courseId}) => _run(() async {
    // Start both reads together. Results stay in the same order as the requests.
    final results = await Future.wait([_rows('courses', courseId), _rows('notes', courseId)]);
    final courses = results[0];
    final notes = results[1];
    if (courseId != null && courses.isEmpty) {
      throw const Problem('The course no longer exists. Refresh your list.', 404);
    }
    return buildNotebooks(courses, notes);
  });

  Future<Json> write(String table, Json? values, [String? id]) => _run<Json>(() async {
    if (uid == null) throw const Problem('Sign in again.');
    if (table != 'courses' && table != 'notes') {
      throw const Problem('Invalid table.');
    }
    final query = _supabase.from(table);
    if (id == null) {
      if (values == null) throw const Problem('Missing row id.');
      return await query.insert(values).select().single();
    }
    if (values == null) {
      return await query.delete().eq('id', id).select().single();
    }
    return await query.update(values).eq('id', id).select().single();
  });

  String _path(String path) {
    final owner = uid;
    if (owner == null ||
        !path.startsWith('$owner/') ||
        path.contains('..') ||
        !RegExp(r'^[a-zA-Z0-9_./-]+$').hasMatch(path)) {
      throw const Problem('Invalid image path.');
    }
    return path;
  }

  Future<Uint8List> image(String path) =>
      _run(() => _supabase.storage.from(bucket).download(_path(path)));

  Future<String> upload(Uint8List bytes) => _run(() async {
    final type = imageType(bytes);
    final random = Random.secure();
    const hex = '0123456789abcdef';
    String file = '';
    for (int i = 0; i < 32; i++) {
      file += hex[random.nextInt(16)];
    }
    final path = _path('$uid/$file.$type');
    await _supabase.storage
        .from(bucket)
        .uploadBinary(path, bytes, fileOptions: sb.FileOptions(contentType: 'image/$type'));
    return path;
  });

  Future<void> removeImage(String path) => _run(() async {
    await _supabase.storage.from(bucket).remove([_path(path)]);
  });
}

String imageType(Uint8List data) {
  if (data.length > 3145728) throw const Problem('Maximum image size is 3 MB.');
  if (data.length >= 12) {
    if (data[0] == 255 && data[1] == 216 && data[2] == 255) return 'jpeg';
    if (data[0] == 137 && String.fromCharCodes(data.sublist(1, 4)) == 'PNG') {
      return 'png';
    }
    if (String.fromCharCodes(data.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(data.sublist(8, 12)) == 'WEBP') {
      return 'webp';
    }
  }
  throw const Problem('Please select a JPEG, PNG or WebP image.');
}
