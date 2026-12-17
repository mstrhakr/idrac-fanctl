import { test } from 'node:test';
import assert from 'node:assert/strict';
import { assertNewRelease, assertRetryDraft, releaseInput } from './release.mjs';

const sha = 'a'.repeat(40);

test('accepts only version tags matching the requested channel and full revision', () => {
  assert.equal(releaseInput('normal', 'v0.1.0', sha).tag, 'v0.1.0');
  assert.equal(releaseInput('rc', 'v0.1.0-rc.1', sha).channel, 'rc');
  for (const [channel, tag, revision] of [
    ['normal', 'v0.1.0-rc.1', sha],
    ['rc', 'v0.1.0-rc.0', sha],
    ['normal', 'v1.0.0', sha],
    ['normal', 'v0.1.0', 'abc'],
  ]) assert.throws(() => releaseInput(channel, tag, revision));
});

test('stable retries require a matching existing draft for the exact commit', () => {
  const draft = { draft: true, tag_name: 'v0.1.0', target_commitish: sha };
  assert.doesNotThrow(() => assertRetryDraft('v0.1.0', sha, [draft]));
  assert.throws(() => assertRetryDraft('v0.1.0', sha, []));
  assert.throws(() => assertRetryDraft('v0.1.0', 'b'.repeat(40), [draft]));
  assert.throws(() => assertRetryDraft('v0.1.0', sha, [{ ...draft, draft: false }]));
});

test('rejects published duplicates and versions older than stable or the same channel', () => {
  const releases = [
    { tag_name: 'v0.1.0', draft: false },
    { tag_name: 'v0.2.0-rc.2', draft: false },
    { tag_name: 'v0.3.0', draft: true },
  ];
  assert.throws(() => assertNewRelease('normal', 'v0.1.0', releases));
  assert.throws(() => assertNewRelease('rc', 'v0.2.0-rc.1', releases));
  assert.throws(() => assertNewRelease('beta', 'v0.1.0-beta.1', releases));
  assert.doesNotThrow(() => assertNewRelease('rc', 'v0.2.0-rc.3', releases));
  assert.doesNotThrow(() => assertNewRelease('normal', 'v0.3.0', releases));
});
