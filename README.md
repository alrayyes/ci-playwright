# ci-playwright

[![CI](https://github.com/alrayyes/ci-playwright/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/alrayyes/ci-playwright/actions/workflows/ci.yml)
[![licence](https://img.shields.io/badge/licence-GPL--3.0--or--later-blue)](LICENSE)

A prebuilt CI image with Playwright's Chromium, Bun, Node, git, gh and the
Docker CLI, so a job stops running
`bunx playwright install --with-deps chromium` on every run. That
step costs minutes each time and sometimes hangs for ten.

```text
ghcr.io/alrayyes/ci-playwright:<version>
```

`<version>` is the Playwright version, such as the one in the Dockerfile's
Playwright `FROM` line. [The package page](https://github.com/alrayyes/ci-playwright/pkgs/container/ci-playwright)
lists the tags that exist.

## What's in it

| Tool                             | Why                                                                    |
| -------------------------------- | ---------------------------------------------------------------------- |
| Chromium in `/ms-playwright`     | the point of the image                                                 |
| `playwright` command and library | at the version the browsers were built for                             |
| Bun                              | the version in the tag, from the Dockerfile                            |
| node, npx                        | `actions/checkout` is a node program                                   |
| git, gh                          | git trusts any directory, because the checkout belongs to another user |
| `docker` (the CLI only)          | specs that `docker exec` into the app container                        |
| unzip, imagemagick (`convert`)   | what the Playwright jobs already needed                                |
| lcov, pipx                       | coverage reports without a network install in the job                  |
| gcc, libc6-dev                   | cgo builds (`go build` with `CGO_ENABLED=1`) in the job                |
| sudo, openssl, curl              | the rest of what a job otherwise installs                              |
| `zstd`, `openssh-client`         | `actions/cache`, and git over ssh                                      |

The Docker CLI only works where the job mounts a Docker socket. The image has
no daemon, and no `buildx` or `compose` plugin. GitHub Actions
[mounts the socket into every job container](https://github.com/actions/runner/blob/main/src/Runner.Worker/Container/ContainerInfo.cs)
by itself. Another runner may need configuring to do it. Whoever can reach that
socket controls the host's Docker, so only run code you trust where it's mounted.

There is no Go. Keep `actions/setup-go` where a job needs it. The image runs as
root, because `actions/checkout` breaks under a non-root user, and it is
`linux/amd64` only.

## What differs from the Playwright image

Chromium only: no Firefox and no WebKit. The image carries Chromium with its
headless shell and `ffmpeg`, which is what every consumer runs and what
Lighthouse launches through `chromium.executablePath()`. A job that needs
another browser runs `bunx playwright install --with-deps firefox` itself.

It builds on plain Ubuntu rather than the Playwright image, and it needs
`BuildKit`. Some things the Playwright image had are gone, because nothing here
uses them: `yarn` and `wget`, the Node headers for native module builds,
the `pwuser` account, and the `nodesource` apt source with `/usr/bin/nodejs`.
`zstd` (for `actions/cache`), `openssh-client` and `gnupg` (which
`codecov/codecov-action` needs to validate an upload) are installed.

## Tags

| Tag                  | Meaning                                                 |
| -------------------- | ------------------------------------------------------- |
| `<version>`          | Playwright `<version>`, whatever Bun version is current |
| `<version>-bun<bun>` | the same image, with the Bun version spelled out        |

Both resolve to one digest. **Pin the digest as well as the tag**: the tag moves
when the image is rebuilt for a patched base or a newer `gh`.

## The version-matching rule

The tag must equal the repo's `@playwright/test` version exactly. Playwright
looks for the browser builds that match its own version, and a mismatch fails
with a missing executable. When you bump `@playwright/test`, bump the tag in the
same pull request, and add a check that fails CI when they drift.

## Using it

```yaml
jobs:
  e2e:
    runs-on: ubuntu-24.04
    container:
      image: ghcr.io/alrayyes/ci-playwright:<version>@sha256:<digest>
      options: --ipc=host
    steps:
      - uses: actions/checkout@v7
      - run: bun install --frozen-lockfile
      - run: bunx playwright test
```

`--ipc=host` stops Chromium running out of shared memory. Find the digest with
`docker buildx imagetools inspect ghcr.io/alrayyes/ci-playwright:<version>`.

The Forgejo runners at git.higherlearning.eu pull from ghcr.io as well, so the
package has to be public. The image needs no registry credentials.

Verify where an image came from:

```sh
gh attestation verify oci://ghcr.io/alrayyes/ci-playwright:<version> --repo alrayyes/ci-playwright
```

## Cutting a version

Merge to `main`. The publish workflow builds the image, runs
[`test/smoke.sh`](test/smoke.sh) against it and only then pushes both tags. The
Playwright and Bun versions come from their `FROM` lines in the Dockerfile, and
Dependabot raises the pull request that moves them. After it merges, bump
`@playwright/test` in each consumer to the same version.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Security reports go through
[SECURITY.md](SECURITY.md), not the issue tracker.

## Licence

GPL-3.0-or-later. See [LICENSE](LICENSE).
