# Database and access policies

[Setup](../README.md) · [AI tests](ai-tests.md)

## How the records fit together

One Supabase Auth user can own several courses. Each course has a single notebook containing zero or more notes. A note can point to one image. The dotted line represents a file path, not a database foreign key.

```mermaid
erDiagram
    AUTH_USERS ||--o{ COURSES : owns
    COURSES ||--o{ NOTES : contains
    NOTES }o..o| STORAGE_OBJECTS : references
    AUTH_USERS {
        uuid id PK
        text email
        jsonb raw_user_meta_data
    }
    COURSES {
        uuid id PK
        uuid user_id FK
        text name
        text code
        text instructor
        text description
        text color
        timestamptz created_at
    }
    NOTES {
        uuid id PK
        uuid course_id FK
        text title
        text content
        text category
        timestamptz created_at
        date event_date
        boolean is_bookmarked
        text attachment_path
    }
    STORAGE_OBJECTS {
        uuid id PK
        text bucket_id
        text name
    }
```

This diagram shows the logical schema used by Flutter. See the [metadata query](inspect.sql) for exact deployed types, defaults and constraints.

| Record | How the app uses it |
| --- | --- |
| `auth.users` | Registration saves `full_name` in user metadata. The profile reads it and the authenticated email. No separate profile table is required by this client. |
| `public.courses` | `user_id` references `auth.users.id`. Flutter sends the five descriptive fields. The database must supply the ID, current owner and creation time on insert. |
| `public.notes` | `course_id` references `courses.id`. The database supplies the ID and creation time. All five categories share this table. Event date and image path are optional. |
| `storage.objects` | In `notebook-images`, the object name matches `notes.attachment_path`, for example `<user-uuid>/<filename>.png`. The app accepts JPEG, PNG and WebP up to 3,145,728 bytes. |

The [note model](../lib/models/note.dart) defines Lecture note, Important date, Announcement, Resource and General note. The [data service](../lib/services/notebook_api.dart) loads both tables by creation time. It relies on row-level security (RLS) for owner isolation even when no course is selected.

## Who can read or change data?

The following summarizes the reviewed dashboard policies. The SQL expressions show equivalent ownership checks, not an export of the deployed definitions.

| Resource | Role and operations | Ownership check |
| --- | --- | --- |
| `courses_owner` on `public.courses` | Authenticated users, SELECT / INSERT / UPDATE / DELETE | `user_id = auth.uid()` |
| `notes_owner` on `public.notes` | Authenticated users, SELECT / INSERT / UPDATE / DELETE | The parent course must belong to the current user, as shown below. |
| `storage.objects` | SELECT and INSERT | The bucket must be `notebook-images` and the first folder must match the user's UUID. |
| `storage.objects` | DELETE | A delete policy exists. Its exact condition still needs verification against the same bucket and folder rule. |

```sql
-- Note ownership
exists (
  select 1 from public.courses c
  where c.id = notes.course_id and c.user_id = auth.uid()
)

-- Expected object ownership
bucket_id = 'notebook-images'
and (storage.foldername(name))[1] = auth.uid()::text
```

`USING` limits which existing rows can be selected, updated or deleted. `WITH CHECK` validates new values on insert and update. Together they prevent transferring a course to another owner or moving a note into another user's course. Image replacement uploads a new file and removes the old one after the note is saved.

The [Edge Function](../supabase/functions/notebook-ai/index.ts) validates the caller with Supabase Auth and forwards the same bearer token to the database. It filters on `courses.user_id` and optionally `course_id`. It uses no service-role key. For questions, it reads up to 150 candidates and sends at most five excerpts of 950 characters each. Draft requests use one note of up to 6,000 characters.

## Verify the deployment

1. In the intended project's SQL Editor, run [inspect.sql](inspect.sql). It reads configuration only. Verify RLS, both foreign keys, the owner default or equivalent trigger, and the private bucket setting. Review all applicable policies for broader grants, including DELETE on images.
2. Sign in as test user A. Create a disposable course, add a note with an image, reopen the app and check that the session, note and image persist.
3. Sign out and sign in as test user B. Create a different course. A's course, image and note should be absent from B's lists, search and AI sources. Repeat in reverse. Use only synthetic data.
4. With B's normal session, verify the backend returns no A rows when filtering by A's test IDs and denies download of A's test path. Verify that B cannot insert a note into A's course. Confirm A's data remains unchanged. Do not use privileged dashboard credentials to simulate B.
5. Each user should be able to edit and delete their own sample records. Record the actual outcome before the demo.

### Live results on 2026-12-30

Two independent Supabase clients used the Flutter data service with the public project key and separate test sessions. These checks ran against the hosted project, without a device UI or admin credentials.

| Check | Observed result |
| --- | --- |
| Register, sign out and sign back in | Both accounts authenticated independently. |
| Own data | Both created and edited a course, added and bookmarked a lecture, and uploaded and downloaded a PNG. |
| Cross-account reads | Each saw only its own course and note. Direct lookups of the other IDs returned no rows. Both cross-account image downloads were denied. |
| Cross-account writes | Updating the other note affected zero rows. Adding a note to the other course was denied in both directions. Original titles stayed unchanged. |
| Assistant | The deployed function returned no answer or sources for the other account's course in either direction. |
| Cleanup | Both users deleted their notes and courses, saw empty notebooks and signed out. The immediate post-delete image checks were inconclusive. A subsequent dashboard check showed an empty bucket. |

This run did not test session persistence after a device restart or deletion of another account's image.
