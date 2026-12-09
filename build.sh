#!/usr/bin/env bash
# Synchronize this driver into an OpenCorePkg checkout and optionally build it.
#
# Usage:
#   ./build.sh [/path/to/OpenCorePkg-master] [--build]
#
# Environment:
#   OPENCORE_DIR  - same as the first argument
#   BUILD=1       - same as --build
#   TOOLS_BIN     - where to put downloaded nasm/iasl/mtoc (default: <OpenCorePkg>/.audiodex-tools/bin)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OC_DIR="${1:-${OPENCORE_DIR:-$HOME/Downloads/OpenCorePkg-master}}"
DO_BUILD=0

if [[ "${2:-}" == "--build" || "${BUILD:-0}" == "1" ]]; then
  DO_BUILD=1
fi

if [[ ! -d "$OC_DIR" ]]; then
  echo "ERROR: OpenCorePkg directory not found: $OC_DIR" >&2
  exit 1
fi

TARGET="$OC_DIR/Staging/AudioDxe"
mkdir -p "$TARGET"
rsync -a --exclude '.DS_Store' --exclude '.git' --exclude 'Binaries' "$SCRIPT_DIR/" "$TARGET/"
rm -f "$TARGET/.DS_Store"
echo "Sources synchronized to $TARGET"

if [[ "$DO_BUILD" -ne 1 ]]; then
  echo "Use ./build.sh '$OC_DIR' --build to compile AudioDxe.efi"
  exit 0
fi

TOOLS_BIN="${TOOLS_BIN:-$OC_DIR/.audiodex-tools/bin}"
mkdir -p "$TOOLS_BIN"
export PATH="$TOOLS_BIN:$PATH"

fetch_if_missing() {
  local tool="$1"
  if command -v "$tool" >/dev/null 2>&1; then
    return 0
  fi

  local tmp
  tmp="$(mktemp -d)"
  echo "Downloading $tool into $TOOLS_BIN ..."
  case "$tool" in
    nasm)
      curl -fsSL "https://github.com/acidanthera/ocbuild/raw/master/external/nasm-mac64.zip" -o "$tmp/list.zip"
      local archive
      archive="$(cat "$tmp/list.zip")"
      curl -fsSL "https://github.com/acidanthera/ocbuild/raw/master/external/$archive" -o "$tmp/archive.zip"
      unzip -oq "$tmp/archive.zip" 'nasm*/nasm' -d "$tmp"
      find "$tmp" -type f -name nasm -exec cp {} "$TOOLS_BIN/nasm" \;
      ;;
    iasl)
      curl -fsSL "https://github.com/acidanthera/ocbuild/raw/master/external/iasl-macosx.zip" -o "$tmp/list.zip"
      local archive
      archive="$(cat "$tmp/list.zip")"
      curl -fsSL "https://github.com/acidanthera/ocbuild/raw/master/external/$archive" -o "$tmp/archive.zip"
      unzip -oq "$tmp/archive.zip" iasl -d "$tmp"
      find "$tmp" -type f -name iasl -exec cp {} "$TOOLS_BIN/iasl" \;
      ;;
    mtoc)
      curl -fsSL "https://github.com/acidanthera/ocmtoc/releases/download/1.0.3/ocmtoc-1.0.3-RELEASE.zip" -o "$tmp/archive.zip"
      unzip -oq "$tmp/archive.zip" mtoc -d "$tmp"
      find "$tmp" -type f -name mtoc -exec cp {} "$TOOLS_BIN/mtoc" \;
      ;;
  esac
  chmod +x "$TOOLS_BIN/$tool"
  rm -rf "$tmp"
}

fetch_if_missing nasm
fetch_if_missing iasl
fetch_if_missing mtoc

BUILD_TMP="$(mktemp -d)"
trap 'rm -rf "$BUILD_TMP"' EXIT
EFIBUILD="$BUILD_TMP/efibuild.sh"
curl -fsSL "https://raw.githubusercontent.com/acidanthera/ocbuild/master/efibuild.sh" -o "$EFIBUILD"

export SELFPKG=OpenCorePkg
export SELFPKG_DIR=OpenCorePkg
export NO_ARCHIVES=1
export DISCARD_SUBMODULES=OpenCorePkg
export ARCHS=X64
export TARGETS=RELEASE
export TOOLCHAINS=XCODE5
export SKIP_PACKAGE=1
export FORCE_INSTALL=1

# Limit parallel clang processes. On 16 GB machines a full parallel build can
# exhaust memory and clang dies with SIGABRT (Abort trap: 6).
JOBS="${JOBS:-2}"
export BUILD_ARGUMENTS="-n $JOBS -m OpenCorePkg/Staging/AudioDxe/AudioDxe.inf"

cd "$OC_DIR"
bash "$EFIBUILD"

EFI="$OC_DIR/UDK/Build/OpenCorePkg/RELEASE_XCODE5/X64/AudioDxe.efi"
if [[ ! -f "$EFI" ]]; then
  echo "ERROR: build finished but $EFI is missing" >&2
  exit 1
fi

mkdir -p "$SCRIPT_DIR/Binaries"
cp "$EFI" "$SCRIPT_DIR/Binaries/AudioDxe.efi"
echo "Built: $SCRIPT_DIR/Binaries/AudioDxe.efi"
