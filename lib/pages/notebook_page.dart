import 'package:flutter/material.dart';

import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';
import 'editor_page.dart';
import 'entry_details_page.dart';

class NotebookPage extends StatefulWidget {
  final NotebookApi api;
  final Course course;
  const NotebookPage(this.api, this.course, {super.key});
  @override
  State<NotebookPage> createState() => _NotebookPageState();
}

class _NotebookPageState extends RequestState<NotebookPage> {
  late Course course = widget.course;
  String search = '', filter = 'All';
  bool bookmarked = false;

  Future<void> refresh() => run(() async {
    final courses = await widget.api.load(courseId: course.id);
    course = courses.single;
  });

  Future<void> edit([Entry? entry]) async {
    final editor = Editor.note(widget.api, course, entry);
    final saved = await open<bool>(context, editor);
    if (mounted && saved == true) await refresh();
  }

  Future<void> remove(Entry entry) async {
    final api = widget.api;
    if (!await confirm(context, 'Delete entry?', entry.title) || !mounted) {
      return;
    }
    await run(() async {
      await api.write('notes', null, entry.id);
      course.entries.remove(entry);
      if (entry.attachment != null && mounted) {
        await cleanup(api, entry.attachment!, context);
      }
    });
  }

  Future<void> mark(Entry entry) => run(() async {
    final updated = await widget.api.write('notes', {'is_bookmarked': !entry.bookmarked}, entry.id);
    final index = course.entries.indexOf(entry);
    course.entries[index] = Entry.fromJson(updated);
  });

  Future<void> visit(Widget page) async {
    await open(context, page);
    if (mounted) setState(() {});
  }

  Widget filters() {
    final options = <String, String>{'All': 'All types'};
    for (final type in types) {
      options[type] = type;
    }
    for (final entry in course.entries) {
      if (entry.type != 'All') options[entry.type] = entry.type;
    }
    if (filter != 'All') options[filter] = filter;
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

  Widget entryCard(Entry entry) {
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
            Text('${entry.type} · $date', style: const TextStyle(fontSize: 12, color: pine)),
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
            editMenu('entry', () => edit(entry), () => remove(entry), enabled: !busy),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Entry> visible = [];
    for (final entry in course.entries) {
      if (entry.matches(search, filter, bookmarked)) visible.add(entry);
    }
    String subtitle = course.code;
    if (course.instructor.isNotEmpty) {
      if (subtitle.isNotEmpty) subtitle += '   /   ';
      subtitle += course.instructor;
    }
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
      floatingActionButton: addButton('New entry', busy ? null : edit),
      body: pageList([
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
        if (visible.isEmpty)
          empty(
            course.entries.isEmpty ? 'Add your first entry.' : 'No entries match your filters.',
          ),
        for (final entry in visible) entryCard(entry),
        const SizedBox(height: 80),
      ]),
    );
  }
}
