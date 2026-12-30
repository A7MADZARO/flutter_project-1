import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/notebook_api.dart';

const paper = Color(0xffF5F6F2), ink = Color(0xff152E30), pine = Color(0xff086454);
const heading = TextStyle(fontSize: 29, fontWeight: FontWeight.w800, color: ink, letterSpacing: -1);
const label = TextStyle(
  fontSize: 11,
  letterSpacing: 1.65,
  color: pine,
  fontWeight: FontWeight.bold,
);
Color colorOf(String color) {
  if (color == 'Indigo') return const Color(0xff5756A4);
  if (color == 'Orange') return const Color(0xffAF5429);
  if (color == 'Rose') return const Color(0xffAF4263);
  if (color == 'Blue') return const Color(0xff246797);
  return pine;
}

String message(Object error) =>
    error is Problem ? error.message : 'Something went wrong. Try again.';

void tell(BuildContext context, String text) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(content: Text(text)));
}

Future<T?> open<T>(BuildContext context, Widget page) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

Widget pageList(List<Widget> children) =>
    narrow(ListView(padding: const EdgeInsets.all(20), children: children));

Widget notebookList({
  required List<Widget> header,
  required int itemCount,
  required IndexedWidgetBuilder itemBuilder,
}) {
  return narrow(
    ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
      itemCount: header.length + itemCount,
      itemBuilder: (context, index) {
        if (index < header.length) return header[index];
        return itemBuilder(context, index - header.length);
      },
    ),
  );
}

Widget narrow(Widget child) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: child),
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
List<DropdownMenuItem<String>> optionsFor(Map<String, String> items) => [
  for (final item in items.entries)
    DropdownMenuItem(
      value: item.key,
      child: Text(item.value, overflow: TextOverflow.ellipsis),
    ),
];

Widget choices(String title, String value, List<String> options, ValueChanged<String> select) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: title),
        items: optionsFor({
          for (final option in [value, ...options]) option: option,
        }),
        onChanged: (v) => select(v!),
      ),
    );
Future<bool> confirm(
  BuildContext c,
  String title,
  String details, {
  String action = 'Delete',
}) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(details),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: action == 'Delete'
                ? FilledButton.styleFrom(backgroundColor: Colors.red.shade800)
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Widget noteImage(Uint8List data, {double? height, required String error}) =>
    Image.memory(data, height: height, errorBuilder: (_, a, b) => Text(error));

Widget book(Color color, {double size = 50}) => Container(
  width: size,
  height: size * 1.12,
  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
  child: Icon(Icons.menu_book_rounded, color: Colors.white, size: size * .52),
);

Widget addButton(String title, VoidCallback? onPressed) => FloatingActionButton.extended(
  onPressed: onPressed,
  heroTag: null,
  backgroundColor: pine,
  foregroundColor: Colors.white,
  icon: const Icon(Icons.add),
  label: Text(title),
);

Widget editMenu(String kind, VoidCallback edit, VoidCallback remove, {bool enabled = true}) =>
    PopupMenuButton<String>(
      enabled: enabled,
      onSelected: (action) => action == 'edit' ? edit() : remove(),
      itemBuilder: (_) => [
        PopupMenuItem(value: 'edit', child: Text('Edit $kind')),
        PopupMenuItem(value: 'delete', child: Text('Delete $kind')),
      ],
    );

Widget actionIcon(String title, IconData icon, VoidCallback? onTap) =>
    IconButton(tooltip: title, icon: Icon(icon), onPressed: onTap);

Widget retry(String error, VoidCallback onRetry) => Center(
  child: ListTile(
    title: Text(error),
    trailing: TextButton(onPressed: onRetry, child: const Text('Try again')),
  ),
);

Widget empty(String text) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 42),
  child: Text(text, textAlign: TextAlign.center),
);

// Screens use the same loading and error handling for backend requests.
abstract class RequestState<T extends StatefulWidget> extends State<T> {
  bool busy = false;
  String? error;

  Future<void> run(Future<void> Function() request) async {
    if (busy || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await request();
    } catch (e) {
      error = message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

Future<void> cleanup(NotebookApi api, String? path, BuildContext context) async {
  if (path == null) return;
  try {
    await api.removeImage(path);
  } catch (_) {
    if (context.mounted) tell(context, 'Could not remove the previous image.');
  }
}
