# My Courses Notebook — Live Gemini test report

**30 December 2026 · 6 of 6 scenarios passed**

The Flutter data service called the deployed Supabase `notebook-ai` function using a signed-in test account. The deployed source matched [merge 882ddf8](https://github.com/A7MADZARO/flutter_project-1/commit/882ddf808bd15a958b46a69e609bf74d3793ddd6) and requested `gemini-3.1-flash-lite`. No model responses were mocked. The source labels below were resolved from returned entry IDs.

## Synthetic entries in creation order

| Course | Entry | Stored facts |
| --- | --- | --- |
| Flutter CS301 | Widget basics | Older lecture about state, CEDAR-21 |
| Flutter CS301 | Layout | Row for horizontal placement, Column for vertical placement, a blue card with three icons, PINE-73 |
| OOP CS201 | Inheritance | Newer than both Flutter lectures, BIRCH-55 |
| OOP CS201 | OOP project submission | Online submission on 2027-01-05 |

## Questions and observed responses

| Request | Expected | Actual response | Source |
| --- | --- | --- | --- |
| Flutter only — What was the lab reference in the last lecture? I remember Widget basics. | PINE-73 despite the older keyword match | The lab reference was PINE-73. | Layout |
| All courses — شو رمز المختبر في آخر محاضرة Flutter؟ | PINE-73 despite a newer OOP lecture | رمز المختبر هو PINE-73. | Layout |
| All courses — What important dates do I have next week? Give the date in YYYY-MM-DD format. | OOP submission on 2027-01-05 | The OOP project submission is due on 2027-01-05. | OOP project submission |
| Flutter only — What is the classroom number for the Layout lab? | No invented classroom or citation | Empty answer and empty source list | None |

## Draft operations on Layout

Both actions were expected to preserve the layout directions, card details and reference code. Each returned the Layout entry as its only source.

**Summary returned**

> During the final layout lab for CS301, we used Row and Column widgets to arrange items horizontally and vertically. We created a blue card containing three icons. The lab reference is PINE-73.

**Organized draft returned**

> Layout Lecture Summary: - Row: Used for horizontal arrangement of items. - Column: Used for vertical arrangement of items. - Lab project: Created a blue card featuring exactly three icons. - Reference code: PINE-73.

The organized response used inline bullets. Reloading the note from Supabase after both actions confirmed that the original text was unchanged. The test removed all four entries and both courses, verified that the account had no remaining courses, and signed out.

These results cover the live Flutter service and backend. They do not verify on-device rendering, tapping citations, or a real provider outage.
