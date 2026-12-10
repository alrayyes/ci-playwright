## ADDED Requirements

### Requirement: Image carries the Docker CLI alone
The image SHALL contain the Docker CLI on `PATH`, and no daemon and no `buildx`
or `compose` plugin. Reaching a daemon needs a socket the job mounts.

#### Scenario: CLI runs
- **WHEN** the image runs `docker --version`
- **THEN** it prints a version and exits 0

#### Scenario: No plugins
- **WHEN** the image runs `docker compose version` or `docker buildx version`
- **THEN** both fail
