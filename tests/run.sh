#!/usr/bin/env bash
set -uo pipefail
# tests/run.sh — shell unit tests. No upstream tree, no network.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
ok()   { printf 'ok   %s\n' "$1"; }
bad()  { printf 'FAIL %s\n' "$1"; fail=1; }
check() { # check <name> <cmd...>
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name"; fi
}

# Pins parse and carry the contract values.
check "pins.sh sources" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'"
check "pin: laravel version set" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ -n \$LARAVEL_VERSION && -n \$LARAVEL_COMMIT ]]"
check "pin: rust target is android arm64" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$RUST_TARGET == aarch64-linux-android ]]"
check "pin: android api >= 28" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$ANDROID_API -ge 28 ]]"

# Every script parses.
for s in "$ROOT_DIR"/scripts/*.sh "$ROOT_DIR"/scripts/lib/*.sh "$ROOT_DIR"/tools/*.sh "$ROOT_DIR"/install.sh; do
  check "bash -n $(basename "$s")" bash -n "$s"
done

# Patch series is non-empty and each patch has a README row.
shopt -s nullglob
patches=("$ROOT_DIR"/patches/*.patch)
[[ ${#patches[@]} -ge 1 ]] && ok "patch series non-empty" || bad "patch series non-empty"
for p in "${patches[@]}"; do
  check "patch documented: $(basename "$p")" grep -q "$(basename "$p")" "$ROOT_DIR/patches/README.md"
  check "patch has diff header: $(basename "$p")" grep -q '^diff --git' "$p"
done

# verify-artifact rejects a host (glibc / wrong-arch) binary and junk.
check "verify rejects /bin/true" bash -c "! '$ROOT_DIR/scripts/verify-artifact.sh' /bin/true"
tmp="$(mktemp)"; echo "not an elf" >"$tmp"
check "verify rejects non-ELF" bash -c "! '$ROOT_DIR/scripts/verify-artifact.sh' '$tmp'"
rm -f "$tmp"
check "verify rejects missing file" bash -c "! '$ROOT_DIR/scripts/verify-artifact.sh' /nonexistent/laravel"

# install.sh refuses non-Termux (this host has no Termux prefix).
check "install.sh refuses non-Termux host" bash -c \
  "! PREFIX=/nonexistent/termux/prefix sh '$ROOT_DIR/install.sh'"

# Patches must keep the glibc-download paths out.
check "patch 0001 kills self-update installer" grep -q 'never self-update' "$ROOT_DIR/patches/0001-no-self-update.patch"
check "patch 0002 kills toolchain auto-install" grep -q 'never auto-install' "$ROOT_DIR/patches/0002-no-toolchain-auto-install.patch"

# install.sh is POSIX sh; package-manager formats only (no tarball).
check "install.sh sh -n" sh -n "$ROOT_DIR/install.sh"
check "no tarball shipping" bash -c "! grep -rn 'tarball' '$ROOT_DIR/scripts' '$ROOT_DIR/install.sh' '$ROOT_DIR/.github/workflows' 2>/dev/null | grep -q ."
check "package.sh validates deb" grep -q 'dpkg-deb --contents' "$ROOT_DIR/scripts/package.sh"
check "package.sh builds pacman pkg" grep -q 'build-pacman-pkg' "$ROOT_DIR/scripts/package.sh"
check "installer apt flat source" grep -q 'releases/latest/download' "$ROOT_DIR/install.sh"
check "installer hosted on pages" grep -q 'jamesandrs.github.io/laravel-cli-termux/install.sh' "$ROOT_DIR/README.md"
check "installer uses apt not pkg" bash -c "! grep -qE '^\s*pkg ' '$ROOT_DIR/install.sh'"
check "pages workflow deploys installer only" grep -q 'upload-pages-artifact' "$ROOT_DIR/.github/workflows/pages.yml"
check "ndk pinned to r30 LTS" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$NDK_VERSION == r30 ]]"
pages_tmp="$(mktemp -d)"
check "make-pages-index.sh generates landing page" bash -c \
  "bash '$ROOT_DIR/scripts/make-pages-index.sh' '$pages_tmp' 0.0.0 1 >/dev/null && grep -q 'jamesandrs.github.io/laravel-cli-termux/install.sh' '$pages_tmp/index.html' && grep -q 'releases/latest/download' '$pages_tmp/index.html'"
rm -rf "$pages_tmp"

# check-upstream.sh with mocked API responses (no network).
mock="$(mktemp -d)"
echo '{"tag_name":"v0.0.1"}' >"$mock/old.json"
check "check-upstream: no downgrade" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/old.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/check-upstream.sh' | grep -q update_available=false"
echo '{"tag_name":"v99.0.0"}' >"$mock/new.json"
check "check-upstream: newer detected" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/new.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/check-upstream.sh' | grep -q update_available=true"
check "resolve-upstream: latest version+commit" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/new.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/resolve-upstream.sh' | grep -qx 'LARAVEL_VERSION=99.0.0'"
# Stale releases/latest (v0.2.7) must not hide newer tags (v0.5.5).
echo '{"tag_name":"v0.2.7"}' >"$mock/stale.json"
check "resolve-upstream: tag leg beats stale release" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/stale.json' UPSTREAM_TAGS='v0.2.7 v0.5.5 v0.5.4' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/resolve-upstream.sh' | grep -qx 'LARAVEL_VERSION=0.5.5'"
check "check-upstream: current is our release, not pin" bash -c \
  "CURRENT_VERSION=0.5.5 UPSTREAM_RELEASE_JSON='$mock/stale.json' UPSTREAM_TAGS='v0.5.5' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/check-upstream.sh' | grep -q update_available=false"
rm -rf "$mock"

# make-apt-repo.sh with a dummy .deb (skips gracefully without dpkg-deb).
if command -v dpkg-deb >/dev/null 2>&1; then
  apt_tmp="$(mktemp -d)"
  mkdir -p "$apt_tmp/root/DEBIAN" "$apt_tmp/root/data/data/com.termux/files/usr/bin" "$apt_tmp/dist"
  chmod 755 "$apt_tmp/root" "$apt_tmp/root/DEBIAN"
  printf '#!/bin/sh\necho laravel/test\n' >"$apt_tmp/root/data/data/com.termux/files/usr/bin/laravel"
  chmod +x "$apt_tmp/root/data/data/com.termux/files/usr/bin/laravel"
  cat >"$apt_tmp/root/DEBIAN/control" <<'EOF'
Package: laravel-cli
Version: 1.2.3
Architecture: aarch64
Maintainer: test
Description: dummy
EOF
  if dpkg-deb --build --root-owner-group "$apt_tmp/root" "$apt_tmp/dist/laravel-cli_1.2.3_aarch64.deb" >/dev/null 2>&1; then
    check "make-apt-repo builds flat indices" bash -c \
      "bash '$ROOT_DIR/scripts/make-apt-repo.sh' '$apt_tmp/dist' >/dev/null && grep -qx 'Filename: laravel-cli_1.2.3_aarch64.deb' '$apt_tmp/dist/Packages' && grep -q '^Architectures: aarch64' '$apt_tmp/dist/Release' && test -s '$apt_tmp/dist/Packages.gz'"
    check "make-apt-repo is idempotent" bash -c \
      "bash '$ROOT_DIR/scripts/make-apt-repo.sh' '$apt_tmp/dist' >/dev/null && grep -qc 'Package: laravel-cli' '$apt_tmp/dist/Packages'"
    # Pacman package from a dummy payload: exact size, valid xz archive.
    if command -v xz >/dev/null 2>&1; then
      printf 'dummy-laravel-payload-0123456789' >"$apt_tmp/laravel-bin"
      check "build-pacman-pkg valid archive + exact size" bash -c \
        "LARAVEL_VERSION=1.2.3 PKGREL=1 bash '$ROOT_DIR/scripts/build-pacman-pkg.sh' '$apt_tmp/laravel-bin' '$apt_tmp/dist/laravel-cli-1.2.3-1-aarch64.pkg.tar.xz' >/dev/null && xz -t '$apt_tmp/dist/laravel-cli-1.2.3-1-aarch64.pkg.tar.xz' && tar -tJf '$apt_tmp/dist/laravel-cli-1.2.3-1-aarch64.pkg.tar.xz' | grep -qx 'data/data/com.termux/files/usr/bin/laravel' && tar -xJOf '$apt_tmp/dist/laravel-cli-1.2.3-1-aarch64.pkg.tar.xz' .PKGINFO | grep -qx 'size = 32'"
      check "make-repos builds flat apt+pacman indices, hashes verify" bash -c \
        "bash '$ROOT_DIR/scripts/make-repos.sh' '$apt_tmp/dist' >/dev/null && python3 '$ROOT_DIR/tests/validate-repos.py' '$apt_tmp/dist'"
    else
      echo "skip pacman pkg (no xz)"
    fi
  else
    echo "skip make-apt-repo (dummy deb build failed)"
  fi
  rm -rf "$apt_tmp"
else
  echo "skip make-apt-repo (no dpkg-deb)"
fi

# release-notes.sh generates categorized notes (no network).
notes_tmp="$(mktemp -d)"
mkdir -p "$notes_tmp/dist"
echo dummy >"$notes_tmp/dist/SHA256SUMS"
check "release-notes.sh generates categorized notes" bash -c \
  "RELEASE_TAG=v0.0.0-termux.1 VERSION=0.0.0 PKGREL=1 PRODUCT=laravel-cli PKG_NAME=laravel-cli UPSTREAM_NAME=laravel/cli UPSTREAM_REPO=laravel/cli DIST_DIR='$notes_tmp/dist' OUTPUT='$notes_tmp/notes.md' bash '$ROOT_DIR/scripts/release-notes.sh' >/dev/null && grep -q \"What's changed\" '$notes_tmp/notes.md' && grep -q 'Upstream updated' '$notes_tmp/notes.md' && grep -q '## Install' '$notes_tmp/notes.md' && grep -q '## Assets' '$notes_tmp/notes.md'"
rm -rf "$notes_tmp"

[[ $fail -eq 0 ]] && echo "all tests passed" || echo "some tests FAILED"
exit $fail
