#!/usr/bin/env bash
# Runs a built image and checks it carries what the consumers' Playwright jobs
# need. Usage: test/smoke.sh <image> <playwright-version> <bun-version>
set -euo pipefail

image="${1:?usage: smoke.sh <image> <playwright-version> <bun-version>}"
playwright="${2:?}"
bun="${3:?}"

fail=0
check() {
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "ok   ${name}"
  else
    echo "FAIL ${name}"
    fail=1
  fi
}

# shellcheck disable=SC2317,SC2329 # called through check()
in_image() { docker run --rm "${image}" sh -c "$1"; }

check "bun is ${bun}" in_image "[ \"\$(bun --version)\" = '${bun}' ]"
check "bunx is ${bun}" in_image "[ \"\$(bunx --version)\" = '${bun}' ]"
check "playwright is ${playwright}" in_image "playwright --version | grep -qx 'Version ${playwright}'"
# gpg: codecov/codecov-action refuses to run without it (#46).
for tool in node npx git gh unzip convert sudo openssl curl lcov pipx zstd ssh gpg; do
  check "${tool} exists" in_image "command -v ${tool}"
done
# Specs that `docker exec` into the app container need the CLI (#67). Only the
# client: a daemon comes from a socket the job mounts, and the buildx and compose
# plugins are 100 MB nothing here runs.
check "docker is on PATH" in_image "command -v docker"
check "docker --version runs" in_image "docker --version"
check "no docker CLI plugins" in_image "! ls /usr/local/libexec/docker/cli-plugins /usr/libexec/docker/cli-plugins 2>/dev/null | grep -q ."
# What cgo needs: a C compiler and the libc headers (#26). Go itself is the
# consumer's; compiling a program that includes the two headers cgo failed on is
# the part the image owns.
check "libc headers exist" in_image "test -f /usr/include/pthread.h && test -f /usr/include/errno.h"
check "gcc builds a program using pthread.h and errno.h" in_image "printf '#include <pthread.h>\\n#include <errno.h>\\nint main(void){return errno;}\\n' > /tmp/t.c && gcc -pthread /tmp/t.c -o /tmp/t && /tmp/t"
check "runs as root" in_image "[ \"\$(id -u)\" = 0 ]"
check "git trusts any directory" in_image "git config --system --get-all safe.directory | grep -qx '\\*'"
check "browsers live in /ms-playwright" in_image "[ \"\$PLAYWRIGHT_BROWSERS_PATH\" = /ms-playwright ] && ls /ms-playwright | grep -q chromium"
check "headless chromium loads a data: URL" docker run --rm --ipc=host "${image}" node -e "
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  await p.goto('data:text/html,<title>ok</title>');
  if ((await p.title()) !== 'ok') process.exit(1);
  await b.close();
})().catch(() => process.exit(1));
"
# Chromium only (#36): Firefox and WebKit are about 600 MB of browsers, and the libraries they need, that nobody runs.
check "no firefox or webkit browsers in /ms-playwright" in_image "! ls /ms-playwright | grep -E '^(firefox|webkit)'"
check "chromium headless shell is in /ms-playwright" in_image "ls /ms-playwright | grep -q '^chromium_headless_shell-'"
check "ffmpeg is in /ms-playwright (video recording)" in_image "ls /ms-playwright | grep -q '^ffmpeg-'"
# Lighthouse runs the browser itself: CHROME_PATH from the playwright library.
# shellcheck disable=SC2016 # the script is for the container shell to expand
check "chromium.executablePath() dumps a page headless" docker run --rm --ipc=host "${image}" bash -c '
CHROME_PATH="$(node -p "require(\"playwright\").chromium.executablePath()")"
test -x "${CHROME_PATH}" &&
  "${CHROME_PATH}" --headless=new --no-sandbox --disable-gpu --dump-dom "data:text/html,<title>ok</title>" | grep -q "<title>ok</title>"
'
check "io.playwright.version label is ${playwright}" \
  bash -c "[ \"\$(docker inspect -f '{{ index .Config.Labels \"io.playwright.version\" }}' '${image}')\" = '${playwright}' ]"
check "org.opencontainers.image.version label is set" \
  bash -c "[ -n \"\$(docker inspect -f '{{ index .Config.Labels \"org.opencontainers.image.version\" }}' '${image}')\" ]"

exit "${fail}"
