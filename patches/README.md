# Patch series

Applied in filename order to the pinned [laravel/cli](https://github.com/laravel/cli) tree
(`scripts/lib/pins.sh`) by `scripts/apply-patches.sh`, which fails loud
on anchor drift. Upstream compiles for `aarch64-linux-android`
unpatched — every patch here removes a path that would download a
glibc binary onto a bionic system, or fixes the advice given when a
tool is missing.

| Patch | What | Why |
|---|---|---|
| `0001-no-self-update.patch` | `update::check` becomes notice-only; the installer-download + rerun code is deleted | Upstream self-update runs `curl https://laravel.com/install.sh \| sh`, which installs a glibc `linux-arm64` binary into `~/.laravel/bin` — it cannot start on Termux and would shadow the packaged binary. Updates ship as Termux packages (`pkg upgrade laravel-cli`). |
| `0002-no-toolchain-auto-install.patch` | `toolchain::ensure` bails with a `pkg install` hint instead of offering to install Rust/Go; linker hint becomes `pkg install clang` | rustup and the official Go tarball are glibc builds and cannot run under bionic. Termux packages (`rust`, `golang`, `clang`) are the supported route. Installer helpers remain as dead code to keep the patch small. |
| `0003-termux-tool-hints.patch` | Missing php/composer/npm messages point at `pkg install php` / `composer` / `nodejs` | php.new, getcomposer.org and nodejs.org installers do not produce Termux-runnable tools. |
