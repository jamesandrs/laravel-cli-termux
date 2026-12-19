# AGENTS.md

Termux-only overlay for [laravel/cli](https://github.com/laravel/cli), modeled on [omp-termux](https://github.com/jamesandrs/omp-termux). Read
`docs/architecture.md` and `docs/porting-notes.md` before changing
the build.

## Rules

- **One target**: Android arm64 (bionic, API >= 28). No glibc/musl/proot
  variants, no x86_64 Termux builds.
- **Fail loud, never silent-skip**: a patch that does not apply or a
  glibc DT_NEEDED aborts the build. Shipping a binary that cannot
  start on Termux is the failure mode this repo exists to prevent.
- **Pins are deliberate**: `scripts/lib/pins.sh` (laravel/cli commit,
  Rust version, NDK, API level). Bumping laravel/cli means rebasing
  `patches/` and re-running device gates.
- **Patches stay minimal and anchored**: remove glibc-download paths
  (self-update, rustup/Go auto-install); do not add features. Document
  every patch in `patches/README.md`.
- **Generated output is not source**: `build/`, `dist/`, artifacts and
  packages are disposable; never commit them.
- **Test locally before pushing**: GitHub Actions minutes are the
  maintainer's budget. Verify on the local cross toolchain
  (`cargo check --target aarch64-linux-android` with NDK, patch series
  applied) before committing/pushing; CI confirms, it does not debug.
  Triggers are manual dispatch, release tags, and a daily upstream
  check — commits never build.
- **Honest status**: `docs/porting-notes.md` distinguishes
  pipeline-ready from device-verified. Do not claim a subsystem works
  on Termux until it has been observed on a device.
- **Package-manager formats only**: `.deb` (apt) + `.pkg.tar.xz`
  (termux-pacman), flat repos served as GitHub Release assets via
  `releases/latest/download` (GitHub Pages hosts only the installer
  landing page + install.sh, deployed by pages.yml;
  `scripts/make-repos.sh` generates index
  files only into dist/; unsigned: `trusted=yes` /
  `SigLevel = Optional TrustAll`). No plain archive duplicating the
  packages. `.deb` must pass `dpkg-deb --info`/`--contents`; pacman
  pkg must pass `xz -t` with `.PKGINFO` size = exact payload bytes,
  payload at `data/data/com.termux/files/usr/bin/laravel`.
- **Auto-release**: daily schedule (00:00 UTC) checks [`laravel/cli`](https://github.com/laravel/cli)
  (`scripts/check-upstream.sh`); newer upstream bumps pins, builds,
  releases, updates both repos, commits the bump. Patch drift fails the
  run and publishes nothing (no issue opened) — never force a release past a
  failed patch.

## Commands

```bash
make build     # fetch + patch + cross-compile + verify (needs NDK)
make package   # .deb + pacman pkg + SHA256SUMS
make test      # shell unit tests
```
