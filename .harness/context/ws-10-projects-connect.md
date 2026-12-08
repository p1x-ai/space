# Context Pack: `ws/10-projects-connect`

Owning requirements: **24**

## Fixed Values (from `internal/spec`)
- VPN: `10.8.0.0/24` (`p1x0`, server `10.8.0.1`, UDP `51820`)
- VMs: `10.9.n.0/24` on per-project bridge `br-p1x-<n>` (gw `.1`, `front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+)
- API: `https://10.8.0.1:7070` (TLS pinned, SHA-256 bearer) · MCP proxy: `http://10.8.0.1:8080/project-<name>/<role>/mcp`
- Guest: OpenCode `:4096` · MCP `:3000` · LLM proxy `127.0.0.1:8787/as/<assistant>/api/v1`
- CLI naming update: `p1x teleport` (alias `connect`) opens `<project-name>/<role>` list

## Requirements

- **PRJ-001** (`06-create-project.md`, M2, R2): Invalid names or roles: exit 2, the message gives the rule. Existing project: exit 6.
- **PRJ-002** (`06-create-project.md`, M2, R2): Fixed roles keep their address even when others are absent (`--with=api` → api is `.12`).
- **PRJ-003** (`06-create-project.md`, M2, R2): Disks are sparse and guest RAM is only used when touched. p1xd MUST refuse a create that would exceed `max_committed_ram` (default 1.5 × host RAM) and say which sizes to lower.
- **PRJ-010** (`06-create-project.md`, M2, R2): For each role without `--repo`, `--monorepo` or `--new-repo`, on a TTY, p1x prompts:
- **PRJ-011** (`06-create-project.md`, M2, R2): `--monorepo`: every role clones the same repository; `--path <role>=<dir>` sets the directory OpenCode works in. One deploy key per microVM still applies.
- **PRJ-012** (`06-create-project.md`, M2, R2): `--new-repo`: p1xd creates a private, empty repository named `<name>-<role>`.
- **PRJ-013** (`06-create-project.md`, M2, R2): Without a TTY, every role MUST have a repository flag, or the command exits 2 listing the missing roles.
- **PRJ-020** (`06-create-project.md`, M2, R2): All microVMs of a project are created in parallel.
- **PRJ-021** (`06-create-project.md`, M2, R2): On failure, everything created for this project is removed (microVMs, deploy keys, new repositories, DNS, routes, subnet) unless `--keep-on-error`. The error names the failing role and why.
- **PRJ-022** (`06-create-project.md`, M2, R2): The operation continues if the CLI disconnects: `p1x project show crm` shows progress, and the CLI can re-attach to `/v1/events`.
- **CON-001** (`07-connect.md`, M3, R2): microVMs are sorted by LAST USED, most recent first. The `host` row is always last, separated, and drawn in a warning colour.
- **CON-002** (`07-connect.md`, M3, R2): The list opens in < 1 s: it reads p1xd's activity cache ([08](08-p1xd-daemon.md)), refreshed every 60 s. `r` asks p1xd for a fresh read.
- **CON-003** (`07-connect.md`, M3, R2): Typing filters by target, task or branch (fuzzy, case-insensitive). The host row matches `host`.
- **CON-004** (`07-connect.md`, M3, R2): `--list --json` prints an array of target objects ([10](10-api.md) `Target`) and exits.
- **CON-010** (`07-connect.md`, M2, R3): Reconnecting to a running microVM restores the same tmux session.
- **CON-011** (`07-connect.md`, M2, R3): If mosh can't start within 10 s (UDP blocked on the user's network), fall back to `ssh -t` and say so once.
- **CON-012** (`07-connect.md`, M2, R3): SSH uses the user's own key, enrolled in each microVM at creation (`dev` user), and the host key recorded by p1xd at boot (no trust-on-first-use prompt).
- **CON-040** (`07-connect.md`, M3, R2): p1xd stops a microVM after `idle_stop_minutes` (default 60) without activity (LAST USED), unless a task is running. `0` disables.
- **CON-041** (`07-connect.md`, M3, R2): Its disk is kept; any connection (terminal, MCP, shell) starts it again.
- **DMN-030** (`08-p1xd-daemon.md`, M3, R2): LAST USED = max(terminal, model, MCP). Stopped microVMs keep their last values.
- **DMN-031** (`08-p1xd-daemon.md`, M3, R2): Collection MUST time out per microVM (5 s) and never block the API.
- **DMN-032** (`08-p1xd-daemon.md`, M3, R2): The OpenCode server API used for sessions MUST be checked against the installed OpenCode version at image build time (contract test); if unavailable, only the Git fallback is used.
- **DMN-040** (`08-p1xd-daemon.md`, M3, R2): A microVM with LAST USED older than `idle_stop_minutes` and no running OpenCode session is stopped cleanly (guest shutdown, 30 s, then Firecracker stop).
- **DMN-041** (`08-p1xd-daemon.md`, M3, R2): Stopping never deletes data; start restores the same disk.
