# 08 — p1xd (server daemon)

p1xd is the `p1x` binary running as `p1x daemon` on the server. The CLI never changes the server
directly once it is installed: it asks p1xd.

## 1. Responsibilities

1. Run the API for the CLI ([10](10-api.md)) on `10.8.0.1:7070`, VPN only.
2. Create, start, stop and delete microVMs and namespaces (Firecracker through the jailer).
3. Keep secrets (OpenRouter key, Git credentials, deploy keys) and hand each microVM only its own, through MMDS.
4. Keep DNS (dnsmasq) and MCP routes (HAProxy) in step with the projects.
5. Track activity (last used, last task) for `p1x connect`.
6. Stop idle microVMs.
7. Manage enrolled devices (WireGuard peers) and the firewall, through `p1x-firewall`.
8. Open pull requests on behalf of microVMs (push policy `pr`).

## 2. Process

| Item | Value |
|---|---|
| Unit | `p1xd.service`, `ExecStart=/usr/local/bin/p1x daemon`, `Restart=always` |
| User | root (needs KVM, tap devices, iptables). Each microVM runs as its own unprivileged uid under the jailer. |
| Listen | `10.8.0.1:7070` only (DMN-001); TLS with a self-signed certificate created at install |
| Config | `/etc/p1x/p1xd.toml` (§6) and `/etc/p1x/network.env` ([02](02-secure-space.md)) |
| State | `/var/lib/p1x/state.db` (SQLite, WAL mode) |
| Logs | journald (`journalctl -u p1xd`), JSON lines |

- **DMN-001** p1xd MUST bind to the VPN address only, never to `0.0.0.0`, even though the firewall would block it.
- **DMN-002** p1xd MUST start after `wg-quick@p1x0`; if the address is missing it retries every 2 s.
- **DMN-003** On start, p1xd reconciles: microVMs marked `running` whose Firecracker process is gone are
  restarted; DNS and HAProxy files are regenerated from the database.

## 3. Authentication

- **DMN-010** Every request needs `Authorization: Bearer <token>`. Tokens are 32 random bytes,
  stored hashed (SHA-256) in the database, one per enrolled device, revoked with the device.
- **DMN-011** The CLI pins the certificate's SHA-256 fingerprint received over SSH at install (INS-011).
- **DMN-012** Rate limit: 20 requests/s per token; 10 failed authentications/min per source → 5 min block.

## 4. Storage

```sql
CREATE TABLE devices   (name TEXT PRIMARY KEY, vpn_ip TEXT UNIQUE, wg_pubkey TEXT UNIQUE,
                        token_sha256 TEXT, created_at TEXT, last_handshake TEXT);
CREATE TABLE projects  (name TEXT PRIMARY KEY, subnet_index INTEGER UNIQUE, created_at TEXT,
                        model_plan TEXT, model_build TEXT, state TEXT);
CREATE TABLE vms       (project TEXT REFERENCES projects(name), role TEXT, ip TEXT UNIQUE,
                        size TEXT, vcpu INTEGER, mem_mib INTEGER, disk_gib INTEGER,
                        repo TEXT, repo_path TEXT, deploy_key_id TEXT, uid INTEGER UNIQUE,
                        state TEXT, ssh_host_key TEXT, created_at TEXT,
                        PRIMARY KEY (project, role));
CREATE TABLE activity  (project TEXT, role TEXT, last_used TEXT, last_used_source TEXT,
                        last_task_title TEXT, last_task_branch TEXT, last_task_at TEXT,
                        updated_at TEXT, PRIMARY KEY (project, role));
CREATE TABLE operations(id TEXT PRIMARY KEY, kind TEXT, target TEXT, state TEXT,
                        started_at TEXT, finished_at TEXT, error TEXT);
CREATE TABLE events    (op_id TEXT, seq INTEGER, at TEXT, level TEXT, message TEXT,
                        PRIMARY KEY (op_id, seq));
CREATE TABLE settings  (key TEXT PRIMARY KEY, value TEXT);
```

Secrets are not in the database: `/var/lib/p1x/secrets/<name>.enc` (AES-256-GCM; key
`/var/lib/p1x/secrets/master.key`, 0600, created at install).

## 5. Operations

Long actions (create project, start microVM, upgrade) are **operations**:

- **DMN-020** `POST` returns `202` with an operation id at once; progress is published as events
  (`GET /v1/events?op=<id>`, server-sent events) and stored, so a CLI can re-attach.
- **DMN-021** One operation per target at a time; a second gets `409` (CLI exit 6).
- **DMN-022** Operations are resumable: on p1xd restart, running operations are rolled back
  (create) or retried (start/stop).

## 6. Settings (`/etc/p1x/p1xd.toml`)

```toml
idle_stop_minutes     = 60            # 0 = never
activity_poll_seconds = 60
max_committed_ram     = "1.5x"        # of host RAM
default_size          = "medium"
models_file           = "/etc/p1x/models.toml"   # tiers, assistants, routing, budgets (see 14)
vm_egress_tcp         = "22,80,443"   # mirrored to network.env
log_retention_days    = 30            # LLM logs inside microVMs
```

## 7. Activity tracking

Every `activity_poll_seconds`, for each **running** microVM, p1xd collects:

| Field | How |
|---|---|
| terminal activity | `tmux list-clients -F '#{client_activity}'` over SSH (host key pinned) |
| model activity | time of the newest file in `~/llm-logs/raw/` |
| MCP activity | HAProxy log, last request on the microVM's route |
| last task | OpenCode server API in the microVM: most recent session (title, time); branch from the session's working tree |
| fallback task | `git log -1 --format='%s|%cI' --branches='agent/*'` |

- **DMN-030** LAST USED = max(terminal, model, MCP). Stopped microVMs keep their last values.
- **DMN-031** Collection MUST time out per microVM (5 s) and never block the API.
- **DMN-032** The OpenCode server API used for sessions MUST be checked against the installed OpenCode
  version at image build time (contract test); if unavailable, only the Git fallback is used.

## 8. Idle stop

- **DMN-040** A microVM with LAST USED older than `idle_stop_minutes` and no running OpenCode session
  is stopped cleanly (guest shutdown, 30 s, then Firecracker stop).
- **DMN-041** Stopping never deletes data; start restores the same disk.

## 9. Secrets to microVMs (MMDS)

At each boot, p1xd fills Firecracker's metadata service (MMDS, version 2, token required) for that
microVM with:

```json
{ "p1x": {
    "name": "vm-project-crm-api", "project": "crm", "role": "api",
    "ip": "10.9.1.12/24", "gateway": "10.9.1.1", "dns": "10.9.1.1",
    "ssh_authorized_keys": ["ssh-ed25519 … laptop"],
    "git": { "repo": "git@github.com:acme/crm-api.git", "deploy_key": "-----BEGIN OPENSSH PRIVATE KEY-----…",
             "identity": "p1x-agent <agent@p1x.internal>", "prefix": "agent/", "protected": ["main","master"] },
    "assistants": { "planner": {"model": "<frontier-slug>", "temperature": 0.2, "max_output_tokens": 8000},
                    "builder": {"model": "<fast-slug>", "routing": {"provider_order": ["Cerebras"], "allow_fallbacks": false}},
                    "...": "one entry per assistant: effective config of 14 §8" },
    "budgets": { "task_usd": 5, "vm_day_usd": 20 },
    "openrouter_key": "sk-or-…",
    "opencode_password": "…", "mcp_token": "…" } }
```

- **DMN-050** A microVM's MMDS contains only that microVM's data.
- **DMN-051** The guest init reads MMDS once at boot, writes secrets to `tmpfs` only, then blocks
  further MMDS access with a guest firewall rule (a compromised process later can't re-read it).
- **DMN-052** The OpenRouter key given to microVMs SHOULD be a per-project key with a spending limit,
  created by p1xd through OpenRouter's key management API when the user's key allows it; otherwise the
  user's key is used and `p1x doctor` warns.

## 10. Pull requests

**DMN-060** With push policy `pr`, p1xd watches `agent/*` branches pushed by microVMs (provider webhook
is not used: polling every 60 s through the provider API), and opens a pull request with the session
title as its title and the session summary as its body. One pull request per branch.
