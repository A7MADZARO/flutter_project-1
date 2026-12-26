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
  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    return Scaffold(
      appBar: AppBar(title: Text(e.type)),
      body: narrow(
        ListView(
          padding: const EdgeInsets.all(22),
          children: [
            Text(e.title, style: heading),
            const SizedBox(height: 10),
            Text('Created ${day(e.createdAt)}'),
            if (e.eventDate != null)
              Text(
                'Event ${day(e.eventDate!)}',
                style: const TextStyle(
                  color: pine,
                  fontWeight: FontWeight.bold,
                ),
              ),
            const Divider(height: 36),
            SelectableText(
              e.content,
              style: const TextStyle(fontSize: 17, height: 1.6),
            ),
            const SizedBox(height: 18),
            if (e.attachment != null)
              FutureBuilder<Uint8List>(
                future: image,
                builder: (context, s) {
                  if (s.hasError) {
                    return Retry(
                      onRetry: () => setState(() {
                        image = widget.api.image(e.attachment!);
                      }),
                      error: s.error!,
                    );
                  }
                  if (!s.hasData) return const LinearProgressIndicator();
                  return InteractiveViewer(
                    child: Image.memory(
                      s.data!,
                      errorBuilder: (_, a, b) =>
                          const Text('Image unavailable.'),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
