import 'package:flutter/material.dart';

import '../forms.dart';
import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';

class AddCoursePage extends StatefulWidget {
  final NotebookApi api;
  final Course? course;
  const AddCoursePage({super.key, required this.api, this.course});

  @override
  State<AddCoursePage> createState() => _AddCoursePageState();
}

class _AddCoursePageState extends State<AddCoursePage> {
  bool busy = false;
  String? error;

  final _formKey = GlobalKey<FormState>();
  String _name = '', _code = '', _instructor = '', _description = '';
  late String _color = widget.course?.color ?? 'Teal';

  Future<void> _submit() async {
    if (busy) return;
    final form = _formKey.currentState!;
    if (!form.validate()) return;
    form.save();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final saved = await widget.api.write('courses', {
        'name': _name,
        'code': _code,
        'instructor': _instructor,
        'description': _description,
        'color': _color,
      }, widget.course?.id);
      if (mounted) Navigator.pop(context, Course.fromJson(saved));
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    return editorForm(
      title: course == null ? 'Add course' : 'Edit course',
      formKey: _formKey,
      busy: busy,
      error: error,
      onSave: _submit,
      fields: [
        field('Course name', course?.name ?? '', (v) => _name = v),
        field('Course code', course?.code ?? '', (v) => _code = v),
        field('Instructor', course?.instructor ?? '', (v) => _instructor = v, optional: true),
        field(
          'Description',
          course?.description ?? '',
          (v) => _description = v,
          lines: 3,
          optional: true,
        ),
        choices('Cover color', _color, colors, (v) => _color = v),
      ],
    );
  }
}
