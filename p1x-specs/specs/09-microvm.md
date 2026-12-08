# 09 — microVMs

## 1. Runtime

| Item | Value |
|---|---|
| Hypervisor | Firecracker (latest release at build time), on KVM |
| Isolation | Firecracker **jailer**: chroot under `/srv/jailer/firecracker/<vm>/`, dedicated uid/gid (from 100000 up), cgroup limits, seccomp filters |
| Unit | `p1x-vm@<vm>.service` started by p1xd |
| Network | tap `p1xt<project-index>-<role-index>` on `br-p1x`; guest IP from MMDS |
| Disk | one ext4 image per microVM, sparse; copied from the golden image with reflinks when possible |
| Kernel | Firecracker CI guest kernel, pinned per p1x release |

- **VM-001** Each microVM MUST run under the jailer with its own uid; no two microVMs share a uid.
- **VM-002** CPU and memory MUST be capped by the jailer's cgroup to the size's limits.

## 2. Golden image

Built by `p1x install` (and `p1x upgrade --remote`) from a recipe embedded in the binary:

| Layer | Content |
|---|---|
| OS | Ubuntu 24.04 minimal root filesystem |
| Access | openssh-server, mosh, tmux, locale `en_US.UTF-8` |
| Tools | git, curl, build-essential, Node.js LTS, Python 3, ripgrep |
| Agent | OpenCode (pinned version), LSP servers fetched on first use |
| p1x guest | the `p1x` binary, run as `p1x guest init`, `p1x guest mcp`, `p1x guest llmproxy` |
| Users | `dev` (works in `/srv/code`), no password; root without login |

- **VM-010** The image MUST contain no secrets, no SSH host keys and an empty `/etc/machine-id`.
- **VM-012** `dev` has no `sudo` by default (the agent runs as `dev`), so it can't undo the MMDS block or the guest firewall. `--allow-sudo` per project is an explicit opt-in (open question Q8).
- **VM-011** Each image has a version; `p1x upgrade --remote` builds a new one; existing microVMs move to
  it on their next stop/start only if the user runs `p1x vm upgrade <target>` (their disks hold work).

## 3. Boot

1. Firecracker starts; the kernel mounts the root disk.
2. `p1x guest init` (first systemd unit) reads MMDS ([08 §9](08-p1xd-daemon.md#9-secrets-to-microvms-mmds)):
   sets hostname, IP, route, DNS; creates machine-id and SSH host keys on first boot and reports the
   host key to p1xd; writes `dev`'s `authorized_keys`; writes secrets to `/run/p1x` (tmpfs, 0700 `dev`);
   blocks MMDS (`169.254.169.254`) for every process.
3. First boot only: configures Git (identity, deploy key, `pre-push` hook), clones the repository into
   `/srv/code`.
4. Starts the services (§4). Reports `ready` to p1xd.

**VM-020** Boot to `ready` (repository already cloned) MUST take < 5 s on the reference server.

## 4. Services inside

| Service | Listens | Purpose |
|---|---|---|
| sshd | :22 | terminal access (`dev`, keys from MMDS) |
| mosh-server | udp 60000–61000 | started per session by mosh |
| OpenCode server | :4096 (password from MMDS) | the agent; TUI attaches to it; MCP server drives it |
| `p1x guest mcp` | :3000 (token from MMDS) | MCP server (§5), reached through the gateway |
| `p1x guest llmproxy` | 127.0.0.1:8787 | LLM proxy (§6) |

OpenCode config (`/home/dev/.config/opencode/opencode.json`) is generated at boot from the effective
assistants configuration: planner, builder, reviewer, tester, explorer, debugger, documenter and the
small model, each with its model, permissions and its own proxy path. Full definition and rendered
example: [14 — Assistants and models](14-assistants-models.md#84-rendered-opencode-configuration-in-the-microvm).

**VM-030** OpenCode configuration keys MUST be verified against the pinned OpenCode version by a contract
test at image build (they have changed between versions).

## 5. MCP server

`p1x guest mcp` is the **MCP endpoint of the OpenCode instance**: it lets a local AI tool drive the
remote agent and read the code ([07 §4](07-connect.md#4-mcp-connection)).

| Item | Value |
|---|---|
| Transport | MCP Streamable HTTP, path `/mcp`, port 3000 |
| Auth | `Authorization: Bearer <mcp_token>`, checked by HAProxy and again by the server |
| Backend | OpenCode server API on `localhost:4096`; repository at `/srv/code` |

| Tool | Input | Output |
|---|---|---|
| `run_task` | `prompt`, `pipeline` (`full` default, `quick`, `plan`, `build`, `review`), `branch` (default `agent/<date>-<slug>`) | `task_id`, `branch` |
| `task_status` | `task_id` | `state` (running, done, needs_human, failed), step, assistant, verdicts, files changed, cost |
| `list_tasks` | `limit` (default 10) | sessions: id, title, state, branch, updated_at |
| `abort_task` | `task_id` | `aborted: true` |
| `ask` | `question` | answer from the explorer assistant (read-only) |
| `diff` | `base` (default: repository default branch) | unified diff (truncated at 200 KB, with a note) |
| `read_file` | `path` (inside `/srv/code`) | content (≤ 1 MB) |
| `list_files` | `path`, `depth` | entries |
| `search` | `query`, `path?` | matches (ripgrep), ≤ 200 |

- **VM-040** File tools MUST resolve paths inside `/srv/code` and refuse `..`, absolute paths and symlinks pointing outside.
- **VM-041** The MCP server has no tool to write files or run commands directly: changes go through
  `run_task`, so they are made by the agent, on a branch, and committed.
- **VM-042** Every MCP call is logged (time, tool, duration, caller device) for LAST USED and audit.

## 6. LLM proxy

`p1x guest llmproxy` forwards OpenCode's model calls to OpenRouter (streaming included), adds each
assistant's routing options (provider order, fallbacks, usage accounting, max tokens; [14 §6](14-assistants-models.md#6-routing-openrouter)),
enforces the daily budget, and logs every call for observation and evals. Each assistant calls its own
path, `http://127.0.0.1:8787/as/<assistant>/api/v1`.

| Output | Content |
|---|---|
| `~/llm-logs/raw/YYYY-MM-DD/HHMMSS.mmm-<id>.json` | one record per call: id, time, assistant, task_id, model, provider, status, latency_ms, cost_usd, request, answers[], usage |
| `~/llm-logs/datasets/<assistant>/YYYY-MM-DD.jsonl` | one line per successful chat call: `{"id","task_id","model","messages":[…, assistant]}` |

- **VM-050** Request headers (and so API keys) MUST NOT be logged.
- **VM-051** The proxy MUST remove `Accept-Encoding` upstream so logged bodies are plain text.
- **VM-052** Logs older than `log_retention_days` are deleted; `p1x logs pull` copies them to the laptop first.

## 7. Git

- **VM-060** `pre-push` hook refuses protected branches (GIT-020).
- **VM-061** Agents work on `agent/*` branches; OpenCode is configured to commit after each step.
- **VM-062** The deploy key lives in `/run/p1x` (tmpfs), used through `GIT_SSH_COMMAND` / `core.sshCommand`.

## 8. Network (from inside)

| Can reach | Cannot reach |
|---|---|
| other roles of the same project (same `/24`, same bridge) | other projects (SEC-041) |
| DNS on its gateway | p1xd, HAProxy, SSH on the host (SEC-040, P1X-IN-VM) |
| internet TCP 22/80/443 (Git, OpenRouter, packages) | VPN devices; other ports (SEC-042) |
