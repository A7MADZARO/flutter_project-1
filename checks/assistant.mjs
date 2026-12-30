// Run the repository's Edge Function with in-memory HTTP responses only.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import vm from 'node:vm';

const source = new URL('../supabase/functions/notebook-ai/index.ts', import.meta.url);
const code = stripTypeScriptTypes(readFileSync(source, 'utf8'));
const uid = '11111111-1111-4111-8111-111111111111';
const courseId = '22222222-2222-4222-8222-222222222222';
const entryId = '33333333-3333-4333-8333-333333333333';
const latest = {
  id: entryId, category: 'Lecture note', title: 'Layout', content: 'Rows and columns',
  created_at: '2026-01-03', event_date: null, courses: { name: 'Flutter', code: 'CS301' },
};
const older = { ...latest, id: 'old', created_at: '2026-01-01', content: 'Widget basics' };
const other = { ...latest, id: 'other', created_at: '2026-01-04',
  content: 'Inheritance', courses: { name: 'OOP', code: 'CS201' } };
const ask = { action: 'ask', question: 'What did we cover in the last Flutter lecture?', courseId };

async function run(body, { rows = [latest, older], answer = latest.content, sources = [1],
  status = 200, authenticated = true } = {}) {
  let handler, query, prompt, authorization;
  const env = { SUPABASE_URL: 'https://mock.invalid', SUPABASE_ANON_KEY: 'mock', GEMINI_API_KEY: 'mock' };
  const Deno = { serve: fn => { handler = fn; }, env: { get: key => env[key] } };
  const fetch = async (url, options) => {
    if (url.endsWith('/auth/v1/user')) return Response.json({ id: uid });
    if (url.includes('/rest/v1/notes?')) {
      query = new URL(url).searchParams;
      authorization = options.headers.Authorization;
      return Response.json(rows);
    }
    prompt = JSON.parse(JSON.parse(options.body).contents[0].parts[0].text);
    const text = JSON.stringify({ answer, sources });
    return Response.json({ candidates: [{ finishReason: 'STOP', content: { parts: [{ text }] } }] },
      { status });
  };
  vm.runInNewContext(code, { Deno, fetch, Response, URLSearchParams, AbortSignal, DOMException });
  const res = await handler(new Request('https://mock.invalid', {
    method: 'POST', headers: authenticated ? { Authorization: 'Bearer mock' } : {},
    body: JSON.stringify(body),
  }));
  return { query, authorization, prompt, status: res.status, data: await res.json() };
}

test('Selected course, owner filter and source mapping', async () => {
  const r = await run(ask);
  assert.equal(r.authorization, 'Bearer mock');
  assert.equal(r.query.get('courses.user_id'), 'eq.' + uid);
  assert.equal(r.query.get('course_id'), 'eq.' + courseId);
  assert.deepEqual(r.prompt.notes.map(n => n.text), [latest.content]);
  assert.deepEqual(r.data, { answer: latest.content, sources: [entryId] });
});

test('All courses, latest Flutter lecture', async () => {
  const r = await run({ ...ask, courseId: null }, { rows: [other, latest, older] });
  assert.equal(r.query.has('course_id'), false);
  assert.deepEqual(r.prompt.notes.map(n => n.text), [latest.content]);
  assert.deepEqual(r.data.sources, [entryId]);
});

test('Missing information skips Gemini', async () => {
  const r = await run({ ...ask, question: 'Inheritance?' });
  assert.equal(r.prompt, undefined);
  assert.deepEqual(r.data, { answer: '', sources: [] });
});

test('Reject an unsupported date or citation', async () => {
  for (const options of [{ answer: '2028-05-03' }, { sources: [9] }]) {
    const r = await run(ask, options);
    assert.ok(r.prompt);
    assert.deepEqual(r.data, { answer: '', sources: [] });
  }
});

for (const action of ['summarize', 'organize']) {
  test(action + ' uses one entry and returns a draft', async () => {
    const answer = action === 'summarize' ? 'Layout concepts' : 'Layout\n- Rows\n- Columns';
    const r = await run({ action, entryId }, { rows: [latest], answer });
    assert.equal(r.query.get('id'), 'eq.' + entryId);
    assert.equal(r.prompt.action, action);
    assert.deepEqual(r.prompt.notes.map(n => n.text), [latest.content]);
    assert.deepEqual(r.data, { answer, sources: [entryId] });
  });
}

test('Quota and provider failure', async () => {
  for (const [status, expected] of [[429, 429], [500, 502]]) {
    const r = await run(ask, { status });
    assert.ok(r.prompt);
    assert.equal(r.status, expected);
  }
});

test('Missing token blocks access', async () => {
  const r = await run(ask, { authenticated: false });
  assert.equal(r.status, 401);
  assert.equal(r.query, undefined);
  assert.equal(r.prompt, undefined);
});

test('Latest lecture takes priority over older keyword matches', async () => {
  const r = await run({ ...ask, question: 'Did we cover widget in the last lecture?' });
  assert.equal(r.query.get('category'), 'eq.Lecture note');
  assert.equal(r.query.get('order'), 'created_at.desc,id.desc');
  assert.equal(r.query.get('limit'), '1');
  assert.deepEqual(r.prompt.notes.map(n => n.text), [latest.content]);
  assert.deepEqual(r.data.sources, [entryId]);
});

test('Arabic question identifies a course by code across notebooks', async () => {
  const r = await run({ action: 'ask', question: 'شو أخذنا بآخر محاضرة cs301 عن Widget؟' },
    { rows: [other, latest, older] });
  assert.equal(r.query.get('category'), 'eq.Lecture note');
  assert.equal(r.query.get('limit'), '150');
  assert.deepEqual(r.prompt.notes.map(n => n.text), [latest.content]);
});

test('No lectures means no answer even if another note matches', async () => {
  const r = await run(ask, { rows: [{ ...latest, category: 'Resource' }] });
  assert.equal(r.prompt, undefined);
  assert.deepEqual(r.data, { answer: '', sources: [] });
});

test('Ordinary keyword questions still find older material', async () => {
  const r = await run({ ...ask, question: 'What did we record about Widget?' },
    { answer: older.content });
  assert.equal(r.query.has('category'), false);
  assert.deepEqual(r.data, { answer: older.content, sources: [older.id] });
});
