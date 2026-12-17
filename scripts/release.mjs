import semver from 'semver';

export function releaseInput(channel, tag, revision) {
  if (!['normal', 'beta', 'rc'].includes(channel)) throw new Error('Unsupported release channel');
  const match = /^v0\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-(beta|rc)\.([1-9]\d*))?$/.exec(tag);
  if (!match || (match[3] ?? 'normal') !== channel) {
    throw new Error('Expected v0.x.y, v0.x.y-beta.N, or v0.x.y-rc.N matching the channel');
  }
  if (!/^[a-f0-9]{40}$/.test(revision)) throw new Error('An exact full commit SHA is required');
  return { channel, tag, revision };
}

export function assertNewRelease(channel, tag, releases) {
  for (const release of releases) {
    if (release.draft) continue;
    if (release.tag_name === tag) throw new Error('Published release already exists');
    const previous = release.tag_name.replace(/^v/, '');
    if (!semver.valid(previous)) continue;
    const previousChannel = semver.prerelease(previous)?.[0] ?? 'normal';
    if ((previousChannel === 'normal' || previousChannel === channel) && !semver.gt(tag.slice(1), previous)) {
      throw new Error(`Release must be newer than ${release.tag_name}`);
    }
  }
}

export function assertRetryDraft(tag, revision, releases) {
  const drafts = releases.filter(release => release.draft && release.tag_name === tag);
  if (drafts.length !== 1 || drafts[0].target_commitish !== revision) {
    throw new Error('Stable retry requires an existing draft for the exact revision');
  }
}
