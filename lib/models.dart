typedef Json = Map<String, dynamic>;

String day(DateTime d) => d.toIso8601String().split('T').first;

String courseName(List<Course> courses, String courseId) {
  for (final course in courses) {
    if (course.id == courseId) return course.name;
  }
  return '';
}

List<Entry> timeline(List<Course> courses) {
  final List<Entry> dated = [];
  for (final course in courses) {
    for (final entry in course.entries) {
      if (entry.eventDate != null) dated.add(entry);
    }
  }
  dated.sort((a, b) => a.eventDate!.compareTo(b.eventDate!));
  return dated;
}

/// Keep the server's display order, including courses without notes.
List<Course> buildNotebooks(List<Json> courseRows, List<Json> noteRows) {
  final Map<String, Course> byId = {};
  for (final row in courseRows) {
    final course = Course.fromJson(row);
    byId[course.id] = course;
  }

  for (final row in noteRows) {
    final course = byId[row['course_id']];
    // A course can disappear between the two independent reads.
    if (course != null) course.entries.add(Entry.fromJson(row));
  }
  return byId.values.toList();
}

const colors = ['Teal', 'Indigo', 'Orange', 'Rose', 'Blue'];

class Course {
  final String id, name, code, instructor, description, color;
  final List<Entry> entries = [];
  Course.fromJson(Json row)
    : id = row['id'],
      name = row['name'],
      code = row['code'],
      instructor = row['instructor'] ?? '',
      description = row['description'] ?? '',
      color = row['color'] ?? 'Teal';
}

const types = ['Lecture note', 'Important date', 'Announcement', 'Resource', 'General note'];

class AiResult {
  final String answer;
  final List<String> sources;
  const AiResult(this.answer, this.sources);
}

class Entry {
  final String id, courseId, title, type;
  String content;
  final String? attachment;
  final DateTime createdAt;
  final DateTime? eventDate;
  final bool bookmarked;
  Entry.fromJson(Json row)
    : id = row['id'],
      courseId = row['course_id'],
      title = row['title'],
      content = row['content'],
      type = row['category'],
      attachment = row['attachment_path'],
      bookmarked = row['is_bookmarked'] ?? false,
      createdAt = DateTime.parse(row['created_at']).toLocal(),
      eventDate = DateTime.tryParse(row['event_date'] ?? '');

  bool matches(String search, String filter, bool onlyBookmarks) {
    if (onlyBookmarks && !bookmarked) return false;
    if (filter != 'All' && filter != type) return false;

    final term = search.trim().toLowerCase();
    if (term.isEmpty) return true;
    return title.toLowerCase().contains(term) || content.toLowerCase().contains(term);
  }
}
