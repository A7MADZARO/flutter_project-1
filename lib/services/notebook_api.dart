import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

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
  static Problem fromError(Object e) {
    if (e is Problem) return e;
    if (e is sb.AuthException) {
      final status = int.tryParse(e.statusCode ?? '') ?? 0;
      if (status == 429) {
        return const Problem('Too many attempts. Please wait before retrying.', 429);
      }
      const messages = {
        'email_not_confirmed': 'Confirm your email before signing in.',
        'weak_password': 'Choose a stronger password.',
        'user_already_exists': 'This email is registered. Try signing in.',
        'email_exists': 'This email is registered. Try signing in.',
        'invalid_credentials': 'Check your email and password.',
      };
      return Problem(messages[e.code] ?? 'Authentication failed. Try again.', status);
    }
    if (e is sb.PostgrestException) {
      const errors = {
        '42501': Problem('Access denied for this account.', 403),
        'PGRST116': Problem('Item unavailable. Refresh and try again.', 404),
        '23503': Problem('The course no longer exists. Refresh your list.', 409),
      };
      return errors[e.code] ??
          const Problem('Could not complete the request. Refresh and try again.');
    }
    if (e is sb.StorageException) {
      final status = int.tryParse(e.statusCode ?? '') ?? 0;
      return Problem(
        status == 413 ? 'Maximum image size is 3 MB.' : 'Image request failed. Try again.',
        status,
      );
    }
    if (e is sb.FunctionException) {
      const messages = {
        401: 'Sign in again to use the assistant.',
        403: 'Sign in again to use the assistant.',
        404: 'The entry or assistant is unavailable. Refresh and try again.',
        413: 'Choose a shorter note (up to 6,000 characters).',
        429: 'Too many requests. Wait a moment before trying again.',
        503: 'Assistant unavailable. Check the server configuration.',
      };
      final message = messages[e.status] ?? 'Could not reach the assistant. Try again later.';
      return Problem(message, e.status);
    }
    if (e is TimeoutException) {
      return const Problem('Connection timed out. Refresh before retrying.');
    }
    return const Problem('Something went wrong. Try again.');
  }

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
    } catch (error) {
      if (error is! FormatException && error is! TypeError) rethrow;
      await removePersistedSession();
      return null;
    }
  }

  @override
  Future<void> persistSession(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}

class NotebookApi {
  final sb.SupabaseClient _supabase;
  NotebookApi(this._supabase);

  Stream<void> get authChanges => _supabase.auth.onAuthStateChange;
  String? get uid => _supabase.auth.currentUser?.id;
  String get email => _supabase.auth.currentUser?.email ?? '';
  String get name =>
      _supabase.auth.currentUser?.userMetadata?['full_name']?.toString() ?? email.split('@').first;

  String _requireUser() => uid ?? (throw const Problem('Sign in again.'));

  static const _timeout = Duration(seconds: 30);

  Future<void> authenticate(String email, String password, {String? fullName}) async {
    if (fullName == null) {
      await _supabase.auth
          .signInWithPassword(email: email.trim(), password: password)
          .timeout(_timeout);
    } else {
      final result = await _supabase.auth
          .signUp(email: email.trim(), password: password, data: {'full_name': fullName.trim()})
          .timeout(_timeout);
      if (result.session == null) {
        throw const Problem('Check your email to confirm registration, then sign in.');
      }
    }
  }

  Future<AiResult> assist(
    String action, {
    String? question,
    String? courseId,
    String? entryId,
  }) async {
    final owner = _requireUser();
    final response = await _supabase.functions
        .invoke(
          'notebook-ai',
          body: {
            'action': action,
            if (question != null) 'question': question.trim(),
            if (courseId != null) 'courseId': courseId,
            if (entryId != null) 'entryId': entryId,
            'offsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
          },
        )
        .timeout(_timeout);
    if (uid != owner) throw const Problem('Account changed.');
    final data = response.data as Json;
    return AiResult(data['answer'] as String, List<String>.from(data['sources']));
  }

  Future<void> logout() => _supabase.auth.signOut(scope: sb.SignOutScope.local).timeout(_timeout);

  Future<List<Json>> _rows(String table, String? courseId) async {
    const size = 250;
    final rows = <Json>[];
    final owner = _requireUser();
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

  Future<List<Course>> load({String? courseId}) => _loadCourses(courseId).timeout(_timeout);

  Future<List<Course>> _loadCourses(String? courseId) async {
    final owner = _requireUser();
    final courses = await _rows('courses', courseId);
    if (courseId != null && courses.isEmpty) {
      throw const Problem('The course no longer exists. Refresh your list.', 404);
    }
    if (uid != owner) throw const Problem('Account changed.');
    final notes = await _rows('notes', courseId);
    if (uid != owner) throw const Problem('Account changed.');
    return buildNotebooks(courses, notes);
  }

  Future<Json> write(String table, Json? values, [String? id]) async {
    _requireUser();
    if (table != 'courses' && table != 'notes') throw const Problem('Invalid table.');
    final query = _supabase.from(table);
    try {
      if (id == null) {
        if (values == null) throw const Problem('Missing row id.');
        return await query.insert(values).select().single().timeout(_timeout);
      }
      if (values == null) {
        return await query.delete().eq('id', id).select().single().timeout(_timeout);
      }
      return await query.update(values).eq('id', id).select().single().timeout(_timeout);
    } catch (e) {
      // Image cleanup needs the status of a rejected write.
      throw Problem.fromError(e);
    }
  }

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

  Future<Uint8List> image(String path) async {
    return await _supabase.storage.from(bucket).download(_path(path)).timeout(_timeout);
  }

  Future<String> upload(Uint8List bytes) async {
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
        .uploadBinary(path, bytes, fileOptions: sb.FileOptions(contentType: 'image/$type'))
        .timeout(_timeout);
    return path;
  }

  Future<void> removeImage(String path) async {
    await _supabase.storage.from(bucket).remove([_path(path)]).timeout(_timeout);
  }
}

String imageType(Uint8List data) {
  if (data.length > 3145728) throw const Problem('Maximum image size is 3 MB.');
  if (data.length >= 12) {
    if (data[0] == 255 && data[1] == 216 && data[2] == 255) return 'jpeg';
    final header = String.fromCharCodes(data, 0, 12);
    if (header.startsWith('\x89PNG')) return 'png';
    if (header.startsWith('RIFF') && header.endsWith('WEBP')) return 'webp';
  }
  throw const Problem('Please select a JPEG, PNG or WebP image.');
}
