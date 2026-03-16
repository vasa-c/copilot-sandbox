See task.md, audit.md, and the project directory.
Write a set of simple tests below so that users can verify the main features:

* They can edit the same files together.
* Copilot is connected to its service but cannot reach forbidden sites.
* Copilot cannot use SSH.
* Network restrictions can be toggled on and off.
* Etc.

---

## Tests

All tests assume you have completed the steps in `install.md` and have built the images with `devops/build.sh`.

### 1. Shared file editing

1. On the host, create a file: `echo "hello from host" > project/workspace/test.txt`
2. Run `./copilot.sh` and inside the container run: `cat /workspace/test.txt`
   - Expected: file is visible and contains "hello from host"
3. Inside the container run: `echo "hello from copilot" >> /workspace/test.txt`
4. Exit the container and on the host run: `cat project/workspace/test.txt`
   - Expected: file contains both lines
5. Check ownership: `ls -la project/workspace/test.txt`
   - Expected: file is owned by your host UID/GID

Cleanup: `rm project/workspace/test.txt`

---

### 2. Copilot connects to its service but cannot reach forbidden sites

Run `./copilot.sh` and inside the container:

1. `curl -sf https://github.com > /dev/null && echo OK`
   - Expected: `OK`
2. `curl -sf --max-time 5 https://example.com > /dev/null && echo OK || echo BLOCKED`
   - Expected: `BLOCKED`
3. `curl -sf --max-time 5 https://www.google.com/ > /dev/null && echo OK || echo BLOCKED`
   - Expected: `BLOCKED`

---

### 3. SSH is blocked in restricted mode

Run `./copilot.sh` and inside the container:

1. `ssh -o ConnectTimeout=5 -o BatchMode=yes github.com 2>&1 || true`
   - Expected: connection times out or is refused (no route to host)
2. `curl -v --max-time 5 ssh://github.com 2>&1 | head -5`
   - Expected: connection fails

---

### 4. Network restriction can be turned off and on

1. `./restrict.sh status` — expected: `on` (or default)
2. `./restrict.sh off` — expected: "Network restrictions disabled"
3. `./restrict.sh status` — expected: `off`
4. Run `./copilot.sh` — expected: warning message about unrestricted access is printed before starting
5. Inside the container: `curl -sf --max-time 5 https://example.com > /dev/null && echo OK`
   - Expected: `OK` (now reachable)
6. Exit, then `./restrict.sh on`
7. Run `./copilot.sh` — expected: "Network: restricted (tinyproxy allowlist)" message
8. Repeat test 2 from section 2 to confirm restrictions are back

---

### 5. Containers are removed on exit

1. Run `./copilot.sh` in one terminal
2. In another terminal: `docker ps` — note container names
3. Exit `copilot.sh`
4. `docker ps -a` — expected: none of the copilot/proxy containers remain

---

### 6. copilot-instructions.md is read-only

Run `./copilot.sh` and inside the container:

1. `echo test >> /home/copilot/.copilot/copilot-instructions.md`
   - Expected: `bash: /home/copilot/.copilot/copilot-instructions.md: Read-only file system` (or similar error)

---

### 7. Session data persists across restarts

1. Run `./copilot.sh`, execute a few commands, then exit
2. Check that `project/data/copilot-state/` contains files (history, logs, etc.)
3. Run `./copilot.sh` again — command history should be available (press Up arrow)

---

### 8. Copilot runs without manual approval in restricted mode

1. `./restrict.sh on`
2. Run `./copilot.sh`
3. Ask the copilot to do a simple action (e.g., list files)
   - Expected: action executes without a confirmation prompt

In unrestricted mode (`./restrict.sh off`), the same action should require manual approval.

---

### 9. Multiple copilot instances share the proxy

1. `./restrict.sh on`
2. In terminal A run `./copilot.sh`
3. In terminal B run `./copilot.sh`
4. Both sessions should start successfully (proxy is reused)
5. In terminal B, verify network works: `curl -sf https://github.com > /dev/null && echo OK`
   - Expected: `OK`
6. Exit terminal A (Ctrl+D or `exit`)
7. In terminal B, verify network still works: `curl -sf https://github.com > /dev/null && echo OK`
   - Expected: `OK` (proxy is still running because terminal B is still active)
8. Exit terminal B
9. `docker ps` — expected: no copilot or proxy containers remain

