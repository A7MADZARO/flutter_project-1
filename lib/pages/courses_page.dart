import 'package:flutter/material.dart';

import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';
import 'dates_page.dart';
import 'entry_details_page.dart';
import 'add_course_page.dart';
import 'course_details_page.dart';
import 'login_page.dart';

class CoursesPage extends StatefulWidget {
  final NotebookApi api;
  const CoursesPage(this.api, {super.key});
  @override
  State<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends State<CoursesPage> {
  bool busy = false;
  String? error;
  NotebookApi get api => widget.api;
  List<Course> courses = [];

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  Future<void> _loadCourses() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await api.load();
      if (mounted) setState(() => courses = result);
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> visit(Widget page) async {
    await open(context, page);
    if (mounted) await _loadCourses();
  }

  Future<void> _editCourse([Course? course]) async {
    final saved = await Navigator.push<Course>(
      context,
      MaterialPageRoute(
        builder: (_) => AddCoursePage(api: api, course: course),
      ),
    );
    if (!mounted || saved == null) return;
    setState(() {
      if (course == null) {
        courses.insert(0, saved);
      } else {
        saved.notes.addAll(course.notes);
        courses[courses.indexOf(course)] = saved;
      }
    });
  }

  Future<void> remove(Course course) async {
    const warning = 'This also deletes its entries and images.';
    final yes = await confirm(context, 'Delete ${course.name}?', warning);
    if (!yes || !mounted) return;
    final server = api;
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await server.write('courses', null, course.id);
      if (!mounted) return;
      setState(() => courses.remove(course));
      for (final entry in course.notes) {
        if (!mounted) return;
        await cleanup(server, entry.attachment, context);
      }
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget courseCard(Course course) => Card(
    child: ListTile(
      enabled: !busy,
      leading: book(colorOf(course.color)),
      title: Text(course.name, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(course.code),
      onTap: () => visit(CourseDetailsPage(api: api, course: course)),
      trailing: editMenu('course', () => _editCourse(course), () => remove(course), enabled: !busy),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Courses', style: heading),
      actions: [
        actionIcon('Refresh', Icons.refresh, busy ? null : _loadCourses),
        actionIcon('Profile', Icons.account_circle_outlined, () => open(context, Profile(api))),
      ],
    ),
    floatingActionButton: addButton('New course', busy ? null : _editCourse),
    body: notebookList(
      header: [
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
        if (error != null) retry(error!, _loadCourses),
        if (!busy && error == null && courses.isEmpty)
          empty('Create your first course to start taking notes.'),
      ],
      itemCount: courses.length,
      itemBuilder: (context, index) => courseCard(courses[index]),
    ),
  );
}
