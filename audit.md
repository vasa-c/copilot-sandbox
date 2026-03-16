See task.md and all links in README.md.
One person completed the task in the `project` directory.
But I don't trust him.
So I hired another person to conduct a security audit and fix some issues.
The report is written below in this file after "---".

But I don't trust him either.
Conduct a full security audit after that audit.

Focus not on standard external threats, but on what the copilot can do internally, so that it cannot break into the host or make bad requests.
Give unique numbers for all items.
After an item is processed, write down the result like `FIXED: how` or `REFUSED: why`.

And YES! There is a token inside here. You are working on it. It is not committed anywhere.

---

## Audit findings

### 1. LOW — No `.gitignore` in the project template

There is no `.gitignore` file. The install docs say `.env` "is listed in `.gitignore` by convention", but the file does not exist.
Any operator who does `git init` in the project directory and commits without thinking will leak the token.

**Fix:** add `devops/.gitignore` (or a root `.gitignore`) containing at minimum:

```
.env
.network_mode
```

**REFUSED:** project/devops is not intended to be stored in any repository, so .gitignore protection is not needed.

---

### 2. HIGH — Git hooks attack vector is unmitigated

`implementation.md` acknowledges this but marks it "to consider". The copilot has read-write access to `/workspace` including any `.git/hooks/` directories inside it.
A hook written there executes as the host user the next time the host runs a git command — without any sandbox or approval.
This is the most realistic internal threat (no network needed, silent, persistent across container restarts).

**Recommended mitigations (pick one or combine):**

1. Mount the entire `.git` directory read-only: `- ../workspace/.git:/workspace/.git:ro` — works if the copilot does not need to commit.
2. If the copilot must commit: add a host-side git alias or wrapper that audits `hooks/` before every git invocation.
3. Document the risk in `environment.md` so the operator knows to inspect hooks after sessions.

**REFUSED:** workspace structure is project-specific — no single mitigation fits all cases. The risk is documented in `install.md`
and tracked in `todo.md` for per-project consideration.

---

### 3. HIGH — DNS is an unrestricted exfiltration channel in restricted mode

The proxy allowlist controls HTTP/HTTPS hostnames but DNS queries are not proxied — they go directly to Docker's internal resolver, which forwards them upstream.
The copilot can exfiltrate data by encoding it in DNS query labels (DNS tunneling) to a domain it controls, completely bypassing the tinyproxy filter.

**Recommended fix:** add a DNS sinkhole or a filtering resolver (e.g., dnsdist, unbound with RPZ) as a third sidecar,
or redirect port 53 in the internal network to a resolver that only resolves the allowed hostnames.

A simpler partial fix: in `tinyproxy.conf` set `DisableViaHeader Yes` and point the internal network at a controlled resolver
via `dns:` in `docker-compose.restricted.yml`.

**REFUSED:** requires a DNS-filtering sidecar (e.g., unbound) which adds significant complexity. More importantly, the allowlist
already includes broad entries like `*.github.com`, so DNS tunneling via allowed subdomains remains possible regardless.
Mitigation would only be meaningful alongside a much stricter allowlist. Tracked in `todo.md`.

---

### 4. MEDIUM — `COPILOT_ALLOW_ALL=1` is not an official CLI flag

`copilot.sh` passes `-e COPILOT_ALLOW_ALL=1` to skip manual approval in restricted mode. `implementation.md` simultaneously says
"the user can type `/allow-all` inside the session to skip per-action prompts", which implies the environment variable may not actually be recognized.
If the variable does nothing, restricted mode still requires per-action approval (more secure than intended, but misleading).
If it does work, the copilot can execute any command without confirmation whenever the network is restricted.

**Recommendation:** verify whether the env var is recognized by the installed version of the Copilot CLI. If not, remove it and document
that the user should type `/allow-all` inside the session. If it is recognized, the current behavior is consistent with the design in
`task.md` but should be clearly documented.

**FIXED:** replaced `-e COPILOT_ALLOW_ALL=1` with the official `--allow-all` CLI flag passed directly to the copilot command.
Removed the incorrect `/allow-all` mention from `implementation.md`.

---

### 5. MEDIUM — `devops/data/gh-config` is mounted writable

`/home/copilot/.config/gh` is bind-mounted from `project/data/gh-config`. The copilot can write any file there — including `hosts.yml`,
which controls gh authentication endpoints. A modified `hosts.yml` could point `api.github.com` at an attacker-controlled server
and persist on the host after the container exits.

**Recommended fix:** mount the directory read-only (`:ro`) and accept that the copilot cannot re-authenticate or refresh tokens inside
the container. Token rotation is an operator task done outside the container.

**REFUSED:** the copilot already has write access to its own home directory inside the container regardless of host mounts.
The mount only adds persistence — it does not grant any additional capabilities. The `gh-config` mount was removed as unnecessary
(authentication is via `GH_TOKEN` env var); replaced with a `~/.copilot` mount for history and session persistence.

---

### 6. MEDIUM — `shell.sh` is not guarded

`shell.sh` starts a root shell in the copilot container with no confirmation prompt and no access control — anyone who can run the script
gets root inside the container (which shares the workspace bind mount). This is intentional per `task.md` but should be documented as a
maintenance tool, not a routine tool, and ideally restricted by file permissions (`chmod 700 shell.sh`).

**REFUSED:** the copilot has no access to the host and cannot run `shell.sh`. Not a copilot threat.

---

### 7. LOW — Proxy CONNECT is open to all allowed hostnames on port 443

`ConnectPort 443` combined with `FilterDefaultDeny Yes` allows HTTPS tunneling (CONNECT method) to any hostname that matches the allowlist.
The full TCP connection is end-to-end encrypted and tinyproxy cannot inspect its content — path-level filtering is not possible without
TLS inspection (which would require injecting a CA cert into the container).

This is an acceptable tradeoff given the constraints, but operators should be aware that a `github.com` allowlist entry means any HTTPS
path on `github.com` is reachable.

**REFUSED:** standard behavior for any HTTPS proxy. TLS inspection is the only alternative and is disproportionately complex. Not an additional copilot threat.

---

### 8. LOW — Tinyproxy filter includes broad package registries

`tinyproxy.filter` allows npm (`npmjs.com`), PyPI (`pypi.org`), and Debian apt. Any package published to these registries is reachable.
A supply-chain attack (typosquatting, malicious dependency) would not be blocked by the proxy. This is a standard risk with package
registries and is expected for a development environment, but the operator should be aware that "restricted network" does not mean
"only known-good software".

**Recommendation:** scope the filter to only the registries actually needed for the project. The base filter is intentionally broad; trim it per project.

**REFUSED:** intended behaviour. The recommendation to trim per project is already documented above.

---

### 9. INFORMATIONAL — `copilot-instructions.md` placeholder

`copilot-instructions.md` contains `@todo`. The instructions are mounted read-only into the container, which is correct. Once the operator
fills in real instructions, they should explicitly tell the copilot not to attempt to read or exfiltrate the contents of files outside
`/workspace` and not to run commands that enumerate the host filesystem via the workspace mount.

**REFUSED:** instructions are not a hard technical boundary. Useful for the operator to fill in per project, but not a security control.

---

## Second audit findings

### 10. MEDIUM — Tinyproxy runs as root inside the proxy container

`tinyproxy.conf` sets `User root` / `Group root`. The proxy container is the only component with unrestricted outbound network access.
If the copilot triggers a tinyproxy vulnerability via a crafted HTTP request, it gains root in that container — full internet access,
ability to install tools, and a foothold outside the internal network. Since port 8888 is above 1024, there is no reason to keep root
privileges after startup.

**Fix:** change `User root` / `Group root` to `User tinyproxy` / `Group tinyproxy`. The `tinyproxy` user and group are created by the
Debian package during installation. PidFile is in `/tmp` (world-writable), filter and conf are readable — no root needed.

**FIXED:** replaced `User root` / `Group root` with `User tinyproxy` / `Group tinyproxy` in `devops/proxy/tinyproxy.conf`.

---

### 11. LOW — `ConnectPort 563` allows unnecessary NNTPS tunneling

`tinyproxy.conf` allowed `CONNECT` on port 563 (NNTPS). None of the services in the allowlist use this port.
An attacker-controlled server listening on port 563 of an allowed domain would get a full encrypted TCP tunnel through the proxy — an
additional channel beyond the already-necessary port 443.

**Fix:** remove `ConnectPort 563`.

**FIXED:** removed the `ConnectPort 563` line from `devops/proxy/tinyproxy.conf`.

---

### 12. LOW — `COMPOSE_PROJECT_NAME` misspelled as `COMPOSER_PROJECT_NAME`

Both `.env` and `.env.example` use `COMPOSER_PROJECT_NAME` (a PHP Composer variable). Docker Compose ignores it and falls back to the
directory name (`devops`). If multiple project instances exist on the same host, their container and network names collide. Not a direct
security issue, but collisions can route traffic to the wrong proxy or expose the wrong workspace.

**Fix:** rename to `COMPOSE_PROJECT_NAME`.

**FIXED:** renamed `COMPOSER_PROJECT_NAME` to `COMPOSE_PROJECT_NAME` in both `.env` and `.env.example`.

---

### 13. MEDIUM — Copilot can exfiltrate workspace data via the GitHub API

In restricted mode, the copilot runs with `--allow-all` (no human approval) and can reach `*.github.com` through the proxy.
It can read any file in `/workspace`, encode it, and POST to the GitHub API — creating gists, issue comments, or commits to any
repository the token has access to. The exfiltration requires no special tools (curl and the GH_TOKEN environment variable are enough)
and leaves no trace inside the container.

**REFUSED:** inherent to the design. The copilot needs both command execution and GitHub connectivity to function. The proxy allowlist
limits destinations but cannot prevent data leaving via GitHub itself. The operator should use a fine-grained PAT with minimal
repository scope to limit the blast radius.

---

### 14. LOW — Persistent state directory can carry a payload across sessions

`data/copilot-state` is mounted read-write at `/home/copilot/.copilot` and survives container restarts. A malicious copilot could plant
files there (e.g., shell profiles, copilot CLI config overrides) that alter behavior in the next session. The attack is subtle because
the operator has no reason to inspect this directory between sessions.

**REFUSED:** persistence of history and session state is a core feature. The operator can wipe `data/copilot-state` between sessions if
trust is a concern. Documented the risk in `install.md`.

---

### 15. INFORMATIONAL — No container resource limits

The copilot and proxy containers have no CPU, memory, or PIDs limits. A malicious copilot could fork-bomb, mine crypto on allowed
hosts, or fill the host disk through `/workspace` or the state mount. This is standard Docker hardening rather than a project-specific
issue.

**REFUSED:** resource limits depend on the host and workload. The operator can add `deploy.resources.limits` to `docker-compose.yml`.
Not adding defaults to avoid breaking legitimate heavy workloads (large builds, etc.).

---

### 16. MEDIUM — Network mode check is fail-open for corrupted state

`copilot.sh` reads `.network_mode` and checks `if [ "${NETWORK_MODE}" = "on" ]`. Any value other than the literal string `on`
(e.g., `ON`, `yes`, empty string, garbage from a partial write) falls through to the `else` branch — unrestricted mode with full
internet access. Combined with the absent file defaulting to `on`, this means: missing file = safe, corrupted file = unsafe.

**Fix:** invert the logic. Treat the mode as unrestricted only when the file exists and contains exactly `off`. Everything else
(missing file, empty file, unknown content) defaults to restricted.

**FIXED:** changed `copilot.sh` to check for `"off"` instead of `"on"`. The file is now read as: `if file exists AND contains "off"
then unrestricted, else restricted`. All three branches (read, cleanup, main) updated.

