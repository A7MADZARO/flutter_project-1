# My Courses Notebook

A Flutter app for keeping course notes, images, bookmarks and important dates in Supabase. The optional assistant answers questions from saved entries and previews summaries or reorganized notes before replacement.

[Database diagram and security policies](docs/database.md) · [AI test cases and results](docs/ai-tests.md) · [Read-only schema check](docs/inspect.sql)

All six [live Gemini scenarios](docs/gemini-live-results.md) passed on 30 December 2026. The report includes the expected answers, actual responses and source entries.

## Run the mobile app

Use Flutter with the Dart SDK supported by [pubspec.lock](pubspec.lock) (Flutter 3.47.0 or newer, Dart 3.13.x or newer within 3.x), Git and an Android emulator or connected device. Start the device before running these commands.

```sh
git clone https://github.com/A7MADZARO/flutter_project-1.git
cd flutter_project-1
flutter doctor
flutter pub get
flutter devices
flutter run
```

If several targets appear, use `flutter run -d DEVICE_ID` with an ID from `flutter devices`. For an existing checkout, start at `flutter doctor` in the project root.

1. The default build connects to the existing course project configured in [notebook_api.dart](lib/services/notebook_api.dart). Changes made in the app are saved there. Use a dedicated test account and sample notes.
2. Register with a name, email and password. Confirm the email if required, then sign in. Create a course and add a lecture note. Reopen the app to check that the session and data persist.
3. Open **Ask your notebook** for all courses or **Ask this course** inside a notebook. Open a note to summarize or organize it. Ordinary notebook features work independently of Gemini.

## Backend configuration

The existing hosted project needs no redeployment to run the client. For a different prepared Supabase project, replace both placeholders in this command.

```sh
flutter run --dart-define=SUPABASE_URL=https://PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

- Enable email/password authentication. Check that `courses` and `notes`, their defaults, foreign keys, authenticated access and RLS match the [database guide](docs/database.md). The metadata query inspects an existing setup and does not create tables.
- Use a private `notebook-images` bucket with a 3 MB limit and per-user folder policies. Verify image upload, download and deletion using disposable records.
- For the assistant, the project maintainer sets `GEMINI_API_KEY` in Supabase Edge Function secrets. The function reads `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEYS` or `SUPABASE_ANON_KEY` from the server environment. Keep Gemini and service-role credentials out of Flutter and Git.
- To deploy to your own prepared backend, sign in to the Supabase CLI with `supabase login`. From the repository root, use `supabase functions deploy notebook-ai --project-ref PROJECT_REF` with the intended project reference. The [function](supabase/functions/notebook-ai/index.ts) currently requests `gemini-3.1-flash-lite`. Check model access and quota if the provider rejects requests.

## Run local checks

```sh
flutter analyze
flutter test
node --test checks/assistant.mjs
```

The last command uses Node.js 24 and needs no npm install. The [test report](docs/ai-tests.md) covers lecture selection, live two-account isolation and remaining demo checks.
