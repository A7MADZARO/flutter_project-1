import 'package:flutter/material.dart';
import 'models.dart';

void main() { runApp(const MyApp()); }

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'My Courses Notebook',
      theme: ThemeData(primarySwatch: Colors.teal, useMaterial3: false),
      debugShowCheckedModeBanner: false,
      home: const LoginPage(),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(title: const Text('My Courses Notebook')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.book, size: 70, color: Colors.teal),
                const SizedBox(height: 16),
                const Text(
                  'Login',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter your email';
                    }
                    if (!RegExp(r'^[^\s@]+@[^\s@.]+(\.[^\s@.]+)+$')
                        .hasMatch(value.trim())) {
                      return 'Enter a valid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Enter your password';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => const CoursesPage()),
                      );
                    }
                  },
                  child: const Text('Login'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CoursesPage extends StatefulWidget {
  const CoursesPage({super.key});
  @override
  State<CoursesPage> createState() => _CoursesPageState();
}
class _CoursesPageState extends State<CoursesPage> {
  final List<Course> courses = [
    Course('Mobile Development', 'CS301', 'Course instructor', 'Flutter and Dart', 'Important')
      ..entries.addAll([
        Entry('Flutter widgets', 'Row, Column and Container are layout widgets.', 'Lecture note'),
        Entry('Phase 1 submission', 'Submit the Flutter source code.', 'Important date', eventDate: DateTime(2026, 12, 10)),
        Entry('Flutter documentation', 'https://docs.flutter.dev', 'Resource'),
      ]),
    Course('Object Oriented Programming', 'CS202', 'Course instructor', 'Classes and objects', 'Normal')
      ..entries.add(Entry('Inheritance', 'A class can inherit from another class.', 'Lecture note')),
  ];
  Future<void> editCourse([Course? course]) async {
    final result = await Navigator.push<Course>(context, MaterialPageRoute(builder: (context) => CourseForm(course: course)));
    if (result != null) {
      setState(() {
        if (course == null) { courses.add(result); }
        else { result.entries = course.entries; courses[courses.indexOf(course)] = result; }
      });
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Courses Notebook'), actions: [
        IconButton(icon: const Icon(Icons.calendar_today), tooltip: 'Important dates', onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (context) => DatesPage(courses: courses)));
        }),
      ]),
      body: courses.isEmpty ? const Center(child: Text('No courses yet')) : ListView.builder(
        itemCount: courses.length,
        itemBuilder: (context, index) {
          final course = courses[index];
          return Card(margin: const EdgeInsets.all(8), child: ListTile(
            leading: Icon(Icons.book, color: course.color, size: 36),
            title: Text(course.name),
            subtitle: Text('${course.code} • ${course.entries.length} entries\n${course.importance}'),
            isThreeLine: true,
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (context) => NotebookPage(course: course)));
              if (mounted) setState(() {});
            },
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: course.favorite ? 'Remove from favorites' : 'Add to favorites',
                  icon: Icon(
                    course.favorite ? Icons.star : Icons.star_border,
                    color: course.favorite ? Colors.amber : Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      course.favorite = !course.favorite;
                    });
                  },
                ),
                PopupMenuButton<String>(onSelected: (value) async {
                  if (value == 'Edit') { await editCourse(course); }
                  else if (await confirmDelete(context) && mounted) { setState(() { courses.remove(course); }); }
                }, itemBuilder: (context) => const [PopupMenuItem(value: 'Edit', child: Text('Edit')), PopupMenuItem(value: 'Delete', child: Text('Delete'))]),
              ],
            ),
          ));
        }),
      floatingActionButton: FloatingActionButton(onPressed: () => editCourse(), child: const Icon(Icons.add)),
    );
  }
}

Future<bool> confirmDelete(BuildContext context) async {
  return await showDialog<bool>(context: context, builder: (context) => AlertDialog(
    title: const Text('Delete item?'), content: const Text('This cannot be undone.'), actions: [
      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
      TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
    ],
  )) ?? false;
}

class CourseForm extends StatefulWidget {
  final Course? course;
  const CourseForm({super.key, this.course});
  @override
  State<CourseForm> createState() => _CourseFormState();
}
class _CourseFormState extends State<CourseForm> {
  final formKey = GlobalKey<FormState>();
  late String name, code, instructor, description;
  late String importance;
  @override
  void initState() {
    super.initState();
    name = widget.course?.name ?? ''; code = widget.course?.code ?? '';
    instructor = widget.course?.instructor ?? ''; description = widget.course?.description ?? '';
    importance = widget.course?.importance ?? 'Normal';
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: Text(widget.course == null ? 'Add course' : 'Edit course')),
      body: Form(key: formKey, child: ListView(padding: const EdgeInsets.all(16), children: [
        inputField('Course name', name, (v) => name = v),
        inputField('Course code', code, (v) => code = v),
        inputField('Instructor', instructor, (v) => instructor = v),
        inputField('Description', description, (v) => description = v, requiredField: false),
        const Text('Course Importance'),
        DropdownButton<String>(
          value: importance,
          isExpanded: true,
          items: const [
            DropdownMenuItem(value: 'Normal', child: Text('Normal')),
            DropdownMenuItem(value: 'Important', child: Text('Important')),
            DropdownMenuItem(value: 'Featured', child: Text('Featured')),
          ],
          onChanged: (value) {
            setState(() {
              importance = value!;
            });
          },
        ),
        ElevatedButton(onPressed: () {
          if (formKey.currentState!.validate()) {
            formKey.currentState!.save();
            Navigator.pop(context, Course(name, code, instructor, description,
              importance, favorite: widget.course?.favorite ?? false));
          }
        }, child: const Text('Save')),
      ])));
  }
}

Widget inputField(String label, String value, Function(String) save, {bool requiredField = true, int lines = 1}) {
  return Padding(padding: const EdgeInsets.only(bottom: 12), child: TextFormField(
    initialValue: value, maxLines: lines, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
    validator: (v) => requiredField && (v == null || v.trim().isEmpty) ? 'Enter $label' : null,
    onSaved: (v) => save(v!.trim()),
  ));
}

class NotebookPage extends StatefulWidget {
  final Course course;
  const NotebookPage({super.key, required this.course});
  @override
  State<NotebookPage> createState() => _NotebookPageState();
}
class _NotebookPageState extends State<NotebookPage> {
  String search = '', type = 'All';
  bool bookmarksOnly = false;
  Future<void> editEntry([Entry? entry]) async {
    final result = await Navigator.push<Entry>(context, MaterialPageRoute(builder: (context) => EntryForm(entry: entry)));
    if (result != null) setState(() {
      if (entry == null) { widget.course.entries.add(result); }
      else { widget.course.entries[widget.course.entries.indexOf(entry)] = result; }
    });
  }
  @override
  Widget build(BuildContext context) {
    final List<Entry> visible = [];
    for (final entry in widget.course.entries) {
      if ((entry.title.toLowerCase().contains(search.toLowerCase()) || entry.content.toLowerCase().contains(search.toLowerCase())) &&
          (type == 'All' || entry.type == type) && (!bookmarksOnly || entry.bookmarked)) { visible.add(entry); }
    }
    return Scaffold(appBar: AppBar(title: Text(widget.course.name)),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${widget.course.code} | ${widget.course.instructor}'), Text(widget.course.description),
          const SizedBox(height: 10),
          TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search notes', border: OutlineInputBorder()), onChanged: (v) { setState(() { search = v; }); }),
          Row(children: [Expanded(child: DropdownButton<String>(isExpanded: true, value: type,
            items: ['All', ...types].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) { setState(() { type = v!; }); })),
            IconButton(tooltip: 'Bookmarks only', icon: Icon(bookmarksOnly ? Icons.bookmark : Icons.bookmark_border), onPressed: () { setState(() { bookmarksOnly = !bookmarksOnly; }); })]),
        ])),
        Expanded(child: visible.isEmpty ? const Center(child: Text('No entries found')) : ListView.builder(itemCount: visible.length, itemBuilder: (context, index) {
          final entry = visible[index];
          return EntryCard(entry: entry, onOpen: () => Navigator.push(context, MaterialPageRoute(builder: (context) => EntryDetails(entry: entry))),
            onBookmark: () { setState(() { entry.bookmarked = !entry.bookmarked; }); },
            onEdit: () => editEntry(entry), onDelete: () async {
              if (await confirmDelete(context) && mounted) setState(() { widget.course.entries.remove(entry); });
            });
        })),
      ]), floatingActionButton: FloatingActionButton(onPressed: () => editEntry(), child: const Icon(Icons.add)));
  }
}

class EntryCard extends StatelessWidget {
  final Entry entry;
  final VoidCallback onOpen, onBookmark, onEdit, onDelete;
  const EntryCard({super.key, required this.entry, required this.onOpen, required this.onBookmark, required this.onEdit, required this.onDelete});
  @override
  Widget build(BuildContext context) {
    return Card(margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: ListTile(
      title: Text(entry.title), subtitle: Text('${entry.type}\n${dateText(entry.createdAt)}'), isThreeLine: true, onTap: onOpen,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(icon: Icon(entry.bookmarked ? Icons.bookmark : Icons.bookmark_border), onPressed: onBookmark),
        PopupMenuButton<String>(onSelected: (v) { if (v == 'Edit') { onEdit(); } else { onDelete(); } }, itemBuilder: (context) => const [PopupMenuItem(value: 'Edit', child: Text('Edit')), PopupMenuItem(value: 'Delete', child: Text('Delete'))]),
      ]),
    ));
  }
}

class EntryDetails extends StatelessWidget {
  final Entry entry;
  const EntryDetails({super.key, required this.entry});
  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: const Text('Entry details')), body: ListView(padding: const EdgeInsets.all(16), children: [
      Text(entry.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      Text(entry.type), Text('Created: ${dateText(entry.createdAt)}'),
      if (entry.eventDate != null) Text('Event: ${dateText(entry.eventDate!)}'),
      const Divider(), Text(entry.content, style: const TextStyle(fontSize: 17)),
    ]));
  }
}

class EntryForm extends StatefulWidget {
  final Entry? entry;
  const EntryForm({super.key, this.entry});
  @override
  State<EntryForm> createState() => _EntryFormState();
}
class _EntryFormState extends State<EntryForm> {
  final formKey = GlobalKey<FormState>();
  late String title, content, type;
  DateTime? eventDate;
  @override
  void initState() {
    super.initState(); title = widget.entry?.title ?? ''; content = widget.entry?.content ?? '';
    type = widget.entry?.type ?? types.first; eventDate = widget.entry?.eventDate;
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: Text(widget.entry == null ? 'Add entry' : 'Edit entry')),
      body: Form(key: formKey, child: ListView(padding: const EdgeInsets.all(16), children: [
        inputField('Title', title, (v) => title = v),
        DropdownButton<String>(isExpanded: true, value: type, items: types.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) { setState(() { type = v!; }); }),
        inputField('Content', content, (v) => content = v, lines: 5),
        Row(children: [Expanded(child: TextButton(onPressed: () async {
          final date = await showDatePicker(context: context, initialDate: eventDate ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
          if (date != null && mounted) setState(() { eventDate = date; });
        }, child: Text(eventDate == null ? 'Choose event date' : dateText(eventDate!)))),
        IconButton(onPressed: () { setState(() { eventDate = null; }); }, icon: const Icon(Icons.clear))]),
        ElevatedButton(onPressed: () {
          if (!formKey.currentState!.validate()) return;
          if (type == 'Important date' && eventDate == null) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose an event date'))); return;
          }
          formKey.currentState!.save();
          Navigator.pop(context, Entry(title, content, type, eventDate: eventDate, bookmarked: widget.entry?.bookmarked ?? false, createdAt: widget.entry?.createdAt));
        }, child: const Text('Save')),
      ])));
  }
}

class DatesPage extends StatelessWidget {
  final List<Course> courses;
  const DatesPage({super.key, required this.courses});
  @override
  Widget build(BuildContext context) {
    final List<Entry> dates = [];
    final Map<Entry, String> names = {};
    for (final course in courses) {
      for (final entry in course.entries) {
        if (entry.eventDate != null) { dates.add(entry); names[entry] = course.name; }
      }
    }
    dates.sort((a, b) => a.eventDate!.compareTo(b.eventDate!));
    return Scaffold(appBar: AppBar(title: const Text('Important dates')), body: dates.isEmpty ? const Center(child: Text('No important dates')) : ListView.builder(itemCount: dates.length, itemBuilder: (context, index) {
      final entry = dates[index];
      return Card(child: ListTile(leading: const Icon(Icons.event), title: Text(entry.title), subtitle: Text('${names[entry]}\n${dateText(entry.eventDate!)}'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => EntryDetails(entry: entry)))));
    }));
  }
}
