import 'package:flutter/material.dart';

import '../models.dart';
import '../services/notebook_api.dart';
import '../widgets/shared.dart';
import 'dates_page.dart';
import 'editor_page.dart';
import 'notebook_page.dart';
import 'login_page.dart';

class CoursesPage extends StatefulWidget {
  final NotebookApi api;
  const CoursesPage(this.api, {super.key});
  @override
  State<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends State<CoursesPage> {
  NotebookApi get api => widget.api;
  late Future<List<Course>> data = api.load();
  Future<void> reload() async {
    if (!mounted) return;
    setState(() {
      data = api.load();
    });
    try {
      await data;
    } catch (_) {
      /* FutureBuilder displays errors. */
    }
  }

  Future<void> edit([Course? c]) async {
    if (await open<bool>(context, Editor.course(api, c)) == true) {
      await reload();
    }
  }

  Future<void> change(Course c, String action) async {
    if (action == 'edit') return edit(c);
    final server = api;
    try {
      if (action == 'remove') {
        if (!await confirm(
              context,
              'Delete ${c.name}?',
              'This removes all entries and images for this course.',
            ) ||
            !mounted) {
          return;
        }
        await server.write('courses', null, c.id);
        for (final e in c.entries) {
          if (e.attachment != null && mounted) {
            await cleanup(server, e.attachment!, context);
          }
        }
      } else {
        await server.write('courses', {'favorite': !c.favorite}, c.id);
      }
      await reload();
    } catch (e) {
      if (mounted) tell(context, message(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Courses', style: heading),
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: reload,
          icon: const Icon(Icons.refresh),
        ),
        IconButton(
          tooltip: 'Profile',
          onPressed: () => open(context, Profile(api)),
          icon: const Icon(Icons.account_circle_outlined),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: null,
      backgroundColor: pine,
      foregroundColor: Colors.white,
      onPressed: () => edit(),
      icon: const Icon(Icons.add),
      label: const Text('New course'),
    ),
    body: narrow(
      FutureBuilder<List<Course>>(
        future: data,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) return Retry(onRetry: reload, error: s.error!);
          final all = s.data!;
          final courses = [
            ...all.where((c) => c.favorite),
            ...all.where((c) => !c.favorite),
          ];
          final today = DateUtils.dateOnly(DateTime.now());
          final first = timeline(
            courses,
          ).where((e) => !e.eventDate!.isBefore(today)).firstOrNull;
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Material(
                  color: pine,
                  borderRadius: BorderRadius.circular(22),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => open(context, DatesPage(api, courses)),
                    child: Padding(
                      padding: const EdgeInsets.all(21),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.event_outlined,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'IMPORTANT DATES',
                                  style: label.copyWith(color: Colors.white70),
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward,
                                color: Colors.white,
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Text(
                            first?.title ?? 'No upcoming dates',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 21,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            first == null
                                ? 'View dates across all courses'
                                : '${day(first.eventDate!)}   ·   ${courses.firstWhere((c) => c.id == first.courseId).code}',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Text('NOTEBOOKS   /   ${courses.length}', style: label),
                const SizedBox(height: 12),
                if (courses.isEmpty)
                  const Empty(
                    'Create your first course to start taking notes.',
                    Icons.auto_stories_outlined,
                  ),
                for (final c in courses)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(17),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () async {
                          await open(context, NotebookPage(api, c));
                          await reload();
                        },
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 18, 2, 18),
                          child: Row(
                            children: [
                              BookBadge(color: colorOf(c.color)),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.code,
                                      style: label.copyWith(
                                        color: colorOf(c.color),
                                      ),
                                    ),
                                    Text(
                                      c.name,
                                      style: const TextStyle(
                                        color: ink,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 17,
                                      ),
                                    ),
                                    Text(
                                      '${c.entries.length} entries · ${c.importance}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              if (c.favorite)
                                const Icon(
                                  Icons.star_rounded,
                                  color: Colors.orange,
                                ),
                              PopupMenuButton<String>(
                                onSelected: (v) => change(c, v),
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'favorite',
                                    child: Text(
                                      c.favorite ? 'Unstar' : 'Star course',
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit course'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'remove',
                                    child: Text('Delete course'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
