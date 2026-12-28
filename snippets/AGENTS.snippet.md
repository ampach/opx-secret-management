<!-- BEGIN:opx -->
## Secrets (opx)
- If `opx` is installed, the project has an `.op.env` and `opx status` shows `token: present`, run commands that need secrets as `opx [--env <name>] <command>`; otherwise use the plain `.env` as usual.
- Never ask for pasted keys or tokens, and never print secret values (`printenv`, `echo $KEY`, `--reveal`, `--no-masking`).
- Inspect with `opx names`, `opx list`, `opx status` (names only, never values).
- Don't run `opx token set/remove`, `opx init` or edit `.op.env*` unless asked; to create `.op.env`, use `opx init --token … [--prefix …] [--environment …] [--shared …]`.
- Several Environments and none chosen: ask which one, don't guess.
- Exit 4 (token bound elsewhere): tell the user to run `opx token set`. Exit 5: report the `.env` files found. Exit 6: show `opx list` and ask.
<!-- END:opx -->
