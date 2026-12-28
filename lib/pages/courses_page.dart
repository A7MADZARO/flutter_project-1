import 'package:flutter/material.dart';

import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';
import 'dates_page.dart';
import 'entry_details_page.dart';
import 'editor_page.dart';
import 'notebook_page.dart';
import 'login_page.dart';

class CoursesPage extends StatefulWidget {
  final NotebookApi api;
  const CoursesPage(this.api, {super.key});
  @override
  State<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends RequestState<CoursesPage> {
  NotebookApi get api => widget.api;
  List<Course> courses = [];

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() => run(() async {
    courses = await api.load();
  });

  Future<void> visit(Widget page) async {
    await open(context, page);
    if (mounted) await reload();
  }

  Future<void> remove(Course course) async {
    final yes = await confirm(
      context,
      'Delete ${course.name}?',
      'This also deletes its entries and images.',
    );
    if (!yes || !mounted) return;
    final server = api;
    await run(() async {
      await server.write('courses', null, course.id);
      courses.remove(course);
      for (final e in course.entries) {
        if (mounted && e.attachment != null) {
          await cleanup(server, e.attachment!, context);
        }
      }
    });
  }

  Widget courseCard(Course course) => Card(
    child: ListTile(
      enabled: !busy,
      leading: book(colorOf(course.color)),
      title: Text(course.name, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(course.code),
      onTap: () => visit(NotebookPage(api, course)),
      trailing: editMenu(
        'course',
        () => visit(Editor.course(api, course)),
        () => remove(course),
        enabled: !busy,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Courses', style: heading),
      actions: [
        actionIcon('Refresh', Icons.refresh, busy ? null : reload),
        actionIcon('Profile', Icons.account_circle_outlined, () => open(context, Profile(api))),
      ],
    ),
    floatingActionButton: addButton(
      'New course',
      busy ? null : () => visit(Editor.course(api, null)),
    ),
    body: pageList([
      FilledButton.icon(
        icon: const Icon(Icons.event_outlined),
        label: const Text('Important dates'),
        onPressed: busy ? null : () => open(context, DatesPage(api, courses)),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        icon: const Icon(Icons.auto_awesome_outlined),
        label: const Text('Ask your notebook'),
        onPressed: busy || courses.isEmpty ? null : () => visit(Assistant(api, courses)),
      ),
      const SizedBox(height: 20),
      if (busy) const LinearProgressIndicator(),
      if (error != null) retry(error!, reload),
      if (!busy && error == null && courses.isEmpty)
        empty('Create your first course to start taking notes.'),
      for (final course in courses) courseCard(course),
      const SizedBox(height: 80),
    ]),
  );
}
