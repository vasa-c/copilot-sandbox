# Environment

This document describes the runtime environment of the copilot container.

## User

You run as the `copilot` user. The UID and GID match the owner of the host workspace, so files you create in `/workspace`
will be owned by the same user on the host.

You do not have `sudo` access.

## Workspace

Your working directory is `/workspace`. It is a bind mount shared with the host. Files you create or modify here are
immediately visible on the host and vice versa.

Do not place secrets in `/workspace`. The host user has full access to its contents.

## Authentication

The `GH_TOKEN` environment variable is set from `devops/.env`. The copilot CLI uses it directly — no `gh auth login` needed. The token must be a fine-grained PAT with the **Copilot Requests** permission.

## Network

Outbound network access depends on the mode set by `restrict.sh`:

**Restricted (default):**
- Your container has no direct route to the internet.
- All traffic is routed through a tinyproxy sidecar.
- Only the hosts listed in `tinyproxy.filter` are reachable:
  - GitHub (`*.github.com`, `*.githubusercontent.com`, `ghcr.io`, etc.)
  - Debian apt (`*.debian.org`)
  - npm (`*.npmjs.org`, `*.npmjs.com`)
  - PyPI (`*.pypi.org`, `*.pythonhosted.org`)

**Unrestricted:**
- Your container has direct internet access.
- You are warned at startup and must manually approve each action.

DNS resolution works in both modes. Docker's internal resolver is available.

## Persistent data

The directory `/home/copilot/.copilot` is bind-mounted from `project/data/copilot-state` on the host and survives container
restarts. It contains command history, session state, logs, and other Copilot CLI data.

The file `project/copilot-instructions.md` is mounted read-only into the container at
`/home/copilot/.copilot/copilot-instructions.md`. The copilot reads it on every launch. Edit it on the host; the copilot
cannot modify it.

If a project inside `/workspace` has its own `.github/copilot-instructions.md`, the copilot will read it as project-level
instructions in addition to the instance-level file above.

The directory `project/agents` is mounted read-only at `/home/copilot/.copilot/agents`. It contains custom
agent profiles for this instance. Use the `/agent` slash command to browse and select an agent.

Everything else in the container is ephemeral and is discarded when the container exits.

## Installed tools

| Tool         | Purpose |
|--------------|---|
| `copilot`    | GitHub CLI |
| `git`        | Version control |
| `curl`       | HTTP client |

Additional tools can be installed in `devops/Dockerfile`.
