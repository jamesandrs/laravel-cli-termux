# Architecture

laravel-cli-termux is a patch + build overlay on [laravel/cli](https://github.com/laravel/cli), not a fork: no upstream
source is vendored. The build fetches the pinned [`laravel/cli`](https://github.com/laravel/cli) commit
(`scripts/lib/pins.sh`), applies `patches/*.patch`, cross-compiles,
verifies, and packages.

## Why this is simpler than [omp-termux](https://github.com/jamesandrs/omp-termux)

The [Laravel CLI](https://github.com/laravel/cli) is a single Rust binary with pure-Rust dependencies
(clap, cliclack, serde, …) plus the `libc` crate. There is no JS
runtime to embed and no native addon to port, so the whole port is:

1. **Cross-compile** for `aarch64-linux-android` (API 28+) with the
   NDK clang as linker (`scripts/build.sh`). Result: a bionic PIE
   (~2.2 MB) whose only `DT_NEEDED` entries are `libdl.so`, `libm.so`,
   `libc.so` — all provided by Android itself.
2. **Patch out glibc download paths** (`patches/`): self-update,
   rustup/Go auto-install, and desktop install hints. Everything else
   upstream already does the Termux-compatible thing: tools are found
   via `PATH` (`php`, `composer`, `npm`, `cargo`, `go`, `curl`,
   `tar`, `gh`), state lives under `$HOME/.laravel`, temp files use
   `TMPDIR` (Termux sets it to `$PREFIX/tmp`).
3. **Verify** (`scripts/verify-artifact.sh`): aarch64 ELF, bionic
   interpreter `/system/bin/linker64`, zero glibc `DT_NEEDED`. A
   glibc-linked artifact can never reach packaging.
4. **Package** (`scripts/package.sh`): `.deb` (apt) +
   `.pkg.tar.xz` (termux-pacman, official layout with
   `.BUILDINFO`/`.MTREE`, exact payload size in `.PKGINFO`), both
   validated before shipping, plus `SHA256SUMS`. Runtime deps:
   `curl`, `tar` (the CLI shells out to both). Stack tools are
   recommends/optdepends, not hard deps — `laravel --version` and
   PHP-only users should not pull Rust/Go.
5. **Distribute** like [omp-termux](https://github.com/jamesandrs/omp-termux): flat apt + pacman repo indices
   (`scripts/make-repos.sh`) ship as GitHub Release assets next to the
   packages; clients point at `releases/latest/download`, so the
   newest release's indices and packages are always served together.
   Unsigned repos (`trusted=yes` / `SigLevel = Optional TrustAll`);
   integrity from HTTPS + index hashes. No gh-pages branch.

## Release automation

`.github/workflows/build.yml`:

- `workflow_dispatch` — manual build, artifact only.
- Tag `v<version>-termux.<n>` — build + publish release.
- Daily schedule — `scripts/check-upstream.sh` compares the pin
  against the latest [`laravel/cli`](https://github.com/laravel/cli) release; newer upstream bumps
  pins, builds, releases `v<version>-termux.1`, and commits the bump.
  Unchanged upstream exits before building. Patch drift fails the
  run and publishes nothing (no issue opened; log in the run
  summary/artifact).

Commits never trigger builds (Actions budget). The cargo registry +
`build/cli/target` are cached with a restore/save split (save always)
so failed builds do not throw the cache away; the cloned upstream
tree itself is never cached as source — `fetch-upstream.sh` parks a
restored `target/` aside, clones fresh at the pinned commit, and
restores it.

## Versioning

Package version = upstream version (`0.5.5`), packaging revision =
`PKGREL` (`-termux.1` in the release tag, `-1` in the pacman pkgver).
A packaging-only fix bumps `PKGREL`; an upstream bump resets it to 1.
