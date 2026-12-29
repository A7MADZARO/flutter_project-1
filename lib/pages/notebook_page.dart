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
  late Course c = widget.course;
  String search = '', filter = 'All';
  bool bookmarked = false;

  Future<void> refresh() => run(() async {
    final data = await widget.api.load();
    c = data.firstWhere((item) => item.id == c.id);
  });
  Future<void> edit([Entry? entry]) async {
    if (await open<bool>(context, Editor.note(widget.api, c, entry)) == true && mounted) {
      await refresh();
    }
  }

  Future<void> remove(Entry entry) async {
    final api = widget.api;
    if (!await confirm(context, 'Delete entry?', entry.title) || !mounted) {
      return;
    }
    await run(() async {
      await api.write('notes', null, entry.id);
      c.entries.remove(entry);
      if (entry.attachment != null && mounted) {
        await cleanup(api, entry.attachment!, context);
      }
    });
  }

  Future<void> mark(Entry entry) => run(() async {
    final updated = await widget.api.write('notes', {'is_bookmarked': !entry.bookmarked}, entry.id);
    c.entries[c.entries.indexOf(entry)] = Entry.fromJson(updated);
  });

  Future<void> visit(Widget page) async {
    await open(context, page);
    if (mounted) setState(() {});
  }

  Widget filters() {
    final options = {'All', ...types, ...c.entries.map((e) => e.type), filter};
    return Row(
      children: [
        Expanded(
          child: DropdownButton<String>(
            isExpanded: true,
            value: filter,
            items: optionsFor({
              for (final type in options) type: type == 'All' ? 'All types' : type,
            }),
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

  Widget entryCard(Entry e) {
    final date = e.eventDate == null ? 'Created ${day(e.createdAt)}' : 'Event ${day(e.eventDate!)}';
    return Card(
      child: ListTile(
        onTap: () => visit(Details(widget.api, e)),
        title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(e.content, maxLines: 3, overflow: TextOverflow.ellipsis),
            Text('${e.type} · $date', style: const TextStyle(fontSize: 12, color: pine)),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (e.attachment != null) const Icon(Icons.attach_file, size: 16),
            actionIcon(
              'Bookmark',
              e.bookmarked ? Icons.bookmark : Icons.bookmark_border,
              busy ? null : () => mark(e),
            ),
            editMenu('entry', () => edit(e), () => remove(e), enabled: !busy),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = c.entries.where((e) => e.matches(search, filter, bookmarked));
    final subtitle = [c.code, c.instructor].where((v) => v.isNotEmpty).join('   /   ');
    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        actions: [
          actionIcon(
            'Ask this course',
            Icons.auto_awesome_outlined,
            busy ? null : () => visit(Assistant(widget.api, [c], initialCourse: c.id)),
          ),
          actionIcon('Refresh', Icons.refresh, refresh),
        ],
      ),
      floatingActionButton: addButton('New entry', busy ? null : edit),
      body: pageList([
        Text(subtitle, style: label.copyWith(color: colorOf(c.color))),
        if (c.description.isNotEmpty) Text(c.description),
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
          empty(c.entries.isEmpty ? 'Add your first entry.' : 'No entries match your filters.'),
        for (final entry in visible) entryCard(entry),
        const SizedBox(height: 80),
      ]),
    );
  }
}
