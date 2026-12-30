import 'package:flutter/material.dart';

import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';
import 'entry_details_page.dart';

class DatesPage extends StatelessWidget {
  final List<Course> courses;
  final NotebookApi api;
  const DatesPage(this.api, this.courses, {super.key});
  @override
  Widget build(BuildContext context) {
    final dates = timeline(courses);
    return Scaffold(
      appBar: AppBar(title: const Text('Important dates')),
      body: pageList([
        if (dates.isEmpty) empty('Choose a date on an entry to see it here.'),
        for (final entry in dates)
          Card(
            child: ListTile(
              leading: const Icon(Icons.event, color: pine),
              title: Text(entry.title),
              subtitle: Text('${day(entry.eventDate!)}  ·  ${courseName(courses, entry.courseId)}'),
              onTap: () => open(context, Details(api, entry)),
            ),
          ),
      ]),
    );
  }
}
