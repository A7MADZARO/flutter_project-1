# Notebook assistant test report

[Setup](../README.md) · [Schema and policies](database.md)

**Local run, 2026-12-30** · Application revision `f0a2ed1` · Node.js 24.21.0

Run `node --test checks/assistant.mjs` from the repository root. The [test harness](../checks/assistant.mjs) executes the actual [Edge Function](../supabase/functions/notebook-ai/index.ts) with simulated Auth, database and Gemini responses. It inspects the outgoing query, selected excerpts, source mapping and returned HTTP status. The example answers are fixtures. No live model generated them and no credentials are needed.

**Result** — 8 passed out of 9. Case 9 reproduced a wrong selection. Node reports it as a known `TODO`, so a zero exit code does not mean all nine expectations were met.

## Sample data

| Course | Created | Lecture content | Label |
| --- | --- | --- | --- |
| Flutter (CS301) | 2026-01-01 | Widget basics | F1 |
| Flutter (CS301) | 2026-01-03 | Rows and columns | F2 |
| OOP (CS201) | 2026-01-04 | Inheritance | O1 |

All three fixtures use the title `Layout`. Only case 2 includes O1. For a manual replay, create the notes in the order above. The app assigns creation times.

## Expected and actual results

| # | Input | Expected | Actual | Result |
| --- | --- | --- | --- | --- |
| 1 | Flutter only, “What did we cover in the last Flutter lecture?” | Filter by owner and course, send F2 and map citation 1 to its ID. | Caller token and both filters present. Returned “Rows and columns” with F2's ID. | Pass |
| 2 | Same question across all courses | Choose F2 even though O1 is newer. | No course filter. Only F2 was sent and cited. | Pass |
| 3 | Flutter only, “Inheritance?” | No relevant entry. Skip Gemini. | No model request, empty answer and sources. | Pass |
| 4 | Provider returns unsupported date `2028-05-03` or citation 9 | Reject both unsupported responses. | Empty answer and sources in both runs. | Pass |
| 5 | Summarize F2 | Send F2 alone and return the summary draft with its source. | “Layout concepts” and F2's ID. | Pass |
| 6 | Organize F2 | Send F2 alone and return the organized draft with its source. | “Layout” heading, Rows and Columns bullets, F2's ID. | Pass |
| 7 | Simulate provider HTTP 429 and 500 | Preserve rate limit and map failure to a gateway error. | HTTP 429 and 502 respectively. | Pass |
| 8 | Omit the bearer token | Reject before accessing notes or Gemini. | HTTP 401, neither service called. | Pass |
| 9 | Flutter only, “Did we cover widget in the last lecture?” | Select F2 by recency even though F1 mentions widget. | Selected F1, “Widget basics”. The keyword score outweighed recency. | **Known failure** |

## Flutter checks

`flutter test` passed all 23 tests locally. Two [widget tests](../test/widget_test.dart) exercise assistant behavior with a fake API.

| Scenario | Expected | Observed |
| --- | --- | --- |
| Unknown question, quota error, then successful question | Show feedback and let the user open the source. | Insufficient information and rate-limit messages appeared, then the cited entry opened. |
| Preview, cancel, then approve a summary | Keep the original until explicit approval. | Zero writes after cancel, one write after confirmation. |

## Live demo checklist

**Pending** — No deployed Supabase or Gemini calls were made in this run. Use synthetic data only. Record the date, deployed revision, returned answer and opened source for each live run. Never include tokens.

| Action | Expected behavior | Live observation |
| --- | --- | --- |
| Repeat cases 1–3 and 9. Open each citation. | Match the requested course and latest lecture. A missing fact should be acknowledged. | Pending |
| Add an OOP Important date with an event date next Tuesday in the next calendar week. Ask “What important dates do I have next week?” | Cite the OOP entry with its saved date across all courses. Exclude it in Flutter-only scope. | Pending |
| Summarize and organize F2. Cancel one draft, approve the other and reopen the note. | Preserve the original after cancellation. Persist only the approved text. | Pending |
| Disconnect the test device during a question, reconnect and retry. | Show recoverable feedback. The notebook should remain usable. | Pending |
| Repeat with a second test account as described in the [isolation check](database.md#verify-the-deployment). | Never return the first user's content or sources. | Pending |
