import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';

class Details extends StatefulWidget {
  final Entry entry;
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
    builder: (context, s) {
      if (s.hasError) {
        return retry(
          message(s.error!),
          () => setState(() => image = widget.api.image(widget.entry.attachment!)),
        );
      }
      if (!s.hasData) return const LinearProgressIndicator();
      return Image.memory(s.data!, errorBuilder: (_, a, b) => const Text('Image unavailable.'));
    },
  );

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    return Scaffold(
      appBar: AppBar(title: Text(e.type)),
      body: pageList([
        Text(e.title, style: heading),
        const SizedBox(height: 10),
        Text('Created ${day(e.createdAt)}'),
        if (e.eventDate != null)
          Text(
            'Event ${day(e.eventDate!)}',
            style: const TextStyle(color: pine, fontWeight: FontWeight.bold),
          ),
        const Divider(height: 36),
        SelectableText(e.content, style: const TextStyle(fontSize: 17, height: 1.6)),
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
        if (e.attachment != null) attachment(),
      ]),
    );
  }
}

class Assistant extends StatefulWidget {
  final NotebookApi api;
  final List<Course> courses;
  final Entry? entry;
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

class _AssistantState extends RequestState<Assistant> {
  String question = '';
  late String scope = widget.entry?.courseId ?? widget.initialCourse ?? '';
  String? result;
  List<Entry> sources = [];
  bool get ask => widget.entry == null;

  void clear() {
    result = null;
    error = null;
    sources = [];
  }

  Future<void> submit() => run(() async {
    clear();
    if (ask && question.isEmpty) throw const Problem('Enter a question first.');
    FocusScope.of(context).unfocus();
    final response = await widget.api.assist(
      widget.mode,
      question: ask ? question : null,
      courseId: scope.isEmpty ? null : scope,
      entryId: widget.entry?.id,
    );
    if (!mounted) return;
    final entries = ask
        ? widget.courses.where((c) => scope.isEmpty || c.id == scope).expand((c) => c.entries)
        : [widget.entry!];
    final byId = {for (final e in entries) e.id: e};
    if (response.sources.any((id) => !byId.containsKey(id))) {
      throw const Problem('Your notebook changed. Refresh it and try again.');
    }
    if (response.answer.isEmpty || response.sources.isEmpty) {
      throw const Problem('There is not enough information in these notes.');
    }
    sources = response.sources.map((id) => byId[id]!).toList();
    result = response.answer;
  });

  Future<void> replace() async {
    final e = widget.entry!;
    final draft = result!;
    final accepted = await confirm(
      context,
      'Replace original content?',
      'This saves the reviewed text in place of the original.',
      action: 'Replace',
    );
    if (!accepted || !mounted) return;
    await run(() async {
      await widget.api.write('notes', {'content': draft}, e.id);
      e.content = draft;
      if (mounted) Navigator.pop(context);
    });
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

  Future<void> openSource(Entry e) async {
    final previous = e.content;
    await open(context, Details(widget.api, e));
    if (mounted && e.content != previous) setState(clear);
  }

  List<Widget> answer() => [
    const SizedBox(height: 20),
    Text(ask ? 'ANSWER' : 'REVIEW DRAFT', style: label),
    const SizedBox(height: 8),
    SelectableText(result!, style: const TextStyle(height: 1.5, fontSize: 17)),
    const SizedBox(height: 12),
    if (ask) ...[
      const Text('SOURCES', style: label),
      for (final e in sources)
        ListTile(
          leading: const Icon(Icons.menu_book_outlined, color: pine),
          title: Text(e.title),
          subtitle: Text(widget.courses.firstWhere((c) => c.id == e.courseId).name),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openSource(e),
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
    final button = switch (widget.mode) {
      'summarize' => 'Generate summary',
      'organize' => 'Organize note',
      _ => 'Ask Gemini',
    };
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
