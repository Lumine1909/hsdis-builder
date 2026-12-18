#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_FILE="${CONFIG_FILE:-$REPO_ROOT/config/versions.json}"

OS="${TARGET_OS:-}"
ARCH="${TARGET_ARCH:-}"
BACKEND="${TARGET_BACKEND:-}"
JDK="${TARGET_JDK:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --os)      OS="$2"; shift 2 ;;
    --arch)    ARCH="$2"; shift 2 ;;
    --backend) BACKEND="$2"; shift 2 ;;
    --jdk)     JDK="$2"; shift 2 ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

if [[ -z "$OS" || -z "$ARCH" || -z "$BACKEND" || -z "$JDK" ]]; then
  echo "Usage: $0 --os <os> --arch <arch> --backend <backend> --jdk <jdk>" >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "Error: jq is required to parse $CONFIG_FILE." >&2
  exit 1
fi

validate_entry() {
  local section="$1"
  local key="$2"
  local status
  status="$(jq -r --arg s "$section" --arg k "$key" '.[$s][$k].status // empty' "$CONFIG_FILE")"
  if [[ -z "$status" ]]; then
    echo "Error: Unknown $section '$key' in $CONFIG_FILE." >&2
    exit 1
  fi
  if [[ "$status" != "supported" ]]; then
    echo "Error: $section '$key' has status '$status' (not yet supported)." >&2
    exit 1
  fi
}

validate_entry "platforms" "$OS"
validate_entry "arches" "$ARCH"
validate_entry "backends" "$BACKEND"
validate_entry "jdk" "$JDK"

is_excluded="$(jq -r --arg os "$OS" --arg arch "$ARCH" --arg backend "$BACKEND" --arg jdk "$JDK" '
  [ (.exclude // [])[] |
    select(
      ((.os // $os) == $os) and
      ((.arch // $arch) == $arch) and
      ((.backend // $backend) == $backend) and
      ((.jdk // $jdk) == $jdk)
    )
  ] | length > 0
' "$CONFIG_FILE")"
if [[ "$is_excluded" == "true" ]]; then
  echo "Error: Combination (os=$OS, arch=$ARCH, backend=$BACKEND, jdk=$JDK) is currently excluded in $CONFIG_FILE." >&2
  exit 1
fi

runner="$(jq -r --arg k "$OS" '.platforms[$k].runner' "$CONFIG_FILE")"
hsdis_ext="$(jq -r --arg k "$OS" '.platforms[$k].ext' "$CONFIG_FILE")"
hsdis_arch="$(jq -r --arg k "$ARCH" '.arches[$k].hsdis_arch' "$CONFIG_FILE")"
jdk_repo="$(jq -r --arg k "$JDK" '.jdk[$k].repo' "$CONFIG_FILE")"
jdk_ref="$(jq -r --arg k "$JDK" '.jdk[$k].ref' "$CONFIG_FILE")"
boot_jdk="$(jq -r --arg k "$JDK" '.jdk[$k].boot_jdk' "$CONFIG_FILE")"
backend_version="$(jq -r --arg k "$BACKEND" '.backends[$k].version // empty' "$CONFIG_FILE")"
backend_repo="$(jq -r --arg k "$BACKEND" '.backends[$k].repo // empty' "$CONFIG_FILE")"
backend_ref="$(jq -r --arg k "$BACKEND" '.backends[$k].ref // empty' "$CONFIG_FILE")"
backend_url="$(jq -r --arg k "$BACKEND" '.backends[$k].url // empty' "$CONFIG_FILE")"
backend_mirror_url="$(jq -r --arg k "$BACKEND" '.backends[$k].mirror_url // empty' "$CONFIG_FILE")"
backend_sha256="$(jq -r --arg k "$BACKEND" '.backends[$k].sha256 // empty' "$CONFIG_FILE")"

hsdis_filename="hsdis-${hsdis_arch}${hsdis_ext}"
artifact_name="hsdis-${OS}-${ARCH}-${BACKEND}-jdk${JDK}"

cat <<EOF
TARGET_OS=$OS
TARGET_ARCH=$ARCH
TARGET_BACKEND=$BACKEND
TARGET_JDK=$JDK
RUNNER=$runner
HSDIS_EXT=$hsdis_ext
HSDIS_ARCH=$hsdis_arch
HSDIS_FILENAME=$hsdis_filename
ARTIFACT_NAME=$artifact_name
JDK_REPO=$jdk_repo
JDK_REF=$jdk_ref
BOOT_JDK=$boot_jdk
BACKEND_VERSION=$backend_version
BACKEND_REPO=$backend_repo
BACKEND_REF=$backend_ref
BACKEND_URL=$backend_url
BACKEND_MIRROR_URL=$backend_mirror_url
BACKEND_SHA256=$backend_sha256
EOF
