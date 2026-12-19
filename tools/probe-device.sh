#!/data/data/com.termux/files/usr/bin/sh
# probe-device.sh — collect a Termux device report for laravel-cli-termux issues.
# Run on the phone:  sh probe-device.sh 2>&1 | tee probe.txt
set -u

echo "== uname =="
uname -a
echo "== android =="
getprop ro.build.version.release 2>/dev/null | sed 's/^/release: /'
getprop ro.build.version.sdk 2>/dev/null | sed 's/^/sdk: /'
getprop ro.product.model 2>/dev/null | sed 's/^/model: /'
echo "== termux =="
echo "TERMUX_VERSION=${TERMUX_VERSION:-unset}"
echo "PREFIX=${PREFIX:-unset}"
echo "HOME=$HOME"
echo "SHELL=${SHELL:-unset}"
echo "TMPDIR=${TMPDIR:-unset}"
command -v pkg >/dev/null 2>&1 && pkg list-installed 2>/dev/null | grep -E '^(laravel-cli|php|composer|nodejs|git|curl|tar|rust|golang|clang)/' || true
echo "== laravel =="
if command -v laravel >/dev/null 2>&1; then
  command -v laravel
  laravel --version 2>&1 || echo "laravel --version FAILED ($?)"
  laravel --help >/dev/null 2>&1 && echo "laravel --help OK" || echo "laravel --help FAILED ($?)"
else
  echo "laravel not on PATH"
fi
echo "== tools =="
for t in php composer node npm cargo go curl tar git; do
  if command -v "$t" >/dev/null 2>&1; then
    echo "$t: $(command -v "$t")"
  else
    echo "$t: missing"
  fi
done
php -m 2>/dev/null | tr '\n' ' ' | sed 's/^/php modules: /' || true
echo
