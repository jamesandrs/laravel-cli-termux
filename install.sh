#!/data/data/com.termux/files/usr/bin/sh
# install.sh — install laravel-cli-termux into Termux.
#
#   curl -fsSL https://jamesandrs.github.io/laravel-cli-termux/install.sh | sh
#
# Auto-detects the package manager: termux-pacman if pacman is set up,
# otherwise apt. Either way exactly one repository is registered:
# flat repos served as GitHub Release assets via releases/latest/download
# (same layout as omp-termux; GitHub Pages hosts only this installer),
# so upgrades are just
# `apt upgrade laravel-cli` or `pacman -Syu laravel-cli`.
#
#   --apt      force apt mode
#   --pacman   force termux-pacman mode
#   --direct   fallback: download the .deb / .pkg.tar.xz from the GitHub
#              release, verify SHA-256, install the file directly
#
# Env: LARAVEL_CLI_TERMUX_VERSION=<x.y.z>      pin a version
#      LARAVEL_CLI_TERMUX_REPO=<url>           override the repo base URL
#      LARAVEL_CLI_TERMUX_INSTALL_MODE=auto|apt|pacman|direct
set -eu

REPO="jamesandrs/laravel-cli-termux"
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
SITE="${LARAVEL_CLI_TERMUX_REPO:-https://github.com/jamesandrs/laravel-cli-termux/releases/latest/download}"
MODE="${LARAVEL_CLI_TERMUX_INSTALL_MODE:-auto}"
case "${1:-}" in
  --apt) MODE="apt" ;;
  --pacman) MODE="pacman" ;;
  --direct) MODE="direct" ;;
  "") ;;
  *) printf 'Error: unknown argument: %s (want --apt, --pacman or --direct)\n' "$1" >&2; exit 1 ;;
esac

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

# Termux-only: refuse anywhere else instead of dropping a bionic binary
# onto a glibc system (or vice versa).
case "$(uname -s)" in
  Linux) ;;
  *) die "laravel-cli-termux only supports Termux on Android (uname -s: $(uname -s))" ;;
esac
case "$(uname -m)" in
  aarch64|arm64) ;;
  *) die "laravel-cli-termux is arm64-only (uname -m: $(uname -m))" ;;
esac
[ -d "$PREFIX/bin" ] || die "Termux prefix not found: $PREFIX (is this Termux?)"

# termux-pacman is set up when pacman exists and its config is present.
have_pacman() {
  command -v pacman >/dev/null 2>&1 && [ -f "$PREFIX/etc/pacman.conf" ]
}
if [ "$MODE" = "auto" ]; then
  if have_pacman; then MODE="pacman"; else MODE="apt"; fi
fi

install_apt() {
  command -v apt >/dev/null 2>&1 || die "apt not found — is this Termux?"
  sources_dir="$PREFIX/etc/apt/sources.list.d"
  mkdir -p "$sources_dir"
  # trusted=yes: the repo is unsigned (no GPG key to manage on-device).
  # Integrity still comes from HTTPS transport plus the per-package
  # MD5/SHA256 hashes in the Packages index, which apt verifies.
  printf 'deb [trusted=yes arch=aarch64] %s/ ./\n' "$SITE" \
    > "$sources_dir/laravel-cli-termux.list"
  printf '==> apt source: %s\n' "$sources_dir/laravel-cli-termux.list"
  apt update
  if [ -n "${LARAVEL_CLI_TERMUX_VERSION:-}" ]; then
    apt install -y "laravel-cli=$LARAVEL_CLI_TERMUX_VERSION"
  else
    apt install -y laravel-cli
  fi
  printf 'Upgrade later with: apt upgrade laravel-cli\n'
}

install_pacman() {
  have_pacman || die "termux-pacman not set up (no pacman / $PREFIX/etc/pacman.conf)"
  conf="$PREFIX/etc/pacman.conf"
  if grep -q '^\[laravel-cli-termux\]' "$conf"; then
    printf '==> pacman repo already registered in %s\n' "$conf"
  else
    # SigLevel TrustAll: unsigned repo (see apt trusted=yes rationale);
    # integrity from HTTPS + SHA256 in the sync db desc entries.
    {
      printf '\n[laravel-cli-termux]\n'
      printf 'SigLevel = Optional TrustAll\n'
      printf 'Server = %s\n' "$SITE"
    } >> "$conf"
    printf '==> pacman repo registered in %s\n' "$conf"
  fi
  if [ -n "${LARAVEL_CLI_TERMUX_VERSION:-}" ]; then
    pacman -Sy --noconfirm "laravel-cli=$LARAVEL_CLI_TERMUX_VERSION-1"
  else
    pacman -Sy --noconfirm laravel-cli
  fi
  printf 'Upgrade later with: pacman -Syu laravel-cli\n'
}

install_direct() {
  command -v curl >/dev/null 2>&1 || die "curl is required: apt install curl"
  version="${LARAVEL_CLI_TERMUX_VERSION:-}"
  if [ -z "$version" ]; then
    latest_url="$(curl -fsSLI -o /dev/null -w '%{url_effective}' \
      "https://github.com/$REPO/releases/latest")" \
      || die "could not resolve latest $REPO release (none published yet?)"
    tag="${latest_url##*/}"
    version="${tag#v}"
    version="${version%-termux.*}"
    [ -n "$version" ] && [ "$version" != "$tag" ] || die "unexpected release tag: $tag"
  fi
  if have_pacman; then
    asset="laravel-cli-${version}-1-aarch64.pkg.tar.xz"
  else
    asset="laravel-cli_${version}_aarch64.deb"
  fi
  base="https://github.com/$REPO/releases/download/v${version}-termux.1"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  printf '==> downloading %s %s\n' "$REPO" "$version"
  curl -fsSL "$base/$asset" -o "$tmp/$asset" \
    || die "download failed: $base/$asset"
  curl -fsSL "$base/SHA256SUMS" -o "$tmp/SHA256SUMS" \
    || die "download failed: $base/SHA256SUMS"
  expected="$(grep " $asset\$" "$tmp/SHA256SUMS" | cut -d' ' -f1 || true)"
  [ -n "$expected" ] || die "$asset not listed in SHA256SUMS"
  actual="$(sha256sum "$tmp/$asset" | cut -d' ' -f1)"
  [ "$actual" = "$expected" ] || die "SHA-256 mismatch for $asset (want $expected, got $actual)"
  if have_pacman; then
    pacman -U --noconfirm "$tmp/$asset"
  else
    apt install -y "$tmp/$asset"
  fi
  printf '==> installed from %s\n' "$asset"
}

case "$MODE" in
  apt) install_apt ;;
  pacman) install_pacman ;;
  direct) install_direct ;;
  *) die "unknown install mode: $MODE (want auto, apt, pacman or direct)" ;;
esac

"$PREFIX/bin/laravel" --version \
  || die "installed laravel failed to run — please report with tools/probe-device.sh output"
printf 'For PHP apps: apt install php composer nodejs git\n'
printf 'For Rust apps: apt install rust clang nodejs\n'
printf 'For Go apps: apt install golang nodejs\n'
