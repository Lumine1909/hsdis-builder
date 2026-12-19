#!/usr/bin/env bash
set -euo pipefail

WORKDIR="${WORKDIR:-work}"
: "${TARGET_BACKEND:?TARGET_BACKEND is required}"
: "${HSDIS_FILENAME:?HSDIS_FILENAME is required}"

to_unix_path() {
  local p="$1"
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -u "$p"
  else
    echo "$p"
  fi
}

ABS_WORKDIR="$(cd "$WORKDIR" && pwd)"
ABS_WORKDIR="$(to_unix_path "$ABS_WORKDIR")"
JDK_DIR="$ABS_WORKDIR/jdk-src"
BINUTILS_DIR="$ABS_WORKDIR/binutils-src"
OUT_DIR="$ABS_WORKDIR/out"
mkdir -p "$OUT_DIR"

CONFIGURE_ARGS=(
  "--with-hsdis=$TARGET_BACKEND"
  "--with-native-debug-symbols=none"
  "--disable-warnings-as-errors"
)

if [[ "$TARGET_BACKEND" == "binutils" ]]; then
  CONFIGURE_ARGS+=("--with-binutils-src=$BINUTILS_DIR")
elif [[ "$TARGET_BACKEND" == "capstone" ]]; then
  CAPSTONE_SRC="$ABS_WORKDIR/capstone-src"
  CAPSTONE_BUILD="$ABS_WORKDIR/capstone-build"
  CAPSTONE_INSTALL="$ABS_WORKDIR/capstone-install"

  if [[ ! -d "$CAPSTONE_INSTALL/include/capstone" ]]; then
    echo "Building Capstone static library..."
    CAPSTONE_ARCH_FLAGS=("-DCAPSTONE_ARCHITECTURE_DEFAULT=OFF")
    case "${HSDIS_ARCH:-amd64}" in
      amd64|i386)
        CAPSTONE_ARCH_FLAGS+=("-DCAPSTONE_X86_SUPPORT=ON")
        ;;
      aarch64)
        CAPSTONE_ARCH_FLAGS+=("-DCAPSTONE_AARCH64_SUPPORT=ON")
        ;;
      *)
        CAPSTONE_ARCH_FLAGS=("-DCAPSTONE_ARCHITECTURE_DEFAULT=ON")
        ;;
    esac

    if command -v cygpath >/dev/null 2>&1; then
      CS_SRC_WIN="$(cygpath -m "$CAPSTONE_SRC")"
      CS_BLD_WIN="$(cygpath -m "$CAPSTONE_BUILD")"
      CS_INS_WIN="$(cygpath -m "$CAPSTONE_INSTALL")"
      cmake -S "$CS_SRC_WIN" -B "$CS_BLD_WIN" \
        -G "NMake Makefiles" \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=OFF \
        -DCAPSTONE_BUILD_TESTS=OFF \
        -DCAPSTONE_BUILD_CSTOOL=OFF \
        "${CAPSTONE_ARCH_FLAGS[@]}"
      cmake --build "$CS_BLD_WIN"
      cmake --install "$CS_BLD_WIN" --prefix "$CS_INS_WIN"
      if [[ -f "$CAPSTONE_INSTALL/lib/capstone.lib" && ! -f "$CAPSTONE_INSTALL/capstone.lib" ]]; then
        cp "$CAPSTONE_INSTALL/lib/capstone.lib" "$CAPSTONE_INSTALL/capstone.lib"
      fi
    else
      cmake -S "$CAPSTONE_SRC" -B "$CAPSTONE_BUILD" \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=OFF \
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
        -DCAPSTONE_BUILD_TESTS=OFF \
        -DCAPSTONE_BUILD_CSTOOL=OFF \
        "${CAPSTONE_ARCH_FLAGS[@]}"
      cmake --build "$CAPSTONE_BUILD" --parallel "$(nproc)"
      cmake --install "$CAPSTONE_BUILD" --prefix "$CAPSTONE_INSTALL"
    fi
  fi
  CONFIGURE_ARGS+=("--with-capstone=$CAPSTONE_INSTALL")
fi

if [[ -n "${JAVA_HOME:-}" ]]; then
  BOOT_JDK_PATH="$(to_unix_path "$JAVA_HOME")"
  CONFIGURE_ARGS+=("--with-boot-jdk=$BOOT_JDK_PATH")
fi

if command -v nproc >/dev/null 2>&1; then
  CONFIGURE_ARGS+=("--with-num-cores=$(nproc)")
fi

if command -v cygpath >/dev/null 2>&1; then
  if [[ -n "${VSINSTALLDIR:-}" ]]; then
    VS_AUX_DIR="$(to_unix_path "${VSINSTALLDIR%/\\}")/VC/Auxiliary/Build"
    if [[ -d "$VS_AUX_DIR" ]]; then
      CONFIGURE_ARGS+=("--with-toolchain-version=2022" "--with-tools-dir=$VS_AUX_DIR")
    fi
  elif [[ -n "${VCToolsInstallDir:-}" ]]; then
    TOOLS_DIR="$(to_unix_path "${VCToolsInstallDir%/\\}")/bin/Hostx64/x64"
    if [[ -d "$TOOLS_DIR" ]]; then
      CONFIGURE_ARGS+=("--with-toolchain-version=2022" "--with-tools-dir=$TOOLS_DIR")
    fi
  fi
fi

run_clean_env() {
  local clean_env=(
    "PATH=$PATH"
    "HOME=${HOME:-/tmp}"
    "USER=${USER:-runner}"
    "TERM=${TERM:-xterm}"
    "LC_ALL=C"
    "LANG=C"
  )
  if command -v cygpath >/dev/null 2>&1; then
    clean_env+=(
      "SYSTEMROOT=${SYSTEMROOT:-C:\\Windows}"
      "WINDIR=${WINDIR:-C:\\Windows}"
      "COMSPEC=${COMSPEC:-C:\\Windows\\System32\\cmd.exe}"
      "TEMP=${TEMP:-/tmp}"
      "TMP=${TMP:-/tmp}"
    )
  else
    clean_env+=("TMPDIR=${TMPDIR:-/tmp}")
  fi
  env -i "${clean_env[@]}" "$@"
}

if [[ "$TARGET_BACKEND" == "binutils" ]] && command -v cygpath >/dev/null 2>&1; then
  echo "Building binutils and hsdis directly with MinGW-w64 for Windows..."
  BINUTILS_BUILD="$ABS_WORKDIR/binutils-build"
  BINUTILS_INSTALL="$ABS_WORKDIR/binutils-install"
  mkdir -p "$BINUTILS_BUILD" "$BINUTILS_INSTALL"

  pushd "$BINUTILS_BUILD" >/dev/null
  run_clean_env "$BINUTILS_DIR/configure" \
    --prefix="$BINUTILS_INSTALL" \
    --host=x86_64-w64-mingw32 \
    --target=x86_64-w64-mingw32 \
    --disable-nls \
    --disable-werror \
    --enable-install-libiberty \
    --with-system-zlib \
    CFLAGS="-Duint=unsigned -O2"
  run_clean_env make -j"$(nproc)" all-bfd all-opcodes all-libiberty all-libsframe
  run_clean_env make install-bfd install-opcodes install-libiberty install-libsframe
  popd >/dev/null

  HSDIS_CC="x86_64-w64-mingw32-g++"
  HSDIS_SRC="$JDK_DIR/src/utils/hsdis/binutils/hsdis-binutils.cpp"
  if [[ ! -f "$HSDIS_SRC" ]]; then
    HSDIS_SRC="$JDK_DIR/src/utils/hsdis/binutils/hsdis-binutils.c"
    HSDIS_CC="x86_64-w64-mingw32-gcc"
  fi

  LIBIBERTY_A="$BINUTILS_INSTALL/lib/libiberty.a"
  if [[ ! -f "$LIBIBERTY_A" ]]; then
    LIBIBERTY_A="$BINUTILS_BUILD/libiberty/libiberty.a"
  fi

  LINK_LIBS=(
    "$BINUTILS_INSTALL/lib/libopcodes.a"
    "$BINUTILS_INSTALL/lib/libbfd.a"
    "$LIBIBERTY_A"
  )
  if [[ -f "$BINUTILS_INSTALL/lib/libsframe.a" ]]; then
    LINK_LIBS+=("$BINUTILS_INSTALL/lib/libsframe.a")
  elif [[ -f "$BINUTILS_BUILD/libsframe/.libs/libsframe.a" ]]; then
    LINK_LIBS+=("$BINUTILS_BUILD/libsframe/.libs/libsframe.a")
  fi

  EXTRA_CFLAGS=()
  if [[ -f "$JDK_DIR/make/autoconf/lib-hsdis.m4" ]]; then
    while IFS= read -r def_flag; do
      [[ -n "$def_flag" ]] && EXTRA_CFLAGS+=("$def_flag")
    done < <(grep -oE -- '-D[A-Za-z_][A-Za-z0-9_]*' "$JDK_DIR/make/autoconf/lib-hsdis.m4" | sort -u || true)
  fi

  run_clean_env "$HSDIS_CC" \
    -O2 -s -shared \
    -static -static-libgcc \
    -D_WIN32 -DWIN32 -DNDEBUG -D_WINDOWS \
    -D"LIBARCH_${HSDIS_ARCH:-amd64}" \
    -DPACKAGE='"hsdis"' -DPACKAGE_VERSION='"1.0"' \
    "${EXTRA_CFLAGS[@]}" \
    -I"$JDK_DIR/src/utils/hsdis" \
    -I"$JDK_DIR/src/utils/hsdis/binutils" \
    -I"$JDK_DIR/src/java.base/share/native/include" \
    -I"$JDK_DIR/src/java.base/windows/native/include" \
    -I"$BINUTILS_INSTALL/include" \
    "$HSDIS_SRC" \
    "${LINK_LIBS[@]}" \
    -lz \
    -o "$OUT_DIR/$HSDIS_FILENAME"

  echo "Successfully built: $OUT_DIR/$HSDIS_FILENAME"
  exit 0
fi

pushd "$JDK_DIR" >/dev/null

echo "Configuring OpenJDK for hsdis ($TARGET_BACKEND)..."
run_clean_env bash configure "${CONFIGURE_ARGS[@]}"

echo "Building hsdis..."
run_clean_env make build-hsdis

BUILT_LIB="$(find build -type f -name "$HSDIS_FILENAME" | head -n 1 || true)"
if [[ -z "$BUILT_LIB" || ! -f "$BUILT_LIB" ]]; then
  echo "Error: Could not find built $HSDIS_FILENAME under $JDK_DIR/build" >&2
  find build -maxdepth 4 >&2 || true
  exit 1
fi

cp "$BUILT_LIB" "$OUT_DIR/$HSDIS_FILENAME"
echo "Successfully built: $OUT_DIR/$HSDIS_FILENAME"

popd >/dev/null
