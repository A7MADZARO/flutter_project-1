import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:my_courses_notebook/pages/entry_details_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_courses_notebook/main.dart';
import 'package:my_courses_notebook/models.dart';
import 'package:my_courses_notebook/services/notebook_api.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

final course = {'id': 'one', 'name': 'Computer Science', 'code': 'CS'};
Json note(String date) => {
  'id': 'n',
  'course_id': 'one',
  'category': 'Lecture note',
  'title': 'Arabic',
  'content': 'ملاحظات',
  'created_at': '2026-01-01T00:00:00Z',
  'is_bookmarked': true,
  'event_date': date,
};

class TestApi implements NotebookApi {
  final _changes = StreamController<void>.broadcast();
  TestApi({this.uid}) {
    addTearDown(_changes.close);
  }

  @override
  Stream<void> get authChanges => _changes.stream;

  @override
  String? uid;
  @override
  String email = '';
  @override
  String name = '';
  final writes = <Json>[];
  bool fail = false;
  String? scope, requested;
  @override
  Future<AiResult> assist(
    String action, {
    String? question,
    String? courseId,
    String? entryId,
  }) async {
    scope = courseId;
    requested = entryId;
    if (fail) throw const Problem('Too many requests.');
    if (question == 'Unknown') return const AiResult('', []);
    return const AiResult('Sample result', ['n']);
  }

  @override
  Future<void> authenticate(
    String email,
    String password, {
    String? fullName,
  }) async {
    if (fail) throw const Problem('Check your email and password.');
    this.email = email;
    name = fullName ?? 'Student';
    uid = 'test';
    _changes.add(null);
  }

  @override
  Future<void> logout() async {
    uid = null;
    _changes.add(null);
  }

  @override
  Future<List<Course>> load({String? courseId}) async {
    loads.add(courseId);
    final item = Course.fromJson(course);
    item.notes.add(Note.fromJson(note('2027-01-05')));
    return [item];
  }

  final loads = <String?>[];

  @override
  Future<Json> write(String table, Json? values, [String? id]) async {
    if (fail) throw const Problem('Save failed.');
    final row = {
      'id': id ?? 'new',
      if (table == 'notes') 'created_at': '2026-01-02T00:00:00Z',
      ...?values,
    };
    writes.add(row);
    return row;
  }

  @override
  Future<Uint8List> image(String path) async => throw UnimplementedError();
  @override
  Future<String> upload(Uint8List bytes) async => throw UnimplementedError();
  @override
  Future<void> removeImage(String path) async => throw UnimplementedError();
}

void main() {
  testWidgets('Refreshing a notebook requests only the open course', (t) async {
    final api = TestApi(uid: 'student');
    await t.pumpWidget(MyApp(api: api));
    await t.pumpAndSettle();
    await t.tap(find.text('Computer Science'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Refresh'));
    await t.pumpAndSettle();
    expect(api.loads, [null, 'one']);
    expect(find.text('Arabic'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(api.loads, [null, 'one', null]);
  });

  testWidgets('Ask a course, handle insufficient context and open a source', (
    t,
  ) async {
    final api = TestApi(uid: 'test');
    await t.pumpWidget(MyApp(api: api));
    await t.pumpAndSettle();
    await t.tap(find.text('Computer Science'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Ask this course'));
    await t.pumpAndSettle();
    Future<void> ask(String text) async {
      await t.enterText(find.byKey(const ValueKey('question')), text);
      await t.tap(find.text('Ask Gemini'));
      await t.pumpAndSettle();
    }

    await ask('Unknown');
    expect(find.textContaining('not enough'), findsOneWidget);
    api.fail = true;
    await ask('Example');
    expect(find.text('Too many requests.'), findsOneWidget);
    api.fail = false;
    await ask('Last lecture?');
    expect(api.scope, 'one');
    expect(find.text('Sample result'), findsOneWidget);
    await t.ensureVisible(find.text('Arabic'));
    await t.pumpAndSettle();
    await t.tap(find.text('Arabic'));
    await t.pumpAndSettle();
    expect(find.text('Summarize'), findsOneWidget);
    expect(find.text('Organize'), findsOneWidget);
  });
  testWidgets('Draft changes require explicit approval', (t) async {
    final api = TestApi(uid: 'test');
    final entry = (await api.load()).first.notes.first;
    await t.pumpWidget(MaterialApp(home: Details(api, entry)));
    await t.tap(find.text('Summarize'));
    await t.pumpAndSettle();
    await t.tap(find.text('Generate summary'));
    await t.pumpAndSettle();
    expect(api.requested, entry.id);
    expect(api.writes, isEmpty);
    await t.tap(find.text('Replace original'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(api.writes, isEmpty);
    await t.tap(find.text('Replace original'));
    await t.pumpAndSettle();
    await t.tap(find.text('Replace'));
    await t.pumpAndSettle();
    expect(api.writes.single['content'], 'Sample result');
    expect(entry.content, 'Sample result');
  });

  test('Read an existing secure session and clear it on logout', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final storage = SessionStorage();
    await storage.persistSession(jsonEncode({'access_token': 'test-token'}));
    expect(await storage.hasAccessToken(), isTrue);
    final session = jsonDecode((await storage.accessToken())!);
    expect(session['token_type'], 'bearer');
    expect(session['access_token'], 'test-token');
    await storage.removePersistedSession();
    expect(await storage.hasAccessToken(), isFalse);
  });

  test(
    'The Supabase client blocks signed-out reads, writes and images',
    () async {
      final client = SupabaseClient('https://example.com', 'test');
      final api = NotebookApi(client);
      try {
        expect(api.uid, isNull);
        await expectLater(api.load(), throwsA(isA<Problem>()));
        await expectLater(api.write('notes', {}), throwsA(isA<Problem>()));
        await expectLater(
          api.image('other/file.jpeg'),
          throwsA(isA<Problem>()),
        );
      } finally {
        await client.dispose();
      }
    },
  );

  test('Search, filter, bookmarks and timeline', () {
    final c = Course.fromJson(course);
    c.notes.addAll([
      Note.fromJson(note('2027-03-03')),
      Note.fromJson(note('2027-01-05')),
    ]);
    expect(c.notes.first.matches('arab', 'All', true), true);
    expect(c.notes.first.matches('ملاحظات', 'Lecture note', false), true);
    expect(c.notes.first.matches('', 'Resource', true), false);
    expect(day(timeline([c]).first.eventDate!), '2027-01-05');
  });
  testWidgets('Form validation, sign in, open notebook and sign out', (
    t,
  ) async {
    final api = TestApi();
    await t.pumpWidget(MyApp(api: api));
    await t.pumpAndSettle();
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);
    await t.enterText(
      find.byKey(const ValueKey('email')),
      'student@example.com',
    );
    await t.enterText(find.byKey(const ValueKey('password')), 'pass');
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    expect(find.text('My Courses'), findsOneWidget);
    await t.tap(find.text('Computer Science'));
    await t.pumpAndSettle();
    expect(find.text('ملاحظات'), findsOneWidget);
    await t.tap(find.text('New entry'));
    await t.pumpAndSettle();
    expect(find.text('Add entry'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Profile'));
    await t.pumpAndSettle();
    await t.tap(find.text('Sign out'));
    await t.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });
  testWidgets(
    'Retry a failed save and show the returned note without reloading',
    (t) async {
      final api = TestApi(uid: 'student');
      await t.pumpWidget(MyApp(api: api));
      await t.pumpAndSettle();
      await t.tap(find.text('Computer Science'));
      await t.pumpAndSettle();
      await t.tap(find.text('New entry'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('Title')), 'New lecture');
      await t.enterText(find.byKey(const ValueKey('Content')), 'Navigation');
      await t.scrollUntilVisible(
        find.text('Save'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      api.fail = true;
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('Save failed.'), findsOneWidget);
      expect(api.writes, isEmpty);
      api.fail = false;
      await t.ensureVisible(find.text('Save'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.text('New lecture'), findsOneWidget);
      expect(api.writes.single['course_id'], 'one');
      expect(api.loads, [null]);
    },
  );

  testWidgets('Editing a course preserves its notes and replaces its card', (
    t,
  ) async {
    final api = TestApi(uid: 'student');
    await t.pumpWidget(MyApp(api: api));
    await t.pumpAndSettle();
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Edit course'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('Course name')), 'Mobile');
    await t.scrollUntilVisible(
      find.text('Save'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(api.writes.single['id'], 'one');
    expect(find.text('Computer Science'), findsNothing);
    await t.tap(find.text('Mobile'));
    await t.pumpAndSettle();
    expect(find.text('Arabic'), findsOneWidget);
  });

  testWidgets('Register and save a course', (t) async {
    final api = TestApi();
    await t.pumpWidget(MyApp(api: api));
    await t.pumpAndSettle();
    await t.tap(find.text('Create an account'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('Full name')), 'Test Student');
    await t.enterText(find.byKey(const ValueKey('email')), 'test@example.com');
    await t.enterText(find.byKey(const ValueKey('password')), 'test12345');
    await t.ensureVisible(find.text('Create account'));
    await t.tap(find.text('Create account'));
    await t.pumpAndSettle();
    await t.tap(find.text('New course'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('Course name')), 'Flutter');
    await t.enterText(find.byKey(const ValueKey('Course code')), 'CS301');
    await t.scrollUntilVisible(
      find.text('Save'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('My Courses'), findsOneWidget);
    expect(find.text('Flutter'), findsOneWidget);
    expect(api.name, 'Test Student');
    expect(api.writes.single['code'], 'CS301');
  });
  testWidgets('An active session opens courses directly', (t) async {
    await t.pumpWidget(MyApp(api: TestApi(uid: 'existing')));
    await t.pumpAndSettle();
    expect(find.text('My Courses'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
  });
  testWidgets('Expired session clears the navigation stack', (t) async {
    final api = TestApi(uid: 'existing');
    await t.pumpWidget(MyApp(api: api));
    await t.pumpAndSettle();
    await t.tap(find.text('Computer Science'));
    await t.pumpAndSettle();
    await api.logout();
    await t.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Computer Science'), findsNothing);
  });
  testWidgets('Invalid credentials keep the sign-in form open', (t) async {
    await t.pumpWidget(MyApp(api: TestApi()..fail = true));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('email')), 'test@example.com');
    await t.enterText(find.byKey(const ValueKey('password')), 'invalid');
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    expect(find.text('Check your email and password.'), findsOneWidget);
    expect(find.text('My Courses'), findsNothing);
  });
  test('Image validation rejects invalid data and oversize files', () {
    expect(() => imageType(Uint8List(3145729)), throwsA(isA<Problem>()));
    expect(() => imageType(Uint8List(8)), throwsA(isA<Problem>()));
    final jpeg = Uint8List(12)..setAll(0, [255, 216, 255]);
    expect(imageType(jpeg), 'jpeg');
  });
  test('Course color, code and entry attachment are preserved', () {
    final item = Course.fromJson({...course, 'color': 'Rose'});
    final entry = Note.fromJson({
      ...note('2027-02-03'),
      'attachment_path': 'a/1.jpeg',
    });
    expect(item.code, 'CS');
    expect(item.color, 'Rose');
    expect(entry.bookmarked, isTrue);
    expect(entry.attachment, 'a/1.jpeg');
    expect(day(entry.eventDate!), '2027-02-03');
  });
}
