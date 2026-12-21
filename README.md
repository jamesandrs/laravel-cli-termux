# laravel-cli-termux

[![Build](https://github.com/jamesandrs/laravel-cli-termux/actions/workflows/build.yml/badge.svg)](https://github.com/jamesandrs/laravel-cli-termux/actions/workflows/build.yml)
[![Latest release](https://img.shields.io/github/v/release/jamesandrs/laravel-cli-termux)](https://github.com/jamesandrs/laravel-cli-termux/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

The [Laravel CLI](https://github.com/laravel/cli) (`laravel`) for
**Termux on Android arm64** — a native bionic build with zero glibc
dependencies, modeled on
[omp-termux](https://github.com/jamesandrs/omp-termux).

Upstream ships `linux-arm64` binaries linked against glibc. Termux runs
on Android's bionic libc, has no `/bin`, `/usr`, or glibc loader, so the
official binary cannot start there. This repo is a patch + build
overlay: it fetches a pinned [laravel/cli](https://github.com/laravel/cli) tree from upstream, applies a
small Termux patch series, and cross-compiles the Rust binary for
`aarch64-linux-android` with the Android NDK.

## Status

**Pipeline-ready, not yet device-validated.** The cross-build is
verified locally (bionic PIE, `DT_NEEDED` = `libdl`/`libm`/`libc`
only); on-device validation on Termux is pending the first release.
See `docs/porting-notes.md` for the honest list.

Requirements:

- Android arm64 (aarch64), Android API >= 28 (Android 9+)
- Termux (F-Droid / GitHub builds), `$PREFIX=/data/data/com.termux/files/usr`

The CLI itself needs only `curl` and `tar` at runtime (package
dependencies). Creating/running applications needs the stack's tools,
all available as Termux packages — install the stack you use:

PHP applications:

```bash
apt install php composer nodejs git
```

Rust applications:

```bash
apt install rust clang nodejs
```

Go applications:

```bash
apt install golang nodejs
```

Known limitations (see `docs/porting-notes.md`):

- Self-update is intentionally unsupported — the upstream installer
  downloads a glibc binary that cannot run on Termux. Update via
  apt/pacman (below). `laravel new` still shows an update *notice*.
- The CLI never auto-installs Rust/Go toolchains (rustup and the
  official Go tarball are glibc builds); it tells you the `apt install`
  command instead.
- If you previously used the Composer-installed Laravel installer,
  both provide a `laravel` command — check `which -a laravel`.

## Install

### Installation script (recommended)

One command — auto-detects apt vs termux-pacman, registers the
laravel-cli-termux repository (flat repos served as GitHub Release
assets via `releases/latest/download`, both formats; installer
hosted on [GitHub Pages](https://jamesandrs.github.io/laravel-cli-termux))
and installs `laravel-cli` (binary: `laravel`):

```bash
curl -fsSL https://jamesandrs.github.io/laravel-cli-termux/install.sh | sh
laravel --version
```

### Manual install — apt (.deb)

Download `laravel-cli_<version>_aarch64.deb` from the
[latest release](https://github.com/jamesandrs/laravel-cli-termux/releases/latest),
then:

```bash
apt install ./laravel-cli_<version>_aarch64.deb
```

### Manual install — termux-pacman

Download `laravel-cli-<version>-1-aarch64.pkg.tar.xz` from the
[latest release](https://github.com/jamesandrs/laravel-cli-termux/releases/latest),
then:

```bash
pacman -U ./laravel-cli-<version>-1-aarch64.pkg.tar.xz
```

Verify manual downloads against the release `SHA256SUMS`.

### Direct download (no repository registered)

The installer downloads the package file from the release, verifies
its SHA-256, and installs it directly — no apt/pacman repository is
registered, so upgrades are manual:

```bash
curl -fsSL https://jamesandrs.github.io/laravel-cli-termux/install.sh | sh -s -- --direct
```

### Upgrade — apt

```bash
apt upgrade laravel-cli
```

### Upgrade — termux-pacman

```bash
pacman -Syu laravel-cli
```

### What the installer registers

The installer refuses to run outside Termux/aarch64. For apt it
writes exactly one source file,
`$PREFIX/etc/apt/sources.list.d/laravel-cli-termux.list`:

```text
deb [trusted=yes arch=aarch64] https://github.com/jamesandrs/laravel-cli-termux/releases/latest/download/ ./
```

For termux-pacman it appends one repo section to
`$PREFIX/etc/pacman.conf`:

```ini
[laravel-cli-termux]
SigLevel = Optional TrustAll
Server = https://github.com/jamesandrs/laravel-cli-termux/releases/latest/download
```

(Both repos are unsigned — `trusted=yes` / `TrustAll`; integrity comes
from HTTPS plus the per-package hashes in the repo indices, which the
package manager verifies. Force a mode with `--apt` / `--pacman`.)

## How it works

| Piece | Upstream | laravel-cli-termux |
|---|---|---|
| Binary | glibc `linux-arm64` (cargo-dist) | `aarch64-linux-android` bionic PIE, NDK clang linker, API 28+ |
| Self-update | downloads glibc binary to `~/.laravel/bin` | notice only; update via `apt upgrade laravel-cli` |
| Rust/Go toolchain install | rustup / go.dev tarball (glibc) | never auto-installs; hints `apt install rust clang` / `apt install golang` |
| Missing php/composer/npm hints | php.new / getcomposer.org / nodejs.org | `apt install php` / `composer` / `nodejs` |
| Tool lookup | `PATH` (+ `~/.cargo/bin`, `~/.laravel/go/bin`) | unchanged — Termux `PATH` finds `$PREFIX/bin` tools |

Build focus is Termux only: one target (`android-arm64`), one package
name (`laravel-cli`), no glibc/musl/proot variants. Package-manager
formats only (`.deb` + `.pkg.tar.xz`) — no plain archive duplicating
them.

## Releases & updates

- A **daily scheduled workflow** checks [`laravel/cli`](https://github.com/laravel/cli) for a newer
  release. If one exists, it resolves the latest upstream version (no manual pin), builds, publishes a
  GitHub release (`v<version>-termux.1`, with `.deb`, `.pkg.tar.xz`,
  `SHA256SUMS`, plus the apt/pacman repo indices as release assets),
  and commits the resolved version record to `scripts/lib/pins.sh`. If upstream is unchanged, it exits
  without building. If the patch series no longer applies, the run fails
  and publishes nothing (log tail in the run summary, full `build.log`
  as an artifact; no issue is opened).
- Manual builds: Actions → **Build laravel-cli-termux** → Run workflow
  (artifact only). Commits never trigger builds.
- Release tags `v<version>-termux.<n>` build + publish (indices
  included as release assets; `releases/latest/download` always serves
  the newest release's indices and packages together, so upgrades
  just work).

## Build from source

CI (`.github/workflows/build.yml`) is the reference builder. Locally
(Linux x86_64 host): Rust via rustup at the `RUST_VERSION` pin in
`scripts/lib/pins.sh` with the `aarch64-linux-android` target,
Android NDK at the `NDK_VERSION` pin (r30 LTS), plus `dpkg-deb`/`xz`
for packaging. No Bun/Node needed. Full guide: `CONTRIBUTING.md`.

```bash
make test         # shell unit tests (no upstream tree needed)
export ANDROID_NDK_HOME=/path/to/android-ndk-r30
make build        # fetch + patch + cross-compile + verify
make package      # .deb + pacman pkg + SHA256SUMS under dist/
```

`scripts/lib/pins.sh` is the generated record / offline fallback (never hand-bump the upstream version — builds resolve latest at run time via `scripts/resolve-upstream.sh`) (laravel/cli commit/version, Rust
version, Android API level). The patch series is anchored to the
resolved upstream tree and `scripts/apply-patches.sh` fails loud when an anchor
drifts — never silent-skip a patch and ship a broken binary. See
`CONTRIBUTING.md`.

## Layout

```text
patches/     Termux patch series applied to the pinned laravel/cli tree
scripts/     fetch, patch, build, verify, package, apt+pacman repo
             generation, upstream release check
tools/       device probe for bug reports
docs/        architecture + porting notes (blocker matrix)
tests/       shell unit tests
.github/     CI build / auto-release + issue & PR templates
install.sh   one-command installer (auto-detects apt/pacman, direct fallback)
```

## Credits / license

The [Laravel CLI](https://github.com/laravel/cli) is MIT-licensed by Laravel Holdings Inc.; this overlay
is MIT too (see `LICENSE`). Packaging approach follows [omp-termux](https://github.com/jamesandrs/omp-termux).
Not affiliated with the Laravel or Termux projects.
