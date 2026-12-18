#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

WORKDIR="${WORKDIR:-work}"
DIST_DIR="${DIST_DIR:-dist}"
: "${ARTIFACT_NAME:?ARTIFACT_NAME is required}"
: "${HSDIS_FILENAME:?HSDIS_FILENAME is required}"

PKG_DIR="$DIST_DIR/$ARTIFACT_NAME"
rm -rf "$PKG_DIR"
mkdir -p "$PKG_DIR/licenses"

cp "$WORKDIR/out/$HSDIS_FILENAME" "$PKG_DIR/$HSDIS_FILENAME"
cp "$REPO_ROOT/LICENSE" "$PKG_DIR/LICENSE"
cp "$REPO_ROOT/THIRD_PARTY_LICENSES.md" "$PKG_DIR/THIRD_PARTY_LICENSES.md"

if [[ -f "$WORKDIR/jdk-src/LICENSE" ]]; then
  cp "$WORKDIR/jdk-src/LICENSE" "$PKG_DIR/licenses/OPENJDK-LICENSE"
fi

if [[ -d "$WORKDIR/binutils-src" ]]; then
  for f in COPYING COPYING3 COPYING.LIB COPYING3.LIB; do
    if [[ -f "$WORKDIR/binutils-src/$f" ]]; then
      cp "$WORKDIR/binutils-src/$f" "$PKG_DIR/licenses/BINUTILS-$f"
    fi
  done
fi

if [[ -d "$WORKDIR/capstone-src" ]]; then
  for f in LICENSE.TXT LICENSE_LLVM.TXT; do
    if [[ -f "$WORKDIR/capstone-src/$f" ]]; then
      cp "$WORKDIR/capstone-src/$f" "$PKG_DIR/licenses/CAPSTONE-$f"
    fi
  done
fi

pushd "$PKG_DIR" >/dev/null
sha256sum "$HSDIS_FILENAME" > SHA256SUMS.txt
ls -lh "$HSDIS_FILENAME"
cat SHA256SUMS.txt
popd >/dev/null

echo "Packaged artifact at: $PKG_DIR"
