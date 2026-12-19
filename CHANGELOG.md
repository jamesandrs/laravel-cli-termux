# Changelog

All notable laravel-cli-termux releases. Versions track upstream
[laravel/cli](https://github.com/laravel/cli); `-termux.<n>` is the packaging revision.

## Unreleased

- CI/release workflow overhaul: plan → build → publish jobs (only the
  publish job holds a write token; the build job that runs upstream
  code is read-only), actions pinned to commit SHAs with Dependabot
  updates, categorized release notes (Added/Fixed/Changed/… from
  commit subjects, upstream update, install commands, asset table),
  tag↔pins consistency check, and idempotent release publishing.
  A failed build no longer opens an issue — the log tail lands in the
  run summary and `build.log` is uploaded as an artifact.
- Installer hosted on GitHub Pages
  (https://jamesandrs.github.io/laravel-cli-termux/install.sh,
  landing page + install.sh only, deployed by pages.yml). The
  package repository stays on GitHub Releases
  (`releases/latest/download`). Installer uses `apt`, not `pkg`.
  NDK r27c → r30 (current LTS), Node pinned to the LTS line (`lts/*`)
  in CI, daily upstream check at 00:00 UTC.

## 0.5.5-termux.1 — unreleased

Initial release preparation.

- Native bionic build of laravel/cli 0.5.5: cross-compiled for
  `aarch64-linux-android` (NDK, API 28+), zero glibc dependencies
  (`DT_NEEDED` = libdl/libm/libc).
- 3-patch Termux series: self-update becomes notice-only, Rust/Go
  toolchain auto-install replaced with `pkg install` hints, missing
  php/composer/npm hints point at Termux packages.
- Packaging: Termux `.deb` (`laravel-cli`, aarch64, apt/pkg) +
  `laravel-cli-<ver>-1-aarch64.pkg.tar.xz` (termux-pacman) +
  `SHA256SUMS`; package-manager formats only. Both archives validated
  before shipping (`dpkg-deb --info/--contents`; pacman `xz -t` +
  exact `.PKGINFO` size). Runtime deps: `curl`, `tar`.
- One-command installer auto-detecting apt/pkg vs termux-pacman,
  registering the matching flat repo served as GitHub Release assets
  via `releases/latest/download`, direct-download fallback mode.
- Daily scheduled workflow: auto-release when upstream laravel/cli
  publishes a newer version; apt+pacman repo indices ship as release
  assets.
