import 'package:flutter/material.dart';

import '../services/notebook_api.dart';

const paper = Color(0xffF5F6F2),
    ink = Color(0xff152E30),
    pine = Color(0xff086454);
const heading = TextStyle(
  fontSize: 29,
  fontWeight: FontWeight.w800,
  color: ink,
  letterSpacing: -1,
);
const label = TextStyle(
  fontSize: 11,
  letterSpacing: 1.65,
  color: pine,
  fontWeight: FontWeight.bold,
);
Color colorOf(String c) =>
    const {
      'Indigo': Color(0xff5756A4),
      'Orange': Color(0xffAF5429),
      'Rose': Color(0xffAF4263),
      'Blue': Color(0xff246797),
    }[c] ??
    pine;
String message(Object e) =>
    e is Problem ? e.message : 'Something went wrong. Try again.';
void tell(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));
Future<T?> open<T>(BuildContext c, Widget child) =>
    Navigator.push<T>(c, MaterialPageRoute(builder: (_) => child));
Widget narrow(Widget child) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 760),
    child: child,
  ),
);
Widget field(
  String title,
  String value,
  ValueChanged<String> save, {
  int lines = 1,
  bool optional = false,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: TextFormField(
    key: ValueKey(title),
    initialValue: value,
    minLines: lines,
    maxLines: lines > 1 ? null : 1,
    decoration: InputDecoration(labelText: title, alignLabelWithHint: true),
    validator: (v) => !optional && v!.trim().isEmpty ? 'Enter $title' : null,
    onSaved: (v) => save(v!.trim()),
  ),
);
Widget choices(
  String title,
  String value,
  List<String> options,
  ValueChanged<String> select,
) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: title),
    items: {
      value,
      ...options,
    }.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
    onChanged: (v) => select(v!),
  ),
);
Future<bool> confirm(BuildContext c, String title, String details) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(details),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade800),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;

class BookBadge extends StatelessWidget {
  final Color color;
  final double size;
  const BookBadge({super.key, required this.color, this.size = 50});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size * 1.14,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        SizedBox(width: size * .14),
        const VerticalDivider(color: Colors.white38, width: 1),
        Expanded(
          child: Icon(
            Icons.menu_book_rounded,
            color: Colors.white,
            size: size * .48,
          ),
        ),
      ],
    ),
  );
}

class Retry extends StatelessWidget {
  final VoidCallback onRetry;
  final Object error;
  const Retry({super.key, required this.onRetry, required this.error});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message(error), textAlign: TextAlign.center),
          TextButton.icon(
            icon: const Icon(Icons.refresh),
            onPressed: onRetry,
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}

class Empty extends StatelessWidget {
  final String text;
  final IconData icon;
  const Empty(this.text, this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 12),
    child: Column(
      children: [
        Icon(icon, size: 52, color: pine),
        const SizedBox(height: 16),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: ink),
        ),
      ],
    ),
  );
}

Future<void> cleanup(NotebookApi api, String path, BuildContext context) async {
  try {
    await api.removeImage(path);
  } catch (_) {
    if (context.mounted) {
      tell(context, 'Record deleted. Could not remove the attached file.');
    }
  }
}
