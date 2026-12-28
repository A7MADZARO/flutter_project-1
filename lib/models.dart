typedef Json = Map<String, dynamic>;

String day(DateTime d) => d.toIso8601String().split('T').first;

List<Entry> timeline(List<Course> courses) =>
    courses.expand((c) => c.entries).where((e) => e.eventDate != null).toList()
      ..sort((a, b) => a.eventDate!.compareTo(b.eventDate!));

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
    final term = search.trim().toLowerCase();
    return (!onlyBookmarks || bookmarked) &&
        (filter == 'All' || filter == type) &&
        (title.toLowerCase().contains(term) || content.toLowerCase().contains(term));
  }
}
