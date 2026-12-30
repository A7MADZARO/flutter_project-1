const types = ['Lecture note', 'Important date', 'Announcement', 'Resource', 'General note'];

String day(DateTime d) => d.toIso8601String().split('T').first;

class Note {
  final String id, courseId, title, category;
  String content;
  final String? attachment;
  final DateTime createdAt;
  final DateTime? eventDate;
  final bool bookmarked;

  Note({
    required this.id,
    required this.courseId,
    required this.title,
    required this.content,
    required this.category,
    required this.createdAt,
    this.eventDate,
    this.attachment,
    this.bookmarked = false,
  });

  factory Note.fromJson(Map<String, dynamic> json) {
    return Note(
      id: json['id'],
      courseId: json['course_id'],
      title: json['title'],
      content: json['content'],
      category: json['category'],
      attachment: json['attachment_path'],
      bookmarked: json['is_bookmarked'] ?? false,
      createdAt: DateTime.parse(json['created_at']).toLocal(),
      eventDate: DateTime.tryParse(json['event_date'] ?? ''),
    );
  }

  bool matches(String search, String filter, bool onlyBookmarks) {
    if (onlyBookmarks && !bookmarked) return false;
    if (filter != 'All' && filter != category) return false;

    final term = search.trim().toLowerCase();
    return title.toLowerCase().contains(term) || content.toLowerCase().contains(term);
  }
}
