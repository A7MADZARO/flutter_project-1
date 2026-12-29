import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';

class Editor extends StatefulWidget {
  final NotebookApi api;
  final Course? course;
  final Entry? entry;
  final bool note;
  const Editor.course(this.api, this.course, {super.key}) : entry = null, note = false;
  const Editor.note(this.api, this.course, this.entry, {super.key}) : note = true;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends RequestState<Editor> {
  final form = GlobalKey<FormState>();
  final Json values = {};
  late final e = widget.entry, c = widget.course;
  late String color = c?.color ?? 'Teal', category = e?.type ?? types.first;
  late bool bookmarked = e?.bookmarked ?? false;
  late DateTime? event = e?.eventDate;
  late String? existing = e?.attachment;
  Uint8List? picked;

  Future<void> choose() => run(() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 85,
    );
    if (file == null) return;
    if (await file.length() > 3145728) throw const Problem('Maximum image size is 3 MB.');
    final data = await file.readAsBytes();
    imageType(data);
    picked = data;
  });

  void save() {
    if (!form.currentState!.validate()) return;
    if (widget.note && category == 'Important date' && event == null) {
      tell(context, 'Choose an event date.');
      return;
    }
    form.currentState!.save();
    run(() async {
      if (widget.note) {
        await saveNote();
      } else {
        values['color'] = color;
        await widget.api.write('courses', values, c?.id);
      }
      if (mounted) Navigator.pop(context, true);
    });
  }

  Future<void> saveNote() async {
    final api = widget.api;
    final uploaded = picked == null ? null : await api.upload(picked!);
    final path = uploaded ?? existing;
    values.addAll({
      'course_id': c!.id,
      'is_bookmarked': bookmarked,
      'category': category,
      'event_date': event == null ? null : day(event!),
      'attachment_path': path,
    });
    try {
      await api.write('notes', values, e?.id);
    } on Problem catch (err) {
      // A timeout can occur after saving. Only undo a rejected upload.
      if (uploaded != null && err.status >= 400 && err.status < 500) {
        try {
          await api.removeImage(uploaded);
        } catch (_) {}
      }
      rethrow;
    }
    final old = e?.attachment;
    if (mounted && old != null && old != path) {
      await cleanup(api, old, context);
    }
  }

  Future<void> pickDate() async {
    final current = event ?? DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (value != null && mounted) setState(() => event = value);
  }

  List<Widget> courseFields() => [
    field('Course name', c?.name ?? '', (v) => values['name'] = v),
    field('Course code', c?.code ?? '', (v) => values['code'] = v),
    field('Instructor', c?.instructor ?? '', (v) => values['instructor'] = v, optional: true),
    field(
      'Description',
      c?.description ?? '',
      (v) => values['description'] = v,
      lines: 3,
      optional: true,
    ),
    choices('Cover color', color, colors, (v) => color = v),
  ];

  List<Widget> entryFields() {
    final hasImage = existing != null || picked != null;
    return [
      Text(c!.name, style: label),
      const SizedBox(height: 14),
      field('Title', e?.title ?? '', (v) => values['title'] = v),
      choices('Entry type', category, types, (v) => category = v),
      field('Content', e?.content ?? '', (v) => values['content'] = v, lines: 5),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.calendar_today_outlined),
        title: Text(event == null ? 'Choose event date' : day(event!)),
        onTap: pickDate,
        trailing: event == null
            ? null
            : actionIcon('Clear date', Icons.clear, () => setState(() => event = null)),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Bookmark'),
        value: bookmarked,
        onChanged: (v) => setState(() => bookmarked = v),
      ),
      if (picked != null)
        Image.memory(picked!, height: 150, errorBuilder: (_, a, b) => const Text('Invalid image')),
      OutlinedButton.icon(
        onPressed: choose,
        icon: const Icon(Icons.image_outlined),
        label: Text(hasImage ? 'Replace image' : 'Attach image · up to 3 MB'),
      ),
      if (hasImage)
        TextButton(
          onPressed: () => setState(() {
            picked = null;
            existing = null;
          }),
          child: const Text('Remove attachment'),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final edit = widget.note ? e != null : c != null;
    final title = (edit ? 'Edit ' : 'Add ') + (widget.note ? 'entry' : 'course');
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: AbsorbPointer(
          absorbing: busy,
          child: Form(
            key: form,
            child: pageList([
              if (widget.note) ...entryFields() else ...courseFields(),
              if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 18),
              FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Saving.' : 'Save')),
              const SizedBox(height: 32),
            ]),
          ),
        ),
      ),
    );
  }
}
