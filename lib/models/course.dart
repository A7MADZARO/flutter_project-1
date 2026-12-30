import 'note.dart';

const colors = ['Teal', 'Indigo', 'Orange', 'Rose', 'Blue'];

class Course {
  final String id, name, code, instructor, description, color;
  final List<Note> notes = [];

  Course({
    required this.id,
    required this.name,
    required this.code,
    this.instructor = '',
    this.description = '',
    this.color = 'Teal',
  });

  factory Course.fromJson(Map<String, dynamic> json) {
    return Course(
      id: json['id'],
      name: json['name'],
      code: json['code'],
      instructor: json['instructor'] ?? '',
      description: json['description'] ?? '',
      color: json['color'] ?? 'Teal',
    );
  }
}
