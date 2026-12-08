# 07 — `p1x connect`

Lists what the user can connect to, and connects. There are **three kinds of connection**:

| Kind | To | Used for | Key in the list | Direct form |
|---|---|---|---|---|
| **Terminal** | a microVM's OpenCode | working with the agent in a terminal | `Enter` | `p1x connect crm/api` |
| **MCP** | a microVM's OpenCode instance | driving the agent from a local AI tool (OpenCode, Claude Code, Cursor, Claude Desktop…) | `m` | `p1x connect crm/api --mcp` |
| **Host** | the server itself | administration (logs, updates, disk) | `Enter` on the `host` row | `p1x connect --host` |

## 1. Synopsis

```
p1x connect                          # interactive list
p1x connect <name>/<role>            # terminal into one microVM
p1x connect <name>/<role> --mcp [--client opencode|claude-code|cursor|claude-desktop|print]
p1x connect <name>/<role> --shell    # plain shell in the microVM, no OpenCode
p1x connect --host [--shell]         # the server (admin)
p1x connect ... --ssh                # ssh instead of mosh
p1x connect --list --json            # the list, for scripts
```

## 2. The list

```
$ p1x connect
 p1x · remote prod (203.0.113.10)                              filter: _
 ---------------------------------------------------------------------------------------
   TARGET           STATE     LAST USED    LAST TASK                       BRANCH
 > crm/api          running   4 min ago    Add rate limiter to /leads      agent/rate-limit
   crm/front        running   2 h ago      Fix pagination on contacts      agent/contacts-page
   crm/agent        stopped   yesterday    Draft follow-up email agent     agent/follow-up
   prospection/api  stopped   3 days ago   Import LinkedIn CSV             agent/csv-import
 ---------------------------------------------------------------------------------------
   host             admin     12 days ago  (server: 6/12 microVMs running, 41% RAM)
 ---------------------------------------------------------------------------------------
 enter terminal   m MCP   s shell   d diff   l logs   r refresh   ? help   q quit
```

| Column | Meaning | Source |
|---|---|---|
| TARGET | `<name>/<role>`, or `host` | p1xd |
| STATE | `running`, `stopped`, `starting`, `stopping`, `error`; `admin` for the host row | p1xd |
| LAST USED | most recent of: a terminal attached in tmux, a model call seen by the LLM proxy, an MCP request on the gateway | p1xd activity cache |
| LAST TASK | title of the most recent task (written by the small model), with `⚠ needs you` when a task stopped in `needs_human`; if none, subject of the last commit on an `agent/*` branch | p1xd activity cache |
| BRANCH | branch of that session or commit | p1xd activity cache |

- **CON-001** microVMs are sorted by LAST USED, most recent first. The `host` row is always last,
  separated, and drawn in a warning colour.
- **CON-002** The list opens in < 1 s: it reads p1xd's activity cache ([08](08-p1xd-daemon.md)), refreshed
  every 60 s. `r` asks p1xd for a fresh read.
- **CON-003** Typing filters by target, task or branch (fuzzy, case-insensitive). The host row matches `host`.
- **CON-004** `--list --json` prints an array of target objects ([10](10-api.md) `Target`) and exits.

### Keys

| Key | On a microVM | On `host` |
|---|---|---|
| `Enter` | terminal (§3) | SSH/mosh to the host (§5) |
| `m` | MCP (§4) | — |
| `s` | plain shell | plain shell (same as Enter) |
| `d` | `git diff --stat` of the current branch against the default branch | — |
| `l` | last 20 LLM calls (time, model, provider, tokens) | p1xd log tail |
| `x` | stop the microVM (confirm) | — |
| `r` / `?` / `q` / `Esc` | refresh / help / quit / quit | same |

## 3. Terminal connection

1. If the microVM is stopped: `POST /v1/vms/{project}/{role}/start`, spinner `starting crm/api`, wait until ready.
2. Run `mosh dev@10.9.1.12 -- tmux new -A -s p1x` with OpenCode's terminal UI attached to the microVM's
   OpenCode server (`opencode attach http://localhost:4096`).
3. When the user detaches (tmux `Ctrl-b d`) or quits OpenCode, return to the list (or exit, in the direct form).

- **CON-010** Reconnecting to a running microVM restores the same tmux session.
- **CON-011** If mosh can't start within 10 s (UDP blocked on the user's network), fall back to `ssh -t`
  and say so once.
- **CON-012** SSH uses the user's own key, enrolled in each microVM at creation (`dev` user), and the
  host key recorded by p1xd at boot (no trust-on-first-use prompt).

## 4. MCP connection

Connects a **local** AI tool to the **OpenCode instance** in a microVM, so the local tool can hand
tasks to the remote agent and read the remote code.

### 4.1 How it works

```mermaid
flowchart LR
  T["Local AI tool<br/>(MCP client)"] -- "stdio" --> B["p1x mcp crm/api<br/>(local bridge)"]
  B -- "Streamable HTTP over VPN<br/>bearer token from keychain" --> H["HAProxy 10.8.0.1:8080<br/>/project-crm/api/mcp"]
  H --> M["p1x mcp server in the microVM :3000"]
  M -- "HTTP localhost:4096" --> O["OpenCode server"]
  M -- "read-only" --> R["/srv/code (Git repo)"]
```

- **CON-020** The local tool runs `p1x mcp <name>/<role>` as a **stdio** MCP server. The bridge forwards to
  the gateway over the VPN, adding the token from the keychain. The token is **never written** into
  the local tool's configuration.
- **CON-021** If the microVM is stopped, the bridge starts it on the first request (and says so in the
  MCP `initialize` instructions).
- **CON-022** If the VPN is down, the bridge returns an MCP error with the hint `p1x vpn up`.

### 4.2 Tools exposed (by the MCP server in the microVM, [09 §5](09-microvm.md#5-mcp-server))

| Tool | Does |
|---|---|
| `run_task(prompt, pipeline?, branch?)` | starts a task through the assistants pipeline ([14 §3](14-assistants-models.md#3-the-pipeline), default `full`) on a new `agent/*` branch; returns a task id |
| `task_status(task_id)` | state (`running`, `done`, `needs_human`, `failed`), current step and assistant, review verdicts, files changed, cost |
| `list_tasks(limit?)` | recent tasks: title, state, branch, cost, time |
| `abort_task(task_id)` | stops a running task (commits so far are kept) |
| `ask(question)` | answered by the explorer assistant (read-only, `small` tier) |
| `diff(base?)` | `git diff` of the current or given branch against the default branch |
| `read_file(path)`, `list_files(path)`, `search(query)` | read-only access to the repository |

### 4.3 Setting up the client (`m` in the list, or `--mcp`)

p1x adds one entry to the chosen client's configuration, after showing the change and asking:

| `--client` | File changed | Entry |
|---|---|---|
| `opencode` | `~/.config/opencode/opencode.json` | `"mcp": { "p1x-crm-api": { "type": "local", "command": ["p1x", "mcp", "crm/api"] } }` |
| `claude-code` | runs `claude mcp add p1x-crm-api -- p1x mcp crm/api` | |
| `cursor` | `~/.cursor/mcp.json` | `"mcpServers": { "p1x-crm-api": { "command": "p1x", "args": ["mcp", "crm/api"] } }` |
| `claude-desktop` | Claude Desktop's `claude_desktop_config.json` | same shape as Cursor |
| `print` (default when unsure) | none | prints the snippets above |

- **CON-023** p1x MUST back up a file before changing it (`<file>.p1x-bak`) and change only its own
  `p1x-<name>-<role>` key. It MUST NOT reformat the rest of the file beyond what its JSON writer requires.
- **CON-024** After setup, p1x runs a test: `initialize` + `tools/list` through the bridge, and prints
  `ok   MCP crm/api: 9 tools`.
- **CON-025** `p1x connect crm/api --mcp --remove` removes the entry.

The client's exact file locations and formats change between versions: the implementation MUST keep
them in one table, covered by tests, and fall back to `print` for unknown versions.

## 5. Host connection

The `host` row (or `p1x connect --host`) opens a shell on the server itself, through the VPN.

1. `mosh <ssh_user>@10.8.0.1 -- tmux new -A -s p1x-host` (or `ssh -t` with `--ssh`).
2. On connect, a one-line banner: remote name, p1x version, firewall profile, microVMs running, disk free.

- **CON-030** Host access uses the same account as install (`ssh_user`), with the same key, and is only
  reachable through the VPN once the server is `locked` (SEC-033).
- **CON-031** Because it is administrative, the first use of Enter on `host` in a session asks
  `Open an admin shell on the server? [y/N]`; `--host` on the command line skips the question.
- **CON-032** `~/.ssh/config` contains `Host p1x-<remote>` (written by install), so `ssh p1x-prod` and
  `mosh p1x-prod` work without p1x.

## 6. Idle microVMs

- **CON-040** p1xd stops a microVM after `idle_stop_minutes` (default 60) without activity (LAST USED),
  unless a task is running. `0` disables.
- **CON-041** Its disk is kept; any connection (terminal, MCP, shell) starts it again.

## 7. Performance and acceptance

| ID | Target / test |
|---|---|
| CON-P1 | List displayed < 1 s |
| CON-P2 | Terminal on a running microVM < 3 s; on a stopped one < 10 s |
| CON-T1 | After a task, the list shows it as LAST TASK and "just now" as LAST USED |
| CON-T2 | `p1x connect crm/api --mcp --client opencode`: local OpenCode lists the tools; `run_task` creates an `agent/*` branch in the microVM |
| CON-T3 | `grep -r <token> ~/.config/opencode ~/.cursor` finds nothing |
| CON-T4 | `p1x connect --host` opens a shell on the server through `10.8.0.1`; with the VPN down, exit 3 with `p1x vpn up` |
| CON-T5 | UDP blocked locally: terminal falls back to SSH within 10 s |
| CON-T6 | After 60 min idle, STATE is `stopped`; Enter starts it again with the same files and OpenCode session history (the tmux session itself is new: processes don't survive a stop) |
