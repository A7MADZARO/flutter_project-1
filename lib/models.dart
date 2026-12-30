typedef Json = Map<String, dynamic>;

String day(DateTime d) => d.toIso8601String().split('T').first;

List<Entry> timeline(List<Course> courses) {
  final dated = [
    for (final course in courses)
      for (final entry in course.entries)
        if (entry.eventDate != null) entry,
  ];
  dated.sort((a, b) => a.eventDate!.compareTo(b.eventDate!));
  return dated;
}

/// Keep the server's display order, including courses without notes.
List<Course> buildNotebooks(List<Json> courseRows, List<Json> noteRows) {
  final byId = {for (final row in courseRows) row['id']: Course.fromJson(row)};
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
  Course.fromJson(Json j)
    : id = j['id'],
      name = j['name'],
      code = j['code'],
      instructor = j['instructor'] ?? '',
      description = j['description'] ?? '',
      color = j['color'] ?? 'Teal';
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
  Entry.fromJson(Json j)
    : id = j['id'],
      courseId = j['course_id'],
      title = j['title'],
      content = j['content'],
      type = j['category'],
      attachment = j['attachment_path'],
      bookmarked = j['is_bookmarked'] ?? false,
      createdAt = DateTime.parse(j['created_at']).toLocal(),
      eventDate = DateTime.tryParse(j['event_date'] ?? '');
  bool matches(String search, String filter, bool onlyBookmarks) {
    if (onlyBookmarks && !bookmarked) return false;
    if (filter != 'All' && filter != type) return false;

    final term = search.trim().toLowerCase();
    if (term.isEmpty) return true;
    return title.toLowerCase().contains(term) || content.toLowerCase().contains(term);
  }
}
