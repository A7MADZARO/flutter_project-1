import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_courses_notebook/services/notebook_api.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

// Exercise the real Supabase query builder against an isolated loopback server.
class _StudentApi extends NotebookApi {
  _StudentApi(super.client);

  @override
  String get uid => 'student';
}

void main() {
  late HttpServer server;
  late SupabaseClient client;
  late _StudentApi api;
  late List<Uri> requests;
  late int noteCount;
  late bool missing;

  setUp(() async {
    requests = [];
    noteCount = 0;
    missing = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final uri = request.uri;
      requests.add(uri);
      final offset = int.parse(uri.queryParameters['offset'] ?? '0');
      final limit = int.parse(uri.queryParameters['limit'] ?? '250');
      final rows = [
        if (uri.path.endsWith('/courses') && !missing)
          {'id': 'one', 'name': 'Flutter', 'code': 'CS301'},
        if (uri.path.endsWith('/notes'))
          for (var i = offset; i < noteCount && i < offset + limit; i++)
            {
              'id': 'note-$i',
              'course_id': 'one',
              'title': 'Lecture $i',
              'content': 'Layouts',
              'category': 'Lecture note',
              'created_at': '2026-01-01T00:00:00Z',
            },
      ];
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(rows));
      await request.response.close();
    });
    client = SupabaseClient('http://127.0.0.1:${server.port}', 'local-test');
    api = _StudentApi(client);
  });

  tearDown(() async {
    api.dispose();
    await client.dispose();
    await server.close(force: true);
  });

  test('Only the requested course and its notes are fetched on every page', () async {
    noteCount = 251;
    final course = (await api.load(courseId: 'one')).single;
    expect(course.entries, hasLength(251));
    expect(course.entries.last.id, 'note-250');
    final courses = requests.singleWhere((r) => r.path.endsWith('/courses'));
    expect(courses.queryParameters['id'], 'eq.one');
    final pages = requests.where((r) => r.path.endsWith('/notes'));
    expect(pages.map((r) => r.queryParameters['offset']), ['0', '250']);
    for (final page in pages) {
      expect(page.queryParameters['course_id'], 'eq.one');
    }
  });

  test('The overview still loads all courses and includes empty notebooks', () async {
    final course = (await api.load()).single;
    expect(course.entries, isEmpty);
    expect(requests, hasLength(2));
    for (final uri in requests) {
      expect(uri.queryParameters.containsKey('course_id'), isFalse);
      expect(uri.queryParameters.containsKey('id'), isFalse);
    }
  });

  test('A removed course returns a controlled error instead of StateError', () async {
    missing = true;
    await expectLater(
      api.load(courseId: 'one'),
      throwsA(isA<Problem>().having((e) => e.status, 'status', 404)),
    );
    expect(await api.load(), isEmpty);
  });
}
