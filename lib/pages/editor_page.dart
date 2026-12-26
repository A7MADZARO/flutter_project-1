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
  const Editor.course(this.api, this.course, {super.key})
    : entry = null,
      note = false;
  const Editor.note(this.api, this.course, this.entry, {super.key})
    : note = true;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final form = GlobalKey<FormState>();
  final Json values = {};
  late final e = widget.entry, c = widget.course;
  late String color = c?.color ?? 'Teal',
      importance = c?.importance ?? 'Normal',
      category = e?.type ?? types.first;
  late bool bookmarked = e?.bookmarked ?? false;
  late DateTime? event = e?.eventDate;
  late String? existing = e?.attachment;
  bool busy = false;
  Uint8List? picked;
  String? error;

  Future<void> choose() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (file == null) return;
      if (await file.length() > 3145728) {
        throw const Problem('Maximum image size is 3 MB.');
      }
      final data = await file.readAsBytes();
      imageType(data);
      if (mounted) {
        setState(() {
          picked = data;
          error = null;
        });
      }
    } catch (err) {
      if (mounted) tell(context, message(err));
    }
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    if (widget.note && category == 'Important date' && event == null) {
      tell(context, 'Choose an event date.');
      return;
    }
    form.currentState!.save();
    setState(() {
      busy = true;
      error = null;
    });
    final api = widget.api;
    String? uploaded;
    try {
      if (!widget.note) {
        values.addAll({'color': color, 'importance': importance});
        await api.write('courses', values, c?.id);
      } else {
        if (picked != null) uploaded = await api.upload(picked!);
        final path = uploaded ?? existing;
        values.addAll({
          'course_id': c!.id,
          'is_bookmarked': bookmarked,
          'category': category,
          'event_date': event == null ? null : day(event!),
          'attachment_path': path,
        });
        await api.write('notes', values, e?.id);
        if (e?.attachment != null && e!.attachment != path) {
          try {
            await api.removeImage(e!.attachment!);
          } catch (_) {
            if (mounted) {
              tell(context, 'Saved. The previous file could not be removed.');
            }
          }
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (err) {
      // A timeout may mean the row was committed. Only remove a known rejected upload.
      if (uploaded != null &&
          err is Problem &&
          err.status >= 400 &&
          err.status < 500) {
        try {
          await api.removeImage(uploaded);
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          busy = false;
          error = message(err);
        });
      }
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

  @override
  Widget build(BuildContext context) {
    final edit = widget.note ? e != null : c != null;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            (edit ? 'Edit ' : 'Add ') + (widget.note ? 'entry' : 'course'),
          ),
        ),
        body: narrow(
          AbsorbPointer(
            absorbing: busy,
            child: Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (!widget.note) ...[
                    Center(child: BookBadge(color: colorOf(color), size: 62)),
                    const SizedBox(height: 22),
                    field(
                      'Course name',
                      c?.name ?? '',
                      (v) => values['name'] = v,
                    ),
                    field(
                      'Course code',
                      c?.code ?? '',
                      (v) => values['code'] = v,
                    ),
                    field(
                      'Instructor',
                      c?.instructor ?? '',
                      (v) => values['instructor'] = v,
                      optional: true,
                    ),
                    field(
                      'Description',
                      c?.description ?? '',
                      (v) => values['description'] = v,
                      lines: 3,
                      optional: true,
                    ),
                    choices(
                      'Importance',
                      importance,
                      levels,
                      (v) => setState(() => importance = v),
                    ),
                    choices(
                      'Cover color',
                      color,
                      colors,
                      (v) => setState(() => color = v),
                    ),
                  ] else ...[
                    Text(c!.name, style: label),
                    const SizedBox(height: 14),
                    field('Title', e?.title ?? '', (v) => values['title'] = v),
                    choices(
                      'Entry type',
                      category,
                      types,
                      (v) => setState(() => category = v),
                    ),
                    field(
                      'Content',
                      e?.content ?? '',
                      (v) => values['content'] = v,
                      lines: 5,
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.calendar_today_outlined),
                      title: Text(
                        event == null ? 'Choose event date' : day(event!),
                      ),
                      onTap: pickDate,
                      trailing: event == null
                          ? null
                          : IconButton(
                              tooltip: 'Clear date',
                              onPressed: () => setState(() => event = null),
                              icon: const Icon(Icons.clear),
                            ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Bookmark'),
                      value: bookmarked,
                      onChanged: (v) => setState(() => bookmarked = v),
                    ),
                    if (picked != null)
                      Image.memory(
                        picked!,
                        height: 150,
                        errorBuilder: (_, a, b) => const Text('Invalid image'),
                      ),
                    OutlinedButton.icon(
                      onPressed: choose,
                      icon: const Icon(Icons.image_outlined),
                      label: Text(
                        existing == null && picked == null
                            ? 'Attach image · up to 3 MB'
                            : 'Replace image',
                      ),
                    ),
                    if (existing != null || picked != null)
                      TextButton(
                        onPressed: () => setState(() {
                          picked = null;
                          existing = null;
                        }),
                        child: const Text('Remove attachment'),
                      ),
                  ],
                  if (error != null)
                    Text(error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: busy ? null : save,
                    child: Text(busy ? 'Saving…' : 'Save'),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
