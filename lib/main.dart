import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, FlutterAuthClientOptions;

import 'pages/courses_page.dart';
import 'pages/login_page.dart';
import 'services/notebook_api.dart';
import 'widgets/shared.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: project,
    publishableKey: publicKey,
    authOptions: FlutterAuthClientOptions(localStorage: SessionStorage()),
  );
  runApp(MyApp(api: NotebookApi(Supabase.instance.client)));
}

class MyApp extends StatelessWidget {
  final NotebookApi api;
  const MyApp({super.key, required this.api});

  // A session can also end while the student is inside a notebook.
  @override
  Widget build(BuildContext context) => StreamBuilder<void>(
    stream: api.authChanges,
    builder: (context, _) => MaterialApp(
      key: ValueKey(api.uid),
      title: 'My Courses Notebook',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        cardTheme: const CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.only(bottom: 12),
          clipBehavior: Clip.antiAlias,
        ),
        scaffoldBackgroundColor: paper,
        colorScheme: ColorScheme.fromSeed(seedColor: pine, primary: pine, surface: Colors.white),
        appBarTheme: const AppBarTheme(
          backgroundColor: paper,
          foregroundColor: ink,
          centerTitle: false,
          scrolledUnderElevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 52)),
        ),
      ),

      home: api.uid == null ? LoginPage(api) : CoursesPage(api),
    ),
  );
}
