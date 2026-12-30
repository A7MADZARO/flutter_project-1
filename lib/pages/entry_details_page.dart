import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';

class Details extends StatefulWidget {
  final Note entry;
  final NotebookApi api;
  const Details(this.api, this.entry, {super.key});
  @override
  State<Details> createState() => _DetailsState();
}

class _DetailsState extends State<Details> {
  late Future<Uint8List> image = widget.api.image(widget.entry.attachment!);

  Future<void> review(String mode) async {
    final page = Assistant(widget.api, const [], entry: widget.entry, mode: mode.toLowerCase());
    await open(context, page);
    if (mounted) setState(() {});
  }

  Widget attachment() => FutureBuilder<Uint8List>(
    future: image,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return retry(
          message(snapshot.error!),
          () => setState(() => image = widget.api.image(widget.entry.attachment!)),
        );
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      return noteImage(snapshot.data!, error: 'Image unavailable.');
    },
  );

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return Scaffold(
      appBar: AppBar(title: Text(entry.category)),
      body: pageList([
        Text(entry.title, style: heading),
        const SizedBox(height: 10),
        Text('Created ${day(entry.createdAt)}'),
        if (entry.eventDate != null)
          Text(
            'Event ${day(entry.eventDate!)}',
            style: const TextStyle(color: pine, fontWeight: FontWeight.bold),
          ),
        const Divider(height: 36),
        SelectableText(entry.content, style: const TextStyle(fontSize: 17, height: 1.6)),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          children: [
            for (final mode in ['Summarize', 'Organize'])
              OutlinedButton.icon(
                onPressed: () => review(mode),
                icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                label: Text(mode),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (entry.attachment != null) attachment(),
      ]),
    );
  }
}

class Assistant extends StatefulWidget {
  final NotebookApi api;
  final List<Course> courses;
  final Note? entry;
  final String mode;
  final String? initialCourse;
  const Assistant(
    this.api,
    this.courses, {
    super.key,
    this.entry,
    this.mode = 'ask',
    this.initialCourse,
  });
  @override
  State<Assistant> createState() => _AssistantState();
}

class _AssistantState extends State<Assistant> {
  bool busy = false;
  String? error;
  String question = '';
  late String scope = widget.entry?.courseId ?? widget.initialCourse ?? '';
  String? result;
  List<Note> sources = [];
  bool get ask => widget.entry == null;

  void clear() {
    result = null;
    error = null;
    sources = [];
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      clear();
    });
    try {
      if (ask && question.isEmpty) throw const Problem('Enter a question first.');
      FocusScope.of(context).unfocus();
      final response = await widget.api.assist(
        widget.mode,
        question: ask ? question : null,
        courseId: scope.isEmpty ? null : scope,
        entryId: widget.entry?.id,
      );
      if (!mounted) return;
      if (response.answer.isEmpty || response.sources.isEmpty) {
        throw const Problem('There is not enough information in these notes.');
      }
      sources = findSources(response.sources);
      result = response.answer;
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // A summary uses one note. A question can use notes from several courses.
  List<Note> findSources(List<String> sourceIds) {
    final selected = widget.entry;
    final notes = <String, Note>{};
    if (selected != null) {
      notes[selected.id] = selected;
    } else {
      for (final course in widget.courses) {
        if (scope.isNotEmpty && course.id != scope) continue;
        notes.addAll({for (final entry in course.notes) entry.id: entry});
      }
    }
    final List<Note> found = [];
    for (final id in sourceIds) {
      final entry = notes[id];
      if (entry == null) {
        throw const Problem('Your notebook changed. Refresh it and try again.');
      }
      found.add(entry);
    }
    return found;
  }

  Future<void> replace() async {
    final entry = widget.entry!;
    final draft = result!;
    final accepted = await confirm(
      context,
      'Replace original content?',
      'This saves the reviewed text in place of the original.',
      action: 'Replace',
    );
    if (!accepted || !mounted) return;
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.write('notes', {'content': draft}, entry.id);
      entry.content = draft;
      if (mounted) Navigator.pop(context);
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  List<Widget> questionFields() => [
    DropdownButtonFormField<String>(
      initialValue: scope,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Search in'),
      items: optionsFor({
        if (widget.initialCourse == null) '': 'All courses',
        for (final c in widget.courses) c.id: c.name,
      }),
      onChanged: busy || widget.initialCourse != null
          ? null
          : (id) => setState(() {
              scope = id!;
              clear();
            }),
    ),
    const SizedBox(height: 12),
    TextField(
      key: const ValueKey('question'),
      readOnly: busy,
      maxLength: 500,
      minLines: 2,
      maxLines: 5,
      onChanged: (v) {
        question = v.trim();
        if (result != null || error != null) setState(clear);
      },
      decoration: const InputDecoration(
        labelText: 'Question',
        hintText: 'What did we cover in the last lecture?',
      ),
    ),
  ];

  Future<void> openSource(Note entry) async {
    final previous = entry.content;
    await open(context, Details(widget.api, entry));
    if (mounted && entry.content != previous) setState(clear);
  }

  List<Widget> answer() => [
    const SizedBox(height: 20),
    Text(ask ? 'ANSWER' : 'REVIEW DRAFT', style: label),
    const SizedBox(height: 8),
    SelectableText(result!, style: const TextStyle(height: 1.5, fontSize: 17)),
    const SizedBox(height: 12),
    if (ask) ...[
      const Text('SOURCES', style: label),
      for (final entry in sources)
        ListTile(
          leading: const Icon(Icons.menu_book_outlined, color: pine),
          title: Text(entry.title),
          subtitle: Text(courseName(widget.courses, entry.courseId)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openSource(entry),
        ),
    ] else ...[
      OutlinedButton(onPressed: busy ? null : replace, child: const Text('Replace original')),
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Keep original'),
      ),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    const labels = {'summarize': 'Generate summary', 'organize': 'Organize note'};
    final button = labels[widget.mode] ?? 'Ask Gemini';
    final info = ask
        ? 'Gemini receives your question and up to 5 relevant note excerpts.'
        : 'Gemini receives this note without images. Nothing changes until you confirm.';
    return PopScope(
      canPop: !busy || result == null,
      child: Scaffold(
        appBar: AppBar(title: const Text('AI Assistant')),
        body: pageList([
          Text(widget.entry?.title ?? 'Ask your notebook', style: heading),
          const SizedBox(height: 16),
          if (ask)
            ...questionFields()
          else ...[
            const Text('ORIGINAL', style: label),
            const SizedBox(height: 6),
            Text(widget.entry!.content, maxLines: 5, overflow: TextOverflow.ellipsis),
          ],
          const SizedBox(height: 12),
          Text('$info Avoid sensitive information.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: busy ? null : submit,
            icon: const Icon(Icons.auto_awesome_outlined),
            label: Text(button),
          ),
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(error!)),
          if (result != null) ...answer(),
        ]),
      ),
    );
  }
}
