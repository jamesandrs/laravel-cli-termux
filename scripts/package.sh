#!/usr/bin/env bash
set -euo pipefail
# package.sh — package $ARTIFACT_DIR/laravel as the two Termux package
# formats under $DIST_DIR, with SHA256SUMS:
#
#   laravel-cli_<ver>_aarch64.deb                  (apt/pkg)
#   laravel-cli-<ver>-<pkgrel>-aarch64.pkg.tar.xz  (termux-pacman)
#
# Package-manager formats only. Both install $PREFIX/bin/laravel; the binary itself has zero glibc
# dependencies (curl/tar are runtime deps: the CLI shells out to them), Android API >= 28. Both archives are validated before
# shipping (dpkg-deb --info/--contents; xz -t + .PKGINFO size gate).
source "$(dirname "$0")/lib/common.sh"

bin="$ARTIFACT_DIR/laravel"
[[ -x "$bin" ]] || die "built binary missing: $bin (run scripts/build.sh)"
"$ROOT_DIR/scripts/verify-artifact.sh" "$bin"
require_cmd dpkg-deb

mkdir -p "$DIST_DIR"
version_suffix="$LARAVEL_VERSION"
[[ "$PKGREL" != "1" ]] && version_suffix="$LARAVEL_VERSION-$PKGREL"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT

# --- Termux .deb (apt/pkg) ---
deb_root="$stage/deb"
mkdir -p "$deb_root/DEBIAN" "$deb_root$TERMUX_PREFIX/bin"
# mktemp -d is 0700; dpkg-deb requires the control dir to be >=0755.
find "$deb_root" -type d -exec chmod 755 {} +
install -m755 "$bin" "$deb_root$TERMUX_PREFIX/bin/laravel"
installed_kb=$(( ($(stat -c%s "$bin" 2>/dev/null || stat -f%z "$bin") + 1023) / 1024 ))
cat >"$deb_root/DEBIAN/control" <<EOF
Package: $PKG_NAME
Version: $version_suffix
Architecture: aarch64
Maintainer: $MAINTAINER
Section: utils
Priority: optional
Installed-Size: $installed_kb
Depends: curl, tar
Recommends: php, composer, nodejs, git
Description: Laravel CLI, native bionic build for Termux.
 Create Laravel applications (PHP, Rust, Go) and run their console
 commands. Zero glibc dependencies; requires Android API >= $ANDROID_API
 (Android 9+). Built from laravel/cli $LARAVEL_VERSION by laravel-cli-termux.
EOF
deb="$DIST_DIR/${PKG_NAME}_${version_suffix}_aarch64.deb"
dpkg-deb --build --root-owner-group "$deb_root" "$deb" >/dev/null
# Validation gate: a broken archive must never ship.
dpkg-deb --info "$deb" >/dev/null || die "built .deb failed dpkg-deb --info: $deb"
dpkg-deb --contents "$deb" >/dev/null || die "built .deb failed dpkg-deb --contents: $deb"
log "deb: $deb"

# --- termux-pacman package ---
pacman_pkg="$DIST_DIR/${PKG_NAME}-$LARAVEL_VERSION-$PKGREL-aarch64.pkg.tar.xz"
"$ROOT_DIR/scripts/build-pacman-pkg.sh" "$bin" "$pacman_pkg"

(cd "$DIST_DIR" && sha256sum "$(basename "$deb")" "$(basename "$pacman_pkg")" > SHA256SUMS)
log "checksums: $DIST_DIR/SHA256SUMS"
cat "$DIST_DIR/SHA256SUMS"
