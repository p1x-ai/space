# Context Pack: `ws/2-cli-core`

Owning requirements: **17**

## Fixed Values (from `internal/spec`)
- VPN: `10.8.0.0/24` (`p1x0`, server `10.8.0.1`, UDP `51820`)
- VMs: `10.9.n.0/24` on per-project bridge `br-p1x-<n>` (gw `.1`, `front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+)
- API: `https://10.8.0.1:7070` (TLS pinned, SHA-256 bearer) · MCP proxy: `http://10.8.0.1:8080/project-<name>/<role>/mcp`
- Guest: OpenCode `:4096` · MCP `:3000` · LLM proxy `127.0.0.1:8787/as/<assistant>/api/v1`
- CLI naming update: `p1x teleport` (alias `connect`) opens `<project-name>/<role>` list

## Requirements

- **ARC-001** (`01-architecture.md`, M1, R2): The CLI and p1xd MUST be built from the same source and version.
- **ARC-002** (`01-architecture.md`, M1, R2): The CLI MUST refuse to talk to a p1xd whose API major version differs, and MUST offer `p1x upgrade --remote`.
- **CLI-001** (`03-cli-conventions.md`, M1, R5): Commands MUST be `p1x <noun> <verb>` or `p1x <verb>` for the five main commands (`install`, `create`, `connect`, `doctor`, `upgrade`). `p1x create project` and `p1x project create` are the same command.
- **CLI-002** (`03-cli-conventions.md`, M1, R5): Human output goes to stderr for progress and stdout for results, so `p1x … > file` keeps only results.
- **CLI-003** (`03-cli-conventions.md`, M1, R5): Each long step shows an estimate; any step over 2 s shows a spinner on a TTY.
- **CLI-004** (`03-cli-conventions.md`, M1, R5): Colours only on a TTY and when `NO_COLOR` is unset.
- **CLI-005** (`03-cli-conventions.md`, M1, R5): Times are relative in lists (`4 min ago`) and ISO 8601 in `--json`.
- **CLI-010** (`03-cli-conventions.md`, M1, R5): Prompts only appear on an interactive TTY. Without a TTY (or with `--json`), a missing required answer is an error (exit 2) that names the flag to pass.
- **CLI-011** (`03-cli-conventions.md`, M1, R1): Secrets (tokens, keys, passwords) are read with hidden input, or from an environment variable named by a flag (`--openrouter-key-from-env`, `--token-from-env GIT_TOKEN`). They are never accepted as plain command-line arguments (they'd end up in shell history).
- **CLI-012** (`03-cli-conventions.md`, M1, R5): Lists in prompts support type-to-filter; the default choice is first and marked.
- **CLI-013** (`03-cli-conventions.md`, M1, R5): Destructive actions (`project delete`, `remote remove`) ask the user to type the name; `--yes` does not skip this; `--confirm=<name>` does.
- **CLI-020** (`03-cli-conventions.md`, M1, R1): The API token is stored in the OS keychain (macOS Keychain, Linux Secret Service). Without a keychain, in `~/.config/p1x/remotes/<name>.token` (0600), with a one-time warning.
- **CLI-030** (`03-cli-conventions.md`, M1, R5): Every error message says what happened, why if known, and what to do next, in one to three lines:
- **CLI-031** (`03-cli-conventions.md`, M1, R5): With `--json`, errors go to stdout as:
- **CLI-040** (`03-cli-conventions.md`, M1, R5): `p1x version` prints the CLI version and, when reachable, the p1xd version and API version.
- **CLI-041** (`03-cli-conventions.md`, M1, R5): The CLI MUST work with a p1xd of the same major version; for a newer minor p1xd, unknown fields are ignored; for an older one, features it lacks are reported as "needs `p1x upgrade --remote`".
- **CLI-050** (`03-cli-conventions.md`, M1, R5): No telemetry. The CLI only talks to the remotes the user configured, the Git host API the user chose, and (for `upgrade`) GitHub Releases.
