#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_FILE="${CONFIG_FILE:-$REPO_ROOT/config/versions.json}"

if ! command -v jq >/dev/null 2>&1; then
  echo "Error: jq is required to generate the build matrix." >&2
  exit 1
fi

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Error: Config file not found: $CONFIG_FILE" >&2
  exit 1
fi

matrix_json="$(jq -c '
  . as $root |
  {
    include: [
      ($root.platforms | to_entries[] | select(.value.status == "supported")) as $p |
      ($root.arches    | to_entries[] | select(.value.status == "supported")) as $a |
      ($root.backends  | to_entries[] | select(.value.status == "supported")) as $b |
      ($root.jdk       | to_entries[] | select(.value.status == "supported")) as $j |
      {
        os: $p.key,
        runner: $p.value.runner,
        arch: $a.key,
        backend: $b.key,
        jdk: $j.key,
        boot_jdk: $j.value.boot_jdk
      } as $entry |
      select(
        [ ($root.exclude // [])[] |
          select(
            ((.os // $entry.os) == $entry.os) and
            ((.arch // $entry.arch) == $entry.arch) and
            ((.backend // $entry.backend) == $entry.backend) and
            ((.jdk // $entry.jdk) == $entry.jdk)
          )
        ] | length == 0
      ) |
      $entry
    ]
  }
' "$CONFIG_FILE")"

echo "matrix=$matrix_json"
