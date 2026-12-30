# Notebook assistant test report

[Setup](../README.md) · [Schema and policies](database.md)

**Live Gemini run, 2026-12-30** · [Six scenarios passed with the deployed function](gemini-live-results.md). The report includes the exact prompts, expected results, returned answers and source entries.

**Local run, 2026-12-30** · Latest-lecture fix · Node.js 24.21.0

Run `node --test checks/assistant.mjs` from the repository root. The [test harness](../checks/assistant.mjs) executes the actual [Edge Function](../supabase/functions/notebook-ai/index.ts) with simulated Auth, database and Gemini responses. It inspects the outgoing query, selected excerpts, source mapping and returned HTTP status. The example answers are fixtures. No live model generated them and no credentials are needed.

**Result** — 12 passed out of 12, with no skipped cases. Case 9 previously selected F1 because of a keyword. The function now filters lectures before applying the row limit and preserves newest-first order. Across courses, it looks for a course name or code among the latest 150 lectures and otherwise uses the newest lecture.

## Sample data

| Course | Created | Lecture content | Label |
| --- | --- | --- | --- |
| Flutter (CS301) | 2026-01-01 | Widget basics | F1 |
| Flutter (CS301) | 2026-01-03 | Rows and columns | F2 |
| OOP (CS201) | 2026-01-04 | Inheritance | O1 |

All three fixtures use the title `Layout`. Cases 2 and 10 include O1. For a manual replay, create the notes in the order above. The app assigns creation times.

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
| 9 | Flutter only, “Did we cover widget in the last lecture?” | Select F2 by recency even though F1 mentions widget. | Sent F2 only, with a lecture filter and query limit of one. | Pass |
| 10 | “شو أخذنا بآخر محاضرة cs301 عن Widget؟” across courses | Match CS301 despite case and punctuation. | Sent F2, excluding newer O1 and older F1. | Pass |
| 11 | Only a Resource exists | Do not substitute a resource for a lecture. | Empty answer and sources, no provider call. | Pass |
| 12 | “What did we record about Widget?” | Normal keyword search should still find F1. | Returned “Widget basics” with F1's ID. | Pass |

## Flutter checks

`flutter test` passed all 23 tests locally. Two [widget tests](../test/widget_test.dart) exercise assistant behavior with a fake API.

| Scenario | Expected | Observed |
| --- | --- | --- |
| Unknown question, quota error, then successful question | Show feedback and let the user open the source. | Insufficient information and rate-limit messages appeared, then the cited entry opened. |
| Preview, cancel, then approve a summary | Keep the original until explicit approval. | Zero writes after cancel, one write after confirmation. |

## Live coverage and remaining demo checks

The [live Gemini run](gemini-live-results.md) used a separate set of sample entries from the local tests. The two-account isolation check ran independently.

| Action | Expected behavior | Live observation |
| --- | --- | --- |
| Ask about the latest lecture and an unknown classroom. | Match the requested course and avoid inventing facts. | Both English and Arabic questions returned PINE-73 with the Layout source. The classroom question returned no answer or sources. Opening citations on a device remains untested. |
| Ask about next week's dates across courses. | Cite the OOP submission with its saved date. | Returned 2027-01-05 and the correct entry. Exclusion in Flutter-only scope remains untested. |
| Summarize and organize Layout. Reload the note. | Preserve the original until approval. | Both drafts cited Layout. The original was unchanged. Cancel and approval were exercised in widget tests only. |
| Disconnect the test device during a question, reconnect and retry. | Show recoverable feedback. The notebook should remain usable. | Pending |
| Query the other account's test course in both directions. | Never return the other user's content or sources. | Passed. Both requests returned empty answers and source lists. See the [isolation check](database.md#verify-the-deployment). |
