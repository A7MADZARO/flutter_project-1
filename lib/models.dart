import 'models/course.dart';
import 'models/note.dart';

export 'models/course.dart';
export 'models/note.dart';

typedef Json = Map<String, dynamic>;

String courseName(List<Course> courses, String courseId) {
  for (final course in courses) {
    if (course.id == courseId) return course.name;
  }
  return '';
}

List<Note> timeline(List<Course> courses) {
  final dated = [
    for (final course in courses)
      for (final entry in course.notes)
        if (entry.eventDate != null) entry,
  ];
  dated.sort((a, b) => a.eventDate!.compareTo(b.eventDate!));
  return dated;
}

/// Keep the server's display order, including courses without notes.
List<Course> buildNotebooks(List<Json> courseRows, List<Json> noteRows) {
  final byId = {for (final row in courseRows) row['id']: Course.fromJson(row)};
  for (final row in noteRows) {
    byId[row['course_id']]?.notes.add(Note.fromJson(row));
  }
  return byId.values.toList();
}

class AiResult {
  final String answer;
  final List<String> sources;
  const AiResult(this.answer, this.sources);
}
