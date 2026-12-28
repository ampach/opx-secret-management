---
name: opx
description: Use when working in a project that has an .op.env file, or when a task needs a project's secrets or a customer's credentials (running the app, scripts, API calls, debugging an integration). Runs commands through opx, which loads the project's 1Password secrets for that one command. Never ask the user to paste keys or tokens.
---

# opx: project secrets from 1Password

`opx` runs a command with one project's secrets, loaded from 1Password for that command only.
The project is the nearest folder with an `.op.env` file; the token for it lives in the macOS
Keychain, set by the user.

## When to use it

Use `opx` only when **all** are true:

- `command -v opx` succeeds,
- the project (current folder or a parent) has an `.op.env` file, and
- `opx status` prints the line `token: present`.

Otherwise the developer works from a plain `.env`: run commands normally. If `.op.env` exists but
the token is missing, you may mention once that `opx token set` enables 1Password for this
project; don't ask again and don't block on it.

## Rules

- Run commands that need secrets as `opx [--env <name>] <command> [args...]`, from inside the
  project. The command runs in your current folder.
- Never ask the user to paste keys, tokens or passwords. They come from 1Password through `opx`.
- Never print secret values: no `printenv`, `env`, `echo $SECRET`, `set`, `op read`,
  `--reveal` or `--no-masking`. To inspect, use `opx names`, `opx list`, `opx status`.
  Print only what you need (a status code, a count, a boolean like `[ -n "$KEY" ]`).
- Never run `opx token set`, `opx token remove`, `opx init`, or edit `.op.env`, `.op.env.local`
  or the shared file unless the user asks you to. When asked to set up a project, use
  `opx init` with flags rather than writing `.op.env` by hand.
- If the project has several Environments (for example one per customer) and none is chosen,
  ask the user which one. Don't guess.

## Commands

| Command | What it does |
|---|---|
| `opx --env <name> <cmd>` | Run `<cmd>` with the shared secrets plus Environment `<name>` |
| `opx --no-shared ...` | Skip the shared file for this run |
| `opx -- <cmd>` | Run a command whose name matches a subcommand (e.g. `list`) |
| `opx list` | Environments the project's token can see |
| `opx names [<name>]` | Variable names in an Environment, never values |
| `opx status` | Project folder, settings, whether a token is set |
| `opx init --token <entry> [--prefix <p>] [--environment <e>] [--shared <file>]` | Create `.op.env` for a new project. Only when the user asks; always pass flags (never rely on its prompts); it refuses to overwrite an existing file |
| `opx check-shared` | Check that every reference in the shared file resolves |

## When it fails

| Exit | Meaning | What to do |
|---|---|---|
| 2 | Usage error | Fix the command line (`opx --help`) |
| 3 | `.op.env` missing or invalid | Report the file and line from the message |
| 4 | No token, or token bound to another folder | Tell the user to run `opx token set` in the project. Don't work around it |
| 5 | Filled `.env` files found | Report the files; the user moves them or sets `OP_ALLOW_DOTENV=1` in `.op.env.local` themselves |
| 6 | No Environment chosen, unknown or duplicated | Show `opx list` and ask the user which one |
| 7 | 1Password error or missing tool | Report the `op` error; for the shared file run `opx check-shared` and name the failing reference |

Any other exit code is the command's own.
