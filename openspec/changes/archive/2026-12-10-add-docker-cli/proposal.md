## Why

Specs that `docker exec` into the app container can't run in this image, so
their repo installs Playwright and a browser on every run
([#67](https://github.com/alrayyes/ci-playwright/issues/67)).

## What Changes

- Copy the Docker CLI binary from a pinned
  [`docker:cli`](https://hub.docker.com/_/docker) stage, without the `buildx`
  and `compose` plugins, and check it in the smoke test.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `image/contents`: the image gains the Docker CLI.

## Impact

`Dockerfile`, `test/smoke.sh`, `README.md`. About 35 MB on the image, and a new
digest, which consumers pin. A job still has to mount a Docker socket.
