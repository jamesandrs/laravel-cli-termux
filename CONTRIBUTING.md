# Contributing / development guide

This repo is a Termux-only overlay for the
[Laravel CLI](https://github.com/laravel/cli): it fetches the pinned
upstream tree, applies `patches/` (which only remove glibc-binary
download paths and point tool hints at Termux packages), cross-compiles
the single Rust binary for bionic, and packages it as Termux `.deb` +
`.pkg.tar.xz` (package `laravel-cli`, binary `laravel`). There is no
Laravel CLI source in this repo — upstream code lives in `build/cli/`
after `make fetch` and is never committed. The Vite+ binding a
generated project needs is a separate repo,
[vite-plus-termux](https://github.com/jamesandrs/vite-plus-termux).

Read `docs/architecture.md` and `docs/porting-notes.md` before changing
the build.

## Prerequisites (Linux x86_64 host)

- **Rust via rustup**, the exact channel in `scripts/lib/pins.sh`
  (`RUST_VERSION`, matching upstream's `rust-toolchain.toml`), with the
  `aarch64-linux-android` target installed:
  `rustup toolchain install <RUST_VERSION> --target aarch64-linux-android`
- **Android NDK** at the `NDK_VERSION` in `scripts/lib/pins.sh`
  (r30 LTS), with `ANDROID_NDK_HOME` pointing at it.
- `git`, `make`, `dpkg-deb`, `xz` (packaging validation gates).

No Bun/Node is needed to build this repo.

## Development loop

```bash
make test      # shell unit tests; no upstream tree, no network — run first
export ANDROID_NDK_HOME=/path/to/android-ndk-r30
make fetch     # clone pinned laravel/cli into build/cli
make patch     # apply patches/ (fail loud on anchor drift)
make build     # fetch + patch + cross-compile + verify ELF
make package   # .deb + .pkg.tar.xz + SHA256SUMS under dist/
make clean     # remove build/ and dist/
```

Outputs: binary at `build/artifacts/<LARAVEL_VERSION>/laravel`,
packages in `dist/`. `build/` and `dist/` are generated; never commit
them.

For a Rust-only change, the fast gate is a cross-check inside the
fetched tree (there is no `Cargo.toml` at this repo's root, so running
cargo here does nothing):

```bash
make patch
cd build/cli
cargo check --target aarch64-linux-android
```

That needs the NDK linker environment `scripts/build.sh` sets up; if
linking errors appear, `make build` is the authoritative gate.

## Ground rules

- **One target**: Android arm64 (bionic, API >= 28). No glibc/musl/proot
  variants, no x86_64 Termux builds. Distribution is package-manager
  formats only: `.deb` (apt) + `.pkg.tar.xz` (termux-pacman), flat repos
  served as GitHub Release assets via `releases/latest/download`
  (no gh-pages branch for packages; GitHub Pages hosts only the
  installer landing page + `install.sh`, deployed by `pages.yml`).
  Installer, docs, and the CLI's own tool hints use `apt`, not `pkg`.
- **Fail loud, never silent-skip**: a patch that does not apply, an
  invalid `.deb`, or a glibc DT_NEEDED aborts the build. Shipping a
  binary that cannot start on Termux is the failure mode this repo
  exists to prevent.
- **Test locally before pushing**: Actions minutes are the maintainer's
  budget. Reproduce and verify fixes locally first; CI confirms, it
  does not debug. Build triggers are manual dispatch, release tags
  (`v*-termux.*`), and the daily 00:00 UTC upstream check — commits
  never build. No `actions/cache` storage; CI failures never open
  issues (log tail in the run summary + `build.log` artifact).
- **Honest status**: do not claim a subsystem works on Termux until it
  has been observed on a device. Update `docs/porting-notes.md`.
- **Purely latest upstream, no manual pins**: builds and the daily
  check resolve the latest upstream release at run time
  (`scripts/resolve-upstream.sh`: max of releases/latest and the
  highest semver tag). `scripts/lib/pins.sh` (laravel/cli version/commit, Rust version, NDK, API level) is only the
  generated record / offline fallback the workflow commits back —
  never hand-bump it. A new upstream version still means rebasing
  `patches/` if anchors drift (build fails loud, publishes nothing)
  and re-running device gates.

## Patches

- Patches are minimal and anchored to the resolved upstream tree.
  Prefer removing a glibc-download path (self-update, rustup/Go
  auto-install) over adding Termux-specific features.
- Number new patches sequentially (`patches/NNNN-*.patch`) and
  document every one in `patches/README.md` (what + why) —
  `tests/run.sh` fails on an undocumented patch.
- Verify the full series applies cleanly to a pristine pinned tree
  (`make clean && make patch`) and `make test` passes before opening
  a PR.

## Releases

Tag `v<LARAVEL_VERSION>-termux.<PKGREL>` (or let the daily upstream
check do it). The workflow builds, packages, generates the apt/pacman
repo indices, and publishes everything as release assets together, so
`releases/latest/download` always serves matching indices + packages.
Manual dispatch builds an artifact only, unless `publish_release` is
checked.

## Bug reports

Use the bug report template and attach `tools/probe-device.sh` output.
Device model, Android version, and Termux version matter — bionic
behavior varies by Android release.
