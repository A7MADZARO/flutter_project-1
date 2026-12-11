import 'package:flutter/material.dart';

class Course {
  String name, code, instructor, description;
  String importance;
  bool favorite;
  List<Entry> entries = [];

  Course(this.name, this.code, this.instructor, this.description,
      this.importance, {this.favorite = false});

  Color get color {
    if (importance == 'Important') {
      return Colors.orange;
    }
    if (importance == 'Featured') {
      return Colors.indigo;
    }
    return Colors.teal;
  }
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
String dateText(DateTime date) => '${date.day}/${date.month}/${date.year}';
