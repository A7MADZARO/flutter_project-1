import 'package:flutter/material.dart';

import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';
import 'add_note_page.dart';
import 'entry_details_page.dart';

class CourseDetailsPage extends StatefulWidget {
  final NotebookApi api;
  final Course course;
  const CourseDetailsPage({super.key, required this.api, required this.course});
  @override
  State<CourseDetailsPage> createState() => _CourseDetailsPageState();
}

class _CourseDetailsPageState extends State<CourseDetailsPage> {
  bool busy = false;
  String? error;
  late Course course = widget.course;
  String search = '', filter = 'All';
  bool bookmarked = false;

  Future<void> refresh() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.load(courseId: course.id);
      if (mounted) setState(() => course = result.single);
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _editNote([Note? note]) async {
    final saved = await Navigator.push<Note>(
      context,
      MaterialPageRoute(
        builder: (_) => AddNotePage(api: widget.api, course: course, note: note),
      ),
    );
    if (!mounted || saved == null) return;
    setState(() {
      if (note == null) {
        course.notes.insert(0, saved);
      } else {
        course.notes[course.notes.indexOf(note)] = saved;
      }
    });
  }

  Future<void> remove(Note entry) async {
    final api = widget.api;
    final confirmed = await confirm(context, 'Delete entry?', entry.title);
    if (!confirmed || !mounted) return;
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await api.write('notes', null, entry.id);
      if (!mounted) return;
      setState(() => course.notes.remove(entry));
      await cleanup(api, entry.attachment, context);
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> mark(Note entry) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final updated = await widget.api.write('notes', {
        'is_bookmarked': !entry.bookmarked,
      }, entry.id);
      if (!mounted) return;
      final index = course.notes.indexOf(entry);
      setState(() => course.notes[index] = Note.fromJson(updated));
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> visit(Widget page) async {
    await open(context, page);
    if (mounted) setState(() {});
  }

  Widget filters() {
    final categories = {'All', ...types, for (final entry in course.notes) entry.category, filter};
    final options = {for (final type in categories) type: type == 'All' ? 'All types' : type};
    return Row(
      children: [
        Expanded(
          child: DropdownButton<String>(
            isExpanded: true,
            value: filter,
            items: optionsFor(options),
            onChanged: (v) => setState(() => filter = v!),
          ),
        ),
        const SizedBox(width: 12),
        FilterChip(
          label: const Text('Bookmarks'),
          selected: bookmarked,
          onSelected: (v) => setState(() => bookmarked = v),
        ),
      ],
    );
  }

  Widget entryCard(Note entry) {
    final date = entry.eventDate == null
        ? 'Created ${day(entry.createdAt)}'
        : 'Event ${day(entry.eventDate!)}';
    return Card(
      child: ListTile(
        onTap: () => visit(Details(widget.api, entry)),
        title: Text(entry.title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(entry.content, maxLines: 3, overflow: TextOverflow.ellipsis),
            Text('${entry.category} · $date', style: const TextStyle(fontSize: 12, color: pine)),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (entry.attachment != null) const Icon(Icons.attach_file, size: 16),
            actionIcon(
              'Bookmark',
              entry.bookmarked ? Icons.bookmark : Icons.bookmark_border,
              busy ? null : () => mark(entry),
            ),
            editMenu('entry', () => _editNote(entry), () => remove(entry), enabled: !busy),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = course.notes
        .where((entry) => entry.matches(search, filter, bookmarked))
        .toList();
    final info = [course.code, course.instructor];
    final subtitle = info.where((text) => text.isNotEmpty).join('   /   ');
    final emptyText = course.notes.isEmpty
        ? 'Add your first entry.'
        : 'No entries match your filters.';
    return Scaffold(
      appBar: AppBar(
        title: Text(course.name),
        actions: [
          actionIcon(
            'Ask this course',
            Icons.auto_awesome_outlined,
            busy ? null : () => visit(Assistant(widget.api, [course], initialCourse: course.id)),
          ),
          actionIcon('Refresh', Icons.refresh, refresh),
        ],
      ),
      floatingActionButton: addButton('New entry', busy ? null : _editNote),
      body: notebookList(
        header: [
          Text(subtitle, style: label.copyWith(color: colorOf(course.color))),
          if (course.description.isNotEmpty) Text(course.description),
          const SizedBox(height: 18),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search title or content',
            ),
            onChanged: (v) => setState(() => search = v),
          ),
          filters(),
          const SizedBox(height: 12),
          if (busy) const LinearProgressIndicator(),
          if (error != null) retry(error!, refresh),
          if (visible.isEmpty) empty(emptyText),
        ],
        itemCount: visible.length,
        itemBuilder: (context, index) => entryCard(visible[index]),
      ),
    );
  }
}
