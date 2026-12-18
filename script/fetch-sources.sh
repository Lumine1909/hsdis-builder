#!/usr/bin/env bash
set -euo pipefail

WORKDIR="${WORKDIR:-work}"
mkdir -p "$WORKDIR"

: "${JDK_REPO:?JDK_REPO is required}"
: "${JDK_REF:?JDK_REF is required}"
: "${TARGET_BACKEND:?TARGET_BACKEND is required}"

JDK_DIR="$WORKDIR/jdk-src"
if [[ ! -d "$JDK_DIR/.git" ]]; then
  echo "Cloning OpenJDK ($JDK_REF) from $JDK_REPO..."
  git clone -c advice.detachedHead=false --depth 1 --branch "$JDK_REF" "$JDK_REPO" "$JDK_DIR"
else
  echo "OpenJDK source already present at $JDK_DIR"
fi

if [[ "$TARGET_BACKEND" == "binutils" ]]; then
  : "${BACKEND_URL:?BACKEND_URL is required}"
  : "${BACKEND_SHA256:?BACKEND_SHA256 is required}"

  ARCHIVE="$WORKDIR/binutils.tar.xz"
  BINUTILS_DIR="$WORKDIR/binutils-src"

  if [[ ! -f "$ARCHIVE" ]]; then
    echo "Downloading binutils from $BACKEND_URL..."
    if ! curl -fsSL --retry 3 --retry-delay 5 -o "$ARCHIVE" "$BACKEND_URL"; then
      if [[ -n "${BACKEND_MIRROR_URL:-}" ]]; then
        echo "Primary URL failed, trying mirror $BACKEND_MIRROR_URL..."
        curl -fsSL --retry 3 --retry-delay 5 -o "$ARCHIVE" "$BACKEND_MIRROR_URL"
      else
        echo "Error: Failed to download binutils." >&2
        exit 1
      fi
    fi
  fi

  echo "Verifying binutils SHA256 checksum..."
  echo "$BACKEND_SHA256  $ARCHIVE" | sha256sum -c -

  if [[ ! -d "$BINUTILS_DIR" ]]; then
    mkdir -p "$BINUTILS_DIR"
    echo "Extracting binutils into $BINUTILS_DIR..."
    tar -xf "$ARCHIVE" -C "$BINUTILS_DIR" --strip-components=1
  fi
elif [[ "$TARGET_BACKEND" == "capstone" ]]; then
  : "${BACKEND_REPO:?BACKEND_REPO is required}"
  : "${BACKEND_REF:?BACKEND_REF is required}"

  CAPSTONE_DIR="$WORKDIR/capstone-src"
  if [[ ! -d "$CAPSTONE_DIR/.git" ]]; then
    echo "Cloning Capstone ($BACKEND_REF) from $BACKEND_REPO..."
    git clone -c advice.detachedHead=false --depth 1 --branch "$BACKEND_REF" "$BACKEND_REPO" "$CAPSTONE_DIR"
  else
    echo "Capstone source already present at $CAPSTONE_DIR"
  fi
else
  echo "Error: Unsupported backend '$TARGET_BACKEND'." >&2
  exit 1
fi
