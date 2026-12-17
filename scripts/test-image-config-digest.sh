#!/usr/bin/env bash
set -euo pipefail

filter=scripts/image-config-digest.jq
digest=sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
other=sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa

check() {
  local actual
  actual="$(jq -erf "$filter" <<< "$1")"
  [[ "$actual" == "$digest" ]]
}

check "{\"SchemaV2Manifest\":{\"config\":{\"digest\":\"$digest\"}}}"
check "{\"OCIManifest\":{\"config\":{\"digest\":\"$digest\"}}}"
check "[
  {\"Descriptor\":{\"platform\":{\"os\":\"unknown\",\"architecture\":\"unknown\"}},\"OCIManifest\":{\"config\":{\"digest\":\"$other\"}}},
  {\"Descriptor\":{\"platform\":{\"os\":\"linux\",\"architecture\":\"amd64\"}},\"OCIManifest\":{\"config\":{\"digest\":\"$digest\"}}}
]"

for manifest in \
  '[]' \
  '{}' \
  '[{"Descriptor":{"platform":{"os":"linux","architecture":"amd64"}}},{"Descriptor":{"platform":{"os":"linux","architecture":"amd64"}}}]'; do
  if jq -erf "$filter" <<< "$manifest" >/dev/null 2>&1; then
    echo "Expected invalid manifest to fail: $manifest" >&2
    exit 1
  fi
done

for config in "blobs/sha256/${digest#sha256:}" "${digest#sha256:}.json"; do
  actual="$(jq -erf scripts/image-archive-config-digest.jq <<< "[{\"Config\":\"$config\"}]")"
  [[ "$actual" == "$digest" ]]
done

for archive in '[]' '[{}]' '[{"Config":"invalid"}]' '[{"Config":"a"},{"Config":"b"}]'; do
  if jq -erf scripts/image-archive-config-digest.jq <<< "$archive" >/dev/null 2>&1; then
    echo "Expected invalid archive manifest to fail: $archive" >&2
    exit 1
  fi
done
