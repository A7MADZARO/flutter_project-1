import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';

import '../forms.dart';
import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';

class AddNotePage extends StatefulWidget {
  final NotebookApi api;
  final Course course;
  final Note? note;
  const AddNotePage({super.key, required this.api, required this.course, this.note});

  @override
  State<AddNotePage> createState() => _AddNotePageState();
}

class _AddNotePageState extends State<AddNotePage> {
  bool busy = false;
  String? error;

  final _formKey = GlobalKey<FormState>();
  String _title = '', _content = '';
  late final Note? entry = widget.note;
  late String category = entry?.category ?? types.first;
  late bool bookmarked = entry?.bookmarked ?? false;
  late DateTime? event = entry?.eventDate;
  late String? existingPath = entry?.attachment;
  Uint8List? selectedImage;

  Future<void> choose() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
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
      selectedImage = data;
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _submit() async {
    if (busy) return;
    final form = _formKey.currentState!;
    if (!form.validate()) return;
    if (category == 'Important date' && event == null) {
      tell(context, 'Choose an event date.');
      return;
    }
    form.save();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await saveNote();
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> saveNote() async {
    final api = widget.api;
    final uploaded = selectedImage == null ? null : await api.upload(selectedImage!);
    final path = uploaded ?? existingPath;
    final values = {
      'title': _title,
      'content': _content,
      'course_id': widget.course.id,
      'is_bookmarked': bookmarked,
      'category': category,
      'event_date': event == null ? null : day(event!),
      'attachment_path': path,
    };
    final Json saved;
    try {
      saved = await api.write('notes', values, entry?.id);
    } on Problem catch (err) {
      // A timeout can occur after saving. Only undo a rejected upload.
      if (uploaded != null && err.status >= 400 && err.status < 500) {
        try {
          await api.removeImage(uploaded);
        } catch (_) {}
      }
      rethrow;
    }
    final old = entry?.attachment;
    if (mounted && old != path) await cleanup(api, old, context);
    if (mounted) Navigator.pop(context, Note.fromJson(saved));
  }

  Future<void> pickDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: event ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (value != null && mounted) setState(() => event = value);
  }

  List<Widget> entryFields() {
    final hasImage = existingPath != null || selectedImage != null;
    return [
      Text(widget.course.name, style: label),
      const SizedBox(height: 14),
      field('Title', entry?.title ?? '', (v) => _title = v),
      choices('Entry type', category, types, (v) => category = v),
      field('Content', entry?.content ?? '', (v) => _content = v, lines: 5),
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
      if (selectedImage != null) noteImage(selectedImage!, height: 150, error: 'Invalid image'),
      OutlinedButton.icon(
        onPressed: choose,
        icon: const Icon(Icons.image_outlined),
        label: Text(hasImage ? 'Replace image' : 'Attach image · up to 3 MB'),
      ),
      if (hasImage)
        TextButton(
          onPressed: () => setState(() {
            selectedImage = null;
            existingPath = null;
          }),
          child: const Text('Remove attachment'),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => editorForm(
    title: entry == null ? 'Add entry' : 'Edit entry',
    formKey: _formKey,
    busy: busy,
    error: error,
    onSave: _submit,
    fields: entryFields(),
  );
}
