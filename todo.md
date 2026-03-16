# Todo

## Git hooks attack vector

The copilot has write access to `.git/hooks/` inside any repository in `workspace`. A malicious hook executes as the host user
on the next git command. The right mitigation depends on the project structure (whether the copilot needs to commit, whether
`.git` can be mounted read-only, etc.). Think about this when setting up a new instance and document the chosen approach.

See also: the git hooks section in `install.md`.

## DNS tunneling in restricted mode

Docker's internal DNS resolver forwards queries upstream regardless of the tinyproxy allowlist, so DNS tunneling to an
attacker-controlled domain is possible even in restricted network mode. A filtering DNS sidecar (e.g., unbound) would help,
but is complex and of limited value while the allowlist includes broad entries like `*.github.com`. Consider revisiting if
the allowlist is tightened significantly.
