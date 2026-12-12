import 'package:flutter/material.dart';

class Course {
  String name, code, instructor, description;
  String importance, color;
  bool favorite;
  List<Entry> entries;

  Course(this.name, this.code, this.instructor, this.description,
      this.importance, {this.favorite = false, this.color = 'Teal', List<Entry>? entries})
      : entries = entries ?? [];
}

Color getColor(String name) {
  if (name == 'Orange') {
    return Colors.orange;
  }
  if (name == 'Indigo') {
    return Colors.indigo;
  }
  return Colors.teal;
}

class Entry {
  String title, content, type;
  DateTime createdAt;
  DateTime? eventDate;
  bool bookmarked;
  Entry(this.title, this.content, this.type, {this.eventDate,
    this.bookmarked = false, DateTime? createdAt})
      : createdAt = createdAt ?? DateTime.now();
}

const types = ['Lecture note', 'Important date', 'Announcement', 'Resource', 'General note'];
const filters = ['All', 'Lecture note', 'Important date', 'Announcement', 'Resource', 'General note'];
const importanceLevels = ['Normal', 'Important', 'Featured'];
const colors = ['Teal', 'Orange', 'Indigo'];
String dateText(DateTime date) => '${date.day}/${date.month}/${date.year}';

String next(List<String> list, String value) {
  int i = list.indexOf(value) + 1;
  if (i == list.length) {
    i = 0;
  }
  return list[i];
}
