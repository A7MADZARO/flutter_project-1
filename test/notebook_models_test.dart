import 'package:flutter_test/flutter_test.dart';
import 'package:my_courses_notebook/models.dart';

const courses = [
  {'id': 'b', 'name': 'Flutter', 'code': 'CS301'},
  {'id': 'a', 'name': 'Databases', 'code': 'CS302'},
];

Json note(String id, String course, {String? date, bool saved = false}) => {
  'id': id,
  'course_id': course,
  'title': 'Widget Layout',
  'content': 'ترتيب العناصر',
  'category': 'Lecture note',
  'created_at': '2026-12-30T10:00:00Z',
  'event_date': date,
  'is_bookmarked': saved,
};

void main() {
  test('Preserve course order and keep empty notebooks', () {
    final result = buildNotebooks(courses, [note('1', 'a')]);
    expect(result.map((course) => course.id), ['b', 'a']);
    expect(result.first.entries, isEmpty);
    expect(result.last.entries.single.id, '1');
  });

  test('Group interleaved notes by course without reordering them', () {
    final result = buildNotebooks(courses, [
      note('3', 'b'),
      note('2', 'a'),
      note('1', 'b'),
      note('0', 'missing'),
    ]);
    expect(result.first.entries.map((entry) => entry.id), ['3', '1']);
    expect(result.last.entries.single.id, '2');
  });

  test('Refreshing creates independent notebooks without duplicate entries', () {
    final rows = [note('1', 'a')];
    final first = buildNotebooks(courses, rows);
    final next = buildNotebooks(courses, rows);
    first.last.entries.clear();
    expect(next.last.entries.single.id, '1');
  });

  test('Search combines text, category and bookmark filters', () {
    final saved = Entry.fromJson(note('1', 'b', saved: true));
    final other = Entry.fromJson(note('2', 'b'));
    expect(saved.matches('  WIDGET ', 'Lecture note', true), isTrue);
    expect(saved.matches('العناصر', 'All', true), isTrue);
    expect(saved.matches('widget', 'Resource', true), isFalse);
    expect(saved.matches('missing', 'All', true), isFalse);
    expect(other.matches('widget', 'All', true), isFalse);
    expect(other.matches('   ', 'All', false), isTrue);
  });

  test('Timeline sorts across courses without changing notebook order', () {
    final result = buildNotebooks(courses, [
      note('later', 'b', date: '2027-01-02'),
      note('undated', 'b'),
      note('first', 'a', date: '2026-12-31'),
      note('middle', 'b', date: '2027-01-01'),
    ]);
    expect(timeline(result).map((entry) => entry.id), ['first', 'middle', 'later']);
    expect(result.first.entries.map((entry) => entry.id), ['later', 'undated', 'middle']);
    expect(timeline([]), isEmpty);
  });
}
