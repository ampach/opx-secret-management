# opx

Run any command with **one project's secrets from 1Password**, for local development on macOS.

```sh
opx pnpm dev                       # project with one Environment
opx --env acme pnpm dev            # project with one Environment per customer
```

Each project gets its own 1Password **service account**, which can see only that project's
Environments (and, if needed, a shared vault). `opx` finds the project you're in, takes that
project's token from the macOS Keychain, and hands it to `op run` for that one command. No token
stays loaded in your shell, and no secret is written to disk.

Projects stay usable **without 1Password**: the code reads ordinary environment variables, so a
teammate who doesn't use 1Password keeps a plain `.env` and never touches `opx`.

- [Install](#install)
- [Set up a project](#set-up-a-project-once-per-project)
- [Join a project](#join-a-project-each-developer)
- [Daily use](#daily-use)
- [Rotate or revoke a token](#rotate-or-revoke-a-token)
- [Teammates without 1Password](#teammates-without-1password)
- [Agents (Claude Code and others)](#agents-claude-code-and-others)
- [Security model](#security-model)
- [Troubleshooting](#troubleshooting)

## How it works

```
your command ──> opx ──> finds .op.env (nearest folder upwards)
                   │
                   ├─ token: Keychain entry named in .op.env, bound to this project folder
                   ├─ which Environment: --env > .op.env.local > .op.env
                   ├─ refuses if filled .env files could leak stale values
                   └─ exec op run [--env-file=<shared refs>] --environment <id> -- your command
```

A project commits up to two small files, neither containing secrets:

| File | Committed | Contents |
|---|---|---|
| `.op.env` | yes | Keychain entry name, Environment prefix/default, shared file |
| `.env.shared` (optional) | yes | `op://vault/item/field` references for secrets common to every Environment |
| `.op.env.local` | **no** (gitignored) | Your personal overrides, e.g. the customer you're working on |

## Install

Requirements: macOS, the 1Password CLI 2.44 or newer, and `jq`.

```sh
brew install 1password-cli jq
git clone git@github.com:ampach/opx-secret-management.git ~/Work/opx-secret-management
cd ~/Work/opx-secret-management && ./install.sh
opx --version
```

`install.sh` links `opx` into `~/.local/bin` (use `--prefix <dir>` for another folder) and warns
if that folder isn't on your `PATH`. To update later, run `git pull` in the clone; the link
follows it.

## Set up a project (once per project)

Done by whoever manages the project in 1Password.

1. **Create Environments**, one per set of values the project runs with. Use a common prefix:
   `myapp · dev`, or one per customer like `myapp · acme`, `myapp · globex`. The separator
   is up to you; keep it identical across the project's Environments.
2. **Optional shared vault** for values common to every Environment (for example
   `myapp-shared`). Create one item per service with fields labelled exactly as you'll
   reference them (`url`, `token`, `api-key`), outside any section.
3. **Create a service account** for the project with access to exactly those Environments
   (and the shared vault). Read-only unless you need writes. Save its token in 1Password.
4. **Create and commit `.op.env`** in the project root. `opx init` asks for each field and writes
   the file (it never overwrites an existing one, and adds `.op.env.local` to `.gitignore`):

   ```sh
   opx init
   # or without questions, e.g. for scripts and agents:
   opx init --token op-sa-myapp --prefix "myapp · " --shared .env.shared
   ```

   The result looks like this (see also [`examples/`](examples/)):

   ```sh
   # single Environment
   OP_TOKEN=op-sa-myapp                # Keychain entry for this project's token
   OP_ENVIRONMENT="myapp · dev"
   ```

   ```sh
   # one Environment per customer
   OP_TOKEN=op-sa-myapp
   OP_ENV_PREFIX="myapp · "        # `--env acme` means "myapp · acme"
   OP_SHARED=.env.shared               # optional shared references
   ```

5. If you use a shared vault, **commit `.env.shared`** with references only:

   ```sh
   REDIS_URL=op://myapp-shared/redis/url
   REDIS_TOKEN=op://myapp-shared/redis/token
   ```

6. **Add `.op.env.local` to `.gitignore`.**
7. Keep a committed `.env.example` listing every variable, for teammates without 1Password.

`.op.env` keys: `OP_TOKEN` (required), `OP_ENV_PREFIX`, `OP_ENVIRONMENT`, `OP_SHARED`.
`.op.env.local` accepts the same keys plus `OP_ALLOW_DOTENV`. Lines are `KEY=value`, quotes and
`#` comments allowed; the files are read as text, never executed, and unknown keys are errors.

## Join a project (each developer)

1. Get the project's service account token from the project owner (through 1Password).
2. Copy it to the clipboard, then in the project folder:

   ```sh
   opx token set      # stores it in the Keychain for this folder, then clears the clipboard
   opx token check    # what the token can see: vaults and Environments (names only)
   opx status         # project, settings, token, chosen Environment
   ```

3. Move any filled `.env` files out of the project (`opx` refuses to run while they're there,
   because tools like Next.js would fill gaps from them).

## Daily use

```sh
opx pnpm dev                          # uses OP_ENVIRONMENT from .op.env / .op.env.local
opx --env acme pnpm dev               # pick the Environment for this run
opx --env acme --no-shared node x.js  # skip the shared file
opx -- list                           # run a command whose name matches a subcommand
opx list                              # Environments the token can see
opx names acme                        # variable names in an Environment (never values)
opx check-shared                      # every reference in .env.shared resolves?
opx init                              # create .op.env in a new project
```

Pin the Environment you're working on, without typing `--env` each time:

```sh
echo 'OP_ENVIRONMENT=acme' > .op.env.local
```

Outside a project (no `.op.env` found), `opx <command>` just runs the command.

## Rotate or revoke a token

- **Rotate:** regenerate the service account token in 1Password, copy it, run `opx token set`.
- **Revoke on this machine:** `opx token remove`.
- **Worktrees** of the same repository share the token. **Moved or re-cloned the project?** The
  token is bound to the repository (or, outside git, the folder) it was set in; run
  `opx token set` again there.
- **Someone leaves:** rotate the service account token; everyone else runs `opx token set`.

## Teammates without 1Password

Nothing changes for them: copy `.env.example` to `.env`, fill in their own keys, run the project
as usual. They don't install `opx`, and agents on their machine use the `.env` too (see below).

## Agents (Claude Code and others)

**Claude Code:** install the plugin, which adds an `opx` skill:

```
/plugin marketplace add ampach/opx-secret-management
/plugin install opx@opx-secret-management
```

On Claude Code 2.1.275 or later this works in one step:
`/plugin install opx --marketplace ampach/opx-secret-management`

**Other agents** (Cursor, Codex, ...): paste [`snippets/AGENTS.snippet.md`](snippets/AGENTS.snippet.md)
into the project's `AGENTS.md`, `CLAUDE.md` or editor rules file.

Both tell the agent to use `opx` only when it's installed, the project has `.op.env` and the
project's token is set (`opx status` shows `token: present`), never to ask for pasted keys, never
to print values, and how to react to each exit code. Teammates who don't use 1Password don't need
the plugin; if they have it, their agent still falls back to `.env` because no token is set.

**Permissions:** don't add a broad allow rule such as `Bash(opx:*)`. `opx` runs *any* command
with the project's secrets, so an allow rule for it approves every command. Allow specific
commands instead, or approve them one by one.

## Security model

`opx` protects against **accidents**:

- running with another project's or another customer's secrets (each token is bound to its
  project folder; multi-Environment projects must name the Environment);
- a stray global `OP_SERVICE_ACCOUNT_TOKEN` in your shell (opx always replaces it);
- stale values from forgotten `.env` files (refused unless you opt in);
- secrets on disk or in your shell history (tokens go clipboard → Keychain; values only exist
  in the running command's environment, and the service account token itself is removed from
  that environment, so `printenv` or a logged `process.env` can't expose it).

It does **not** protect against a program running as your macOS user that deliberately reads
Keychain entries or another project's `.op.env`: any process you run can call `security`.
Output masking by `op run` is best effort, and a running command can always read its own
environment. Give each service account the least access it needs.

## Troubleshooting

| Exit | Message | Fix |
|---|---|---|
| 2 | unknown option / no command / clipboard isn't a token | Check the command line; copy the full `ops_…` token |
| 3 | no `.op.env` found / unknown key / OP_TOKEN is required | Run from inside the project; fix the line named in the message |
| 4 | no token stored / entry belongs to another folder | `opx token set` in this project folder |
| 5 | filled dotenv files found | Move the listed files, or set `OP_ALLOW_DOTENV=1` in `.op.env.local` |
| 6 | no Environment chosen / no Environment named … | `opx list`, then `--env <name>` or `OP_ENVIRONMENT` in `.op.env.local` |
| 7 | could not list Environments / references do not resolve | `opx token check`; the service account may lack access, or a vault item or field name is wrong (`opx check-shared`) |

Common 1Password errors:

- `"<vault>" isn't a vault in this account`: the service account has no access to that vault,
  or the name in a reference is wrong.
- `failed to DecodeSACredentials`: the stored token is truncated or contains extra text; copy
  it again and run `opx token set`.
- `security: ... could not be found in the keychain`: no token set yet for this project.

Any other exit code is your command's own.
