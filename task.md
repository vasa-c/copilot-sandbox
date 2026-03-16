There is one guy from your family and I don't trust him.
Nothing personal, I trust nobody.
I want you to limit his capabilities as much as possible.

The main things:

* A copilot works inside a container
* His rights are limited
* The container network is limited (see below)

## Project directory

Create the `project` folder here.
It is a template for a single running copilot instance.
Its structure is:

* `workspace` - his workspace (mounted to the copilot container).
* `data` - data mounted from the container for permanent storage: sessions, history, etc.
* `devops` - a Docker Compose project (see below).

## Use case

* A user (me) needs an assistant to work on a project.
* Takes this `project` directory and places it anywhere on the host.
* Puts the files to be worked on into `workspace`.
* If the copilot needs additional software, installs it in the `Dockerfile`.
* Runs a script and gets a copilot shell in a container.
* Makes as many copies for different projects as needed.

## Host dependencies

The host must have only Docker.
This project should not require the user to install anything on the host, change the host firewall rules, or run administrative scripts with `sudo`.

## Devops directory

In the `devops` directory, create a Docker Compose project with the `copilot` service:

* Mount the `workspace` to `/workspace`.
* Mount persistent data to the host `data` directory.
* Install copilot-cli to the container.

Depending on the project type, other software may be installed.
Choose a common base image, not an exotic one.

Authentication must be by gh-token, not through `/login`, because it grants too many privileges.

The copilot should not run as a daemon.
When you launch the console, the necessary containers are created.
When you exit, everything stops.

## User

The copilot must work as a regular user, not root.

We will edit the files together, you on the host and the copilot in the container.
To avoid problems, it must work under the same UID, GID, and UMASK.

Ideally, it will be determined based on the file owner (`Dockerfile` can be used for this).
If it is too difficult, put the IDs in constants (`ARG` in the `Dockerfile`).
Default: 1000:1000.

## Git hooks, etc.

One of the attack vectors is the use of host software with shared files.
For example, git.
The copilot can modify hooks in a repository in the `workspace`.
They will be run when you run a git command on the host.

## Network

The network inside the copilot container must be restricted by rules that you can set and change.
I would install `tinyproxy` in a neighboring container.
But maybe you know a better option.

I need a shell script to quickly toggle restrictions on and off.

You may suggest other additional ways of restriction.
One colleague before you suggested changing firewall rules inside Docker.
However:

* See above "host dependencies"
* Don't lock everything so that you can't unlock it later
* Don't make it too complicated

## Scripts

Place the following shell scripts in the project root to be run on the host:

* `shell.sh` — open a root shell in the container
* `copilot.sh` — start the copilot CLI
    * if the network is restricted, it can be allowed to perform any commands without manual approval
    * if not restricted, show a warning and run the copilot in the mode that requires manual approval for actions
* `restrict.sh` — switch the network restriction mode

## Documentation

After you finish, write the documentation:

* `install.md` — for users on how to install an instance, create the token, etc.
* `environment.md` — for the copilot about its environment.
* `implementation.md` — with decisions you made that are not described here.
* `todo.md` — with things for the future.

Then I'll create the following files:

* `audit.md` — to audit your solution.
* `test.md` — with steps by which the user can check the functionality.

If somebody changes the project, they must keep the documentation up to date.

## File format

* Use Unix line breaks.
* Add an empty line at the end of the file.
* Use 4 spaces for indentation.
* Don't use emoji or similar decorations in files with code.
* Maximum line length in markdown files: 150 characters.
