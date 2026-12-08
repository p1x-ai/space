# 03 — CLI conventions

Rules that every `p1x` command follows.

## 1. Command tree

```
p1x
├── install --remote --ssh <user>@<host>      04
├── remote
│   ├── git                                    05
│   ├── list | use <name> | status | remove <name>
├── device add <name> | list | remove <name> | rotate     02 §9
├── create project <name> --with=<roles>       06
├── project list | show <name> | add-role <name> <role> | delete <name>
├── connect [<name>/<role>] [--mcp | --shell] | --host     07
├── mcp <name>/<role>                          07 §4 (stdio MCP bridge, run by AI tools)
├── models [<target>] | set | preset | test | stats            14
├── task run | list | show | abort  <name>/<role>                14
├── vm start | stop | restart | diff | logs  <name>/<role>
├── logs pull [<name>/<role>]
├── vpn up | down | status
├── doctor
├── upgrade [--remote]
├── version
└── daemon                                     08 (server only)
```

**CLI-001** Commands MUST be `p1x <noun> <verb>` or `p1x <verb>` for the five main commands
(`install`, `create`, `connect`, `doctor`, `upgrade`). `p1x create project` and `p1x project create`
are the same command.

## 2. Global flags

| Flag | Meaning |
|---|---|
| `--remote <name>` | Act on this remote (default: the current one, `~/.config/p1x/current`). |
| `--json` | Machine-readable output on stdout; never prompts (CLI-010). |
| `--yes`, `-y` | Accept defaults and confirmations. Never accepts a destructive confirmation by name (CLI-013). |
| `--dry-run` | Print what would be done; change nothing. |
| `-v`, `--verbose` | Show each step and remote command. `-vv`: also HTTP requests. |
| `--no-color` | Same as `NO_COLOR=1`. |
| `-h`, `--help` | Help for the command, with examples. |

## 3. Output

**CLI-002** Human output goes to stderr for progress and stdout for results, so `p1x … > file` keeps only results.

Progress lines use one format:

```
Setting up the server (about 5 minutes)
  ok   packages, Firecracker, guest kernel
  warn ufw was active: disabled (p1x manages the firewall)
  fail golden image: download timed out
```

**CLI-003** Each long step shows an estimate; any step over 2 s shows a spinner on a TTY.
**CLI-004** Colours only on a TTY and when `NO_COLOR` is unset.
**CLI-005** Times are relative in lists (`4 min ago`) and ISO 8601 in `--json`.

## 4. Prompts

**CLI-010** Prompts only appear on an interactive TTY. Without a TTY (or with `--json`), a missing
required answer is an error (exit 2) that names the flag to pass.

**CLI-011** Secrets (tokens, keys, passwords) are read with hidden input, or from an environment
variable named by a flag (`--openrouter-key-from-env`, `--token-from-env GIT_TOKEN`). They are never
accepted as plain command-line arguments (they'd end up in shell history).

**CLI-012** Lists in prompts support type-to-filter; the default choice is first and marked.

**CLI-013** Destructive actions (`project delete`, `remote remove`) ask the user to type the name;
`--yes` does not skip this; `--confirm=<name>` does.

## 5. Files on the user's computer

| Path | Content | Mode |
|---|---|---|
| `~/.config/p1x/current` | name of the current remote | 0600 |
| `~/.config/p1x/remotes/<name>.toml` | remote profile (below) | 0600 |
| `~/.config/p1x/wg/<name>.key`, `.pub`, `.iface` | device WireGuard key, interface name | 0600 |
| `~/.config/p1x/remotes/<name>.cert.pem` | pinned p1xd certificate | 0600 |
| `~/.local/state/p1x/p1x.log` | CLI log (last 5 MB, rotated) | 0600 |
| `~/.ssh/config` | block `# BEGIN p1x <name>` … `# END p1x <name>` with `Host p1x-<name>` | unchanged |
| OS keychain | `p1x/<name>/api-token` | |

`XDG_CONFIG_HOME` and `XDG_STATE_HOME` are honoured; `P1X_HOME` overrides both.

Remote profile:

```toml
name          = "prod"
public_host   = "203.0.113.10"
ssh_user      = "debian"
ssh_port      = 22
vpn_server_ip = "10.8.0.1"
vpn_address   = "10.8.0.2/24"
wg_interface  = "p1x0"
wg_port       = 51820
server_pubkey = "…="
locked        = true
api           = "https://10.8.0.1:7070"
api_token     = "keychain"        # or "file" when no keychain is available
```

**CLI-020** The API token is stored in the OS keychain (macOS Keychain, Linux Secret Service). Without a
keychain, in `~/.config/p1x/remotes/<name>.token` (0600), with a one-time warning.

## 6. Exit codes

| Code | Meaning | Example |
|---|---|---|
| 0 | Success | |
| 1 | Unexpected error | p1xd returned 500 |
| 2 | Wrong usage | unknown flag, invalid name, missing answer without a TTY |
| 3 | Remote unreachable | SSH failed; VPN down; p1xd not answering |
| 4 | Credentials | invalid Git token; token lacks a scope or a repository |
| 5 | Server not suitable | no KVM; unsupported OS; Docker present without `--force` |
| 6 | Conflict | project exists; address in use; operation already running |
| 130 | Interrupted (Ctrl-C) | |

## 7. Errors

**CLI-030** Every error message says what happened, why if known, and what to do next, in one to three lines:

```
error: can't reach p1xd at 10.8.0.1:7070
  the VPN tunnel p1x0 has no recent handshake
  try: p1x vpn up   (then: p1x doctor)
```

**CLI-031** With `--json`, errors go to stdout as:

```json
{ "error": { "code": 3, "kind": "remote_unreachable", "message": "…", "hint": "p1x vpn up" } }
```

## 8. Versions

**CLI-040** `p1x version` prints the CLI version and, when reachable, the p1xd version and API version.
**CLI-041** The CLI MUST work with a p1xd of the same major version; for a newer minor p1xd, unknown
fields are ignored; for an older one, features it lacks are reported as "needs `p1x upgrade --remote`".

## 9. Privacy

**CLI-050** No telemetry. The CLI only talks to the remotes the user configured, the Git host API the user
chose, and (for `upgrade`) GitHub Releases.
