# Shell Commands

- Never run a bare `ls`: pass a path (`ls .`, `ls dir`) or use `command ls`. In agent shells `ls` is aliased to `eza`, which reads paths from stdin when given none, and the Bash tool never closes stdin, so the call hangs until it times out. For any other command that may read stdin, add `</dev/null` when in doubt.
