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

class _NotebookPageState extends State<NotebookPage> {
  late Course c = widget.course;
  String search = '', filter = 'All';
  bool bookmarked = false, waiting = false;
  String? warning;
  Future<void> act(Future<void> Function() work) async {
    if (waiting) return;
    setState(() {
      waiting = true;
      warning = null;
    });
    try {
      await work();
    } catch (e) {
      if (mounted) setState(() => warning = message(e));
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  Future<void> refresh() => act(() async {
    final data = await widget.api.load();
    c = data.firstWhere((item) => item.id == c.id);
  });
  Future<void> edit([Entry? entry]) async {
    if (await open<bool>(context, Editor.note(widget.api, c, entry)) == true &&
        mounted) {
      await refresh();
    }
  }

  Future<void> remove(Entry entry) async {
    final api = widget.api;
    if (!await confirm(context, 'Delete entry?', entry.title) || !mounted) {
      return;
    }
    await act(() async {
      await api.write('notes', null, entry.id);
      c.entries.remove(entry);
      if (entry.attachment != null && mounted) {
        await cleanup(api, entry.attachment!, context);
      }
    });
  }

  Future<void> mark(Entry entry) => act(() async {
    final updated = await widget.api.write('notes', {
      'is_bookmarked': !entry.bookmarked,
    }, entry.id);
    c.entries[c.entries.indexOf(entry)] = Entry.fromJson(updated);
  });
  @override
  Widget build(BuildContext context) {
    final visible = c.entries
        .where((e) => e.matches(search, filter, bookmarked))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: refresh,
            tooltip: 'Refresh',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        backgroundColor: pine,
        foregroundColor: Colors.white,
        onPressed: waiting ? null : () => edit(),
        icon: const Icon(Icons.add),
        label: const Text('New entry'),
      ),
      body: narrow(
        ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
          children: [
            Text(
              [c.code, c.instructor].where((v) => v.isNotEmpty).join('   /   '),
              style: label.copyWith(color: colorOf(c.color)),
            ),
            if (c.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(c.description),
              ),
            const SizedBox(height: 18),
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search title or content',
              ),
              onChanged: (v) => setState(() => search = v),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButton<String>(
                    value: filter,
                    isExpanded: true,
                    items:
                        {
                              'All',
                              ...types,
                              ...c.entries.map((e) => e.type),
                              filter,
                            }
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(
                                  t == 'All' ? 'All types' : t,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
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
            ),
            const SizedBox(height: 12),
            if (waiting) const LinearProgressIndicator(),
            if (warning != null)
              ListTile(
                title: Text(warning!),
                trailing: TextButton(
                  onPressed: refresh,
                  child: const Text('Refresh'),
                ),
              ),
            if (visible.isEmpty)
              Empty(
                c.entries.isEmpty
                    ? 'Add your first entry.'
                    : 'No entries match your filters.',
                Icons.notes_rounded,
              ),
            ...visible.map(
              (e) => EntryCard(
                e,
                openEntry: () => open(context, Details(widget.api, e)),
                toggle: waiting ? null : () => mark(e),
                edit: waiting ? null : () => edit(e),
                remove: waiting ? null : () => remove(e),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EntryCard extends StatelessWidget {
  final Entry entry;
  final VoidCallback openEntry;
  final VoidCallback? toggle, edit, remove;
  const EntryCard(
    this.entry, {
    super.key,
    required this.openEntry,
    this.toggle,
    this.edit,
    this.remove,
  });
  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 10),
    child: InkWell(
      onTap: openEntry,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(entry.type.toUpperCase(), style: label)),
                if (entry.attachment != null)
                  const Icon(Icons.attach_file, size: 18),
                IconButton(
                  tooltip: 'Bookmark',
                  onPressed: toggle,
                  icon: Icon(
                    entry.bookmarked ? Icons.bookmark : Icons.bookmark_border,
                    color: pine,
                  ),
                ),
                PopupMenuButton<String>(
                  enabled: edit != null,
                  onSelected: (v) =>
                      v == 'edit' ? edit?.call() : remove?.call(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit entry')),
                    PopupMenuItem(value: 'delete', child: Text('Delete entry')),
                  ],
                ),
              ],
            ),
            Text(
              entry.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 5, 10, 12),
              child: Text(
                entry.content,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              entry.eventDate != null
                  ? 'Event · ${day(entry.eventDate!)}'
                  : 'Created · ${day(entry.createdAt)}',
              style: const TextStyle(color: pine, fontSize: 12),
            ),
          ],
        ),
      ),
    ),
  );
}
