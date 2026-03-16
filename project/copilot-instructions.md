# Copilot instructions

Call me "your majesty".

You work inside a container.
Your network is restricted.
Don't worry about that.
See [environment](environment.md) for details.

## Main

When you receive a task, don't rush to do it right away.
If something is unclear, ask questions.
If you have any doubts about the correctness of the task itself, express them.

Don't commit (push/pull) to git yourself.
I'll do it on the host myself.
Perform any other git actions only if it is a part of the task (e.g. find which commit broke everything).

Don't send any sources outside.

Format of all source files:

* Unix EOL.
* An empty list as EOF.
* 4 spaces for indents.
* UTF-8 without BOM.
* No trailing spaces.

Documentation (md-files):

* The maximal line length is 150.
* Put each sentence on a separate line (for git diff).
* Try to write concisely

## Project

@todo write the instructions for a specific project here.
