import 'package:flutter/material.dart';

import 'widgets/shared.dart';

Widget editorForm({
  required String title,
  required GlobalKey<FormState> formKey,
  required List<Widget> fields,
  required VoidCallback onSave,
  required bool busy,
  required String? error,
}) {
  return PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: Text(title)),
      body: AbsorbPointer(
        absorbing: busy,
        child: Form(
          key: formKey,
          child: pageList([
            ...fields,
            if (error != null) Text(error, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 18),
            FilledButton(onPressed: busy ? null : onSave, child: Text(busy ? 'Saving.' : 'Save')),
            const SizedBox(height: 32),
          ]),
        ),
      ),
    ),
  );
}
