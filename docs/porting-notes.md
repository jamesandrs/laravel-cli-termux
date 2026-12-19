# Porting notes

Subsystem status for the [Laravel CLI](https://github.com/laravel/cli) (`laravel/cli`) on Termux.

Honest status per subsystem. "Pipeline-ready" means built and
verified locally (cross-compile + ELF gates + packaging tests);
"device-verified" means observed running on a real Termux install.
Nothing here is device-verified yet — that happens with the first
release on the maintainer's phone.

## Blocker matrix

| Area | Status | Notes |
|---|---|---|
| Cross-compile `aarch64-linux-android` | pipeline-ready | Unpatched upstream already compiles; patched tree verified locally with Rust 1.100.0 (upstream's pinned channel) + NDK r27c, API 28. |
| Binary startup (`laravel --version`, `--help`) | pipeline-ready | Bionic PIE, `DT_NEEDED` = libdl/libm/libc only. Not yet run on device. |
| `laravel new --php` | untested on device | Needs `php`, `composer`, `nodejs` Termux packages; upstream checks PHP extensions (ctype, filter, hash, mbstring, openssl, session, tokenizer). Whether Termux's php ships all of them, and whether `composer create-project` completes on-device, is unverified. |
| `laravel new --rust` / `--go` | untested on device | Needs `rust`+`clang` / `golang` + `nodejs`. Starter download uses `curl` + `tar` (hard deps). Building a Rust/Go Laravel app on-device is unverified (linker, memory, time). |
| App commands (`laravel route:list`, `laravel dev`) | untested on device | Proxies to `php artisan` / builds the app binary and execs it. Exec of a freshly built binary from `$HOME` should work in Termux; unverified. |
| Self-update | patched out | Notice only; `apt upgrade laravel-cli`. See patch 0001. |
| Toolchain auto-install | patched out | `apt install` hints instead of rustup/go.dev downloads. See patch 0002. |
| Update check | kept | Daily-cached `curl` to laravel/cli-releases; harmless offline (failures ignored). |
| Star prompt (`gh`) | unchanged | Optional; silently skipped without `gh`. |
| Agent mode log | unchanged | Writes under `TMPDIR` (`$PREFIX/tmp` in Termux). |
| Telemetry ping (`laravel.com/new-install`) | unchanged | Upstream behavior, errors ignored. |

## Known divergences from upstream

- No self-update and no toolchain auto-install (glibc downloads).
- Missing-tool messages name Termux packages.
- Upstream's test suite is not run in CI (the Android binary cannot
  execute on the x86_64 runner, and several upstream tests assume
  php/go on the host). Local verification is the cross-build, ELF
  gates, packaging tests (`tests/run.sh`), and — once released —
  device checks.

## Device validation checklist (first release)

```bash
curl -fsSL https://jamesandrs.github.io/laravel-cli-termux/install.sh | sh
laravel --version            # expect: Laravel CLI 0.5.5
laravel --help
apt install php composer nodejs git
laravel new example-app --php   # full scaffold on-device
cd example-app && laravel route:list
```

Record results here with device/Android/Termux versions, and flip
the README status only for what was actually observed.
