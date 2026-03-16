# Install

## Prerequisites

Only Docker is required on the host. No other software, no `sudo`, no firewall changes.

## 1. Copy the project directory

Place the `project` directory anywhere on the host. You can have multiple copies for different projects.

## 2. Build the images

Run `build.sh` from the `devops` directory. It detects your UID and GID and bakes them into the copilot image
so that files in `workspace` are owned by the same user on both the host and in the container.

```
cd project/devops
./build.sh
```

## 3. Create a GitHub token

1. Open https://github.com/settings/personal-access-tokens/new (fine-grained tokens).
2. Set an expiration that matches your security policy.
3. Under **Permissions → Account permissions**, find **Copilot Requests** and set it to **Read and write**.
4. Click **Generate token** and copy the value immediately.

You may not do this.
Just run the `/login` in the copilot console the first time you launch it.
But this will give him rights to all your repos on GitHub.

## 4. Configure the environment file

```
cp project/devops/.env.example project/devops/.env
```

Open `.env` and replace `your_github_token_here` with the token from step 3.

The `.env` file must not be committed to version control.
Verify your project's `.gitignore` if you are working inside a git repository.

## 5. Put your project files in workspace

Copy or check out your project files into `project/workspace`. The directory is mounted read-write inside the container at `/workspace`.

## 6. Start the copilot

From the project root:

```
./copilot.sh
```

By default the network is restricted. The copilot can only reach GitHub and common package registries. See `restrict.sh` below for details.

## Scripts

| Script | Description |
|---|---|
| `copilot.sh` | Start the copilot CLI. |
| `shell.sh` | Open a root shell in a fresh container (for maintenance). |
| `restrict.sh on` | Enable network restrictions (default). |
| `restrict.sh off` | Disable network restrictions (full internet access). |
| `restrict.sh status` | Show current network mode. |

## Installing additional software

Edit `devops/copilot/Dockerfile` to install whatever tools your project needs. Rebuild with `devops/build.sh` after any change.

## Rebuilding after UID/GID change

If you move the project to a machine with different user UID/GID, run `devops/build.sh` again. Existing files in `workspace`
may need their ownership corrected on the host with `chown -R <uid>:<gid> project/workspace`.

## Git hooks security

The copilot has write access to everything in `workspace`, including `.git/hooks/` directories inside any repository there.
A hook placed by the copilot will execute as your host user the next time you run a git command in that repository.

If this is a concern for your project, consider one of:

- Mounting `.git` read-only in `docker-compose.yml` (prevents the copilot from committing too).
- Auditing `.git/hooks/` after each copilot session before running git on the host.
- Keeping the repository outside `workspace` and only sharing specific source trees.

## Persistent session state

The directory `data/copilot-state` persists command history, session logs, and other Copilot CLI data across container restarts.
A malicious copilot could plant files there that influence behavior in future sessions. If trust is a concern, wipe the directory
between sessions: `rm -rf project/data/copilot-state/*`.

