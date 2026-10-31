import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, readFile, writeFile, mkdir, stat, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { withState, enroll, hash } from '../server/state.ts';
const execute = promisify(execFile);

test('enrollment replaces credentials, sessions and in-flight assertions without storing the secret', async t => {
  const root = await mkdtemp(join(tmpdir(), 'yagura-state-'));
  t.after(() => rm(root, { recursive: true, force: true }));
  const first = await enroll(root, 'https://example.test');
  const token = first.split('#')[1];
  await withState(root, state => {
    assert.equal(state.enrollment!.hash, hash(token));
    state.credentials.push({ id: 'old', publicKey: 'old', counter: 0 });
    state.sessions.old = Date.now() + 60000;
    state.ceremonies.old = { kind: 'login', challenge: 'old', expires: Date.now() + 60000 };
  });
  const second = await enroll(root, 'https://example.test');
  const text = await readFile(join(root, 'state.json'), 'utf8');
  const state = JSON.parse(text);
  assert.notEqual(first, second); assert.notEqual(state.enrollment.hash, hash(token));
  assert.deepEqual(state.credentials, []); assert.deepEqual(state.sessions, {}); assert.deepEqual(state.ceremonies, {});
  assert.ok(!text.includes(second.split('#')[1]));
  assert.equal((await stat(join(root, 'state.json'))).mode & 0o777, 0o600);
});

test('separate processes serialize state mutations', async t => {
  const root = await mkdtemp(join(tmpdir(), 'yagura-race-'));
  t.after(() => rm(root, { recursive: true, force: true }));
  await withState(root, state => { state.owner = '0'; });
  const script = `import {withState} from ${JSON.stringify(new URL('../server/state.ts', import.meta.url).href)};
    await withState(process.argv[1], async state => { const value = Number(state.owner); await new Promise(r => setTimeout(r, 30)); state.owner = String(value + 1); });`;
  await Promise.all(Array.from({ length: 6 }, () => execute(process.execPath, ['--input-type=module', '-e', script, root])));
  assert.equal(await withState(root, state => state.owner, false), '6');
});

test('corrupt state and crash-left locks fail closed', async t => {
  const root = await mkdtemp(join(tmpdir(), 'yagura-fail-'));
  t.after(() => rm(root, { recursive: true, force: true }));
  const path = join(root, 'state.json');
  await writeFile(path, '{broken');
  await assert.rejects(enroll(root, 'https://example.test'), SyntaxError);
  assert.equal(await readFile(path, 'utf8'), '{broken');
  await mkdir(join(root, 'state.lock'));
  await assert.rejects(enroll(root, 'https://example.test'), /state locked/);
  assert.equal(await readFile(path, 'utf8'), '{broken');
});
