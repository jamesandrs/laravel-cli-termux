# pins.sh — GENERATED RECORD / offline fallback for laravel-cli-termux build inputs.
# Do NOT hand-bump the upstream version/commit: builds and the daily
# check resolve the latest upstream release purely at run time
# (scripts/resolve-upstream.sh); the workflow commits the resolved
# values back here as a record. patches/ are anchored to LARAVEL_COMMIT and
# scripts/apply-patches.sh hard-fails when an anchor drifts.

# laravel/cli upstream. The daily scheduled workflow bumps
# LARAVEL_VERSION/LARAVEL_COMMIT automatically when upstream publishes a
# release (tags v<x.y.z> on laravel/cli; binaries also land in
# laravel/cli-releases, but we build from source).
LARAVEL_VERSION="${LARAVEL_VERSION:-0.5.5}"
LARAVEL_REPO="${LARAVEL_REPO:-https://github.com/laravel/cli.git}"
LARAVEL_COMMIT="${LARAVEL_COMMIT:-5761dbd073f19e602e81d5aa9ee853309d0f86e6}"

# Rust toolchain: upstream rust-toolchain.toml pins this exact channel;
# keep in sync when bumping (CI installs it, rustup locally too).
RUST_VERSION="${RUST_VERSION:-1.100.0}"

# Android target: arm64 only, API 28+ (Android 9), matching omp-termux.
ANDROID_API="${ANDROID_API:-28}"
RUST_TARGET="aarch64-linux-android"
# NDK release used by CI (nttld/setup-ndk). Local builds use $ANDROID_NDK_HOME.
# r30 is the current NDK LTS (30.0.16248370); r31 is still beta.
NDK_VERSION="${NDK_VERSION:-r30}"

# Release/package identity. Package is laravel-cli, binary is laravel.
PKG_NAME="laravel-cli"
BIN_NAME="laravel"
PKGREL="${PKGREL:-1}"
MAINTAINER="${MAINTAINER:-jamesandrs}"
TERMUX_PREFIX="/data/data/com.termux/files/usr"
