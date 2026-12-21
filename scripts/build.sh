#!/usr/bin/env bash
set -euo pipefail
# build.sh — fetch latest laravel/cli (auto-resolved), apply the Termux patch series,
# cross-compile for aarch64-linux-android (bionic) with the NDK clang as
# linker, and stage the binary at $ARTIFACT_DIR/laravel.
#
# Upstream is a single pure-Rust binary (libc only via the `libc` crate),
# so unlike omp-termux there is no JS runtime or native addon to port:
# the patches only remove glibc-binary download paths (self-update,
# rustup/Go auto-install) and point tool hints at Termux packages.
# Auto-detect latest upstream release unless explicitly pinned:
# LARAVEL_PINNED=1 or LARAVEL_VERSION in env keeps pins.sh fallback.
_explicit_version="${LARAVEL_VERSION:-}"
_explicit_artifact_dir="${ARTIFACT_DIR:-}"
source "$(dirname "$0")/lib/common.sh"
if [[ "${LARAVEL_PINNED:-0}" != "1" && -z "$_explicit_version" ]]; then
  eval "$("$ROOT_DIR/scripts/resolve-upstream.sh")"
  export LARAVEL_VERSION LARAVEL_COMMIT RUST_VERSION
  ARTIFACT_DIR="${_explicit_artifact_dir:-$BUILD_DIR/artifacts/$LARAVEL_VERSION}"
  log "auto-detected latest upstream: laravel/cli $LARAVEL_VERSION ($LARAVEL_COMMIT)"
fi

"$ROOT_DIR/scripts/fetch-upstream.sh"
"$ROOT_DIR/scripts/apply-patches.sh"

require_cmd cargo
NDK_HOME="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
[[ -n "$NDK_HOME" && -d "$NDK_HOME" ]] || die "set ANDROID_NDK_HOME to an Android NDK ($NDK_VERSION) install"
TOOLCHAIN="$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64"
[[ -d "$TOOLCHAIN" ]] || die "NDK linux-x86_64 toolchain not found under $NDK_HOME"
CLANG="$TOOLCHAIN/bin/aarch64-linux-android${ANDROID_API}-clang"
[[ -x "$CLANG" ]] || die "NDK clang not found: $CLANG"
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$CLANG"
export CC_aarch64_linux_android="$CLANG"
export AR_aarch64_linux_android="$TOOLCHAIN/bin/llvm-ar"

# Sanity: the fetched tree must declare the resolved version, otherwise the
# package version would lie about the binary inside.
declared="$(sed -n 's/^version = "\([^"]*\)"/\1/p' "$SRC_DIR/Cargo.toml" | head -1)"
[[ "$declared" == "$LARAVEL_VERSION" ]] \
  || die "Cargo.toml version $declared != resolved $LARAVEL_VERSION"

log "cargo build --release --target $RUST_TARGET (laravel/cli $LARAVEL_VERSION)"
(cd "$SRC_DIR" && cargo build --release --locked --target "$RUST_TARGET")

built="$SRC_DIR/target/$RUST_TARGET/release/laravel"
[[ -x "$built" ]] || die "built binary missing: $built"
mkdir -p "$ARTIFACT_DIR"
install -m755 "$built" "$ARTIFACT_DIR/laravel"
"$ROOT_DIR/scripts/verify-artifact.sh" "$ARTIFACT_DIR/laravel"
log "built: $ARTIFACT_DIR/laravel"
