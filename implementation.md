# Implementation notes

## Network isolation

**Goal:** restrict outbound network access from the copilot container without changing host firewall rules, running privileged
scripts, or requiring anything beyond Docker on the host.

**Solution:** Docker internal networks + tinyproxy sidecar.

- `docker-compose.restricted.yml` defines a network with `internal: true`. Docker's internal network flag removes the default
  route from containers on that network, so they have no direct internet access.
- A `proxy` service (tinyproxy) is attached to both the internal network and the default bridge. It acts as the only internet
  gateway for the copilot container.
- `HTTP_PROXY` / `HTTPS_PROXY` environment variables are injected into the copilot container, so standard tools (curl, apt,
  pip, npm, gh) route their traffic through the proxy automatically.
- `tinyproxy.filter` is the allowlist. `FilterDefaultDeny Yes` blocks everything not explicitly listed. The filter uses POSIX
  extended regular expressions matched against the hostname.

This approach requires no `iptables` changes on the host. All isolation is handled by Docker's networking subsystem.

## Network mode state

The current mode is stored in `devops/.network_mode` (a plain text file containing `on` or `off`). `restrict.sh` writes this
file. `copilot.sh` reads it at startup and configures the containers accordingly.

`copilot.sh` enforces the declared mode: if mode is `on`, it starts the proxy, waits until the proxy port is reachable, and
only then starts the copilot container. If the proxy fails to start, the copilot does not launch. This prevents a situation
where the state file says `on` but the container actually has unrestricted access.

When mode is `off`, `restrict.sh off` also stops the proxy container if it is currently running.

Default mode when the state file does not exist: `on` (restricted).

## User identity

`build.sh` reads `id -u` and `id -g` of the user running the script and passes them as build arguments `COPILOT_UID` and
`COPILOT_GID`. The Dockerfile creates the `copilot` user with those IDs. This ensures that files written by the container are
owned by the same UID on the host.

If either ID is already taken by a system account in the base image, that account is renamed (prefixed with `renamed-`) so the
IDs can be reused without removing the account from the system.

UMASK can be set via the `UMASK` variable in `devops/.env`. The container entrypoint (`entrypoint.sh`) applies it before
exec-ing the main process.

## Container lifecycle

The copilot container is started by `copilot.sh` using `docker compose run --rm` and is removed on exit. The proxy container
is started with `docker compose up -d` and stopped during cleanup. No containers persist after
the user exits the shell.

## Copilot CLI startup command

The copilot CLI binary is `copilot`, installed to `/usr/local/bin` during `docker build` via the official install script
(`https://gh.io/copilot-install`). `copilot.sh` starts it with `copilot --allow-all` in restricted network mode to skip
per-action approval prompts. In unrestricted mode, the `--allow-all` flag is intentionally omitted — the warning shown at
startup serves as a reminder to review each action.

## Base image

Both containers use `debian:bookworm-slim`. It is widely supported, has a predictable package set, and is common.

The proxy could use a smaller image (for example, Alpine: ~5 MB base versus ~75 MB), but there is no practical benefit here: Docker stores
layers by content hash, so the `debian:bookworm-slim` base layers are downloaded and stored only once regardless of how many
images share them. The proxy image therefore costs only the delta for the `tinyproxy` package on top of the already-present base.

## Directory layout

Each container has its own subdirectory under `devops/`:

- `devops/copilot/` — Dockerfile and entrypoint for the copilot container.
- `devops/proxy/` — Dockerfile and `tinyproxy.conf` for the proxy container. `tinyproxy.conf` is baked into the proxy image
  (`COPY` in the Dockerfile), so changes to it require a rebuild (`devops/build.sh`).

`tinyproxy.filter` lives at the project root next to the user-facing scripts. It is bind-mounted into the proxy container at
runtime, so edits take effect after restarting the proxy (exit and relaunch `copilot.sh`).

## Compose file split

The base `docker-compose.yml` defines only the copilot service (no network overrides). `docker-compose.restricted.yml` adds
the proxy service, the internal network, and the proxy environment variables for the copilot service. This separation means
the copilot service definition does not change between modes; only the overlay file is added or omitted.

## copilot-instructions.md

`project/copilot-instructions.md` is mounted read-only into the container at `/home/copilot/.copilot/copilot-instructions.md`
— one of the paths that the copilot CLI reads for persistent instructions on every launch. The copilot cannot modify it.

Projects inside `/workspace` may have their own `.github/copilot-instructions.md` files. Those are read as project-level
instructions and are not mounted separately — they are part of the workspace bind mount and are writable by the copilot.

The directory `project/data/copilot-state` is bind-mounted to `/home/copilot/.copilot` for persistence of command history,
session state, and logs across container restarts. The read-only `copilot-instructions.md` mount overlays the specific file
inside that directory.

## Custom agents

Agent profiles are stored in `project/agents/` as `NN-name.md` files with YAML frontmatter.
The directory is mounted read-only at `/home/copilot/.copilot/agents`, which is the user-level
agents path the Copilot CLI scans on startup. Agents are selectable with the `/agent` slash command.

The mount overlays a subdirectory inside the persistent state mount (`/home/copilot/.copilot`),
so session data is unaffected.

## git hook attack vector

The copilot can modify files in `/workspace`, including `.git/hooks/` inside any repository there. A malicious hook would run
as the host user the next time you execute a git command in that repository. This is not mitigated in the current
implementation. Mitigations to consider: mounting `.git` read-only, auditing hooks after copilot sessions, or using a
separate git repository outside the shared workspace.
