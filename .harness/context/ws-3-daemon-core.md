# Context Pack: `ws/3-daemon-core`

Owning requirements: **11**

## Fixed Values (from `internal/spec`)
- VPN: `10.8.0.0/24` (`p1x0`, server `10.8.0.1`, UDP `51820`)
- VMs: `10.9.n.0/24` on per-project bridge `br-p1x-<n>` (gw `.1`, `front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+)
- API: `https://10.8.0.1:7070` (TLS pinned, SHA-256 bearer) · MCP proxy: `http://10.8.0.1:8080/project-<name>/<role>/mcp`
- Guest: OpenCode `:4096` · MCP `:3000` · LLM proxy `127.0.0.1:8787/as/<assistant>/api/v1`
- CLI naming update: `p1x teleport` (alias `connect`) opens `<project-name>/<role>` list

## Requirements

- **DMN-001** (`08-p1xd-daemon.md`, M1, R1): p1xd MUST bind to the VPN address only, never to `0.0.0.0`, even though the firewall would block it.
- **DMN-002** (`08-p1xd-daemon.md`, M1, R2): p1xd MUST start after `wg-quick@p1x0`; if the address is missing it retries every 2 s.
- **DMN-003** (`08-p1xd-daemon.md`, M1, R2): On start, p1xd reconciles: microVMs marked `running` whose Firecracker process is gone are restarted; DNS and HAProxy files are regenerated from the database.
- **DMN-010** (`08-p1xd-daemon.md`, M1, R1): Every request needs `Authorization: Bearer <token>`. Tokens are 32 random bytes, stored hashed (SHA-256) in the database, one per enrolled device, revoked with the device.
- **DMN-011** (`08-p1xd-daemon.md`, M1, R1): The CLI pins the certificate's SHA-256 fingerprint received over SSH at install (INS-011).
- **DMN-012** (`08-p1xd-daemon.md`, M1, R1): Rate limit: 20 requests/s per token; 10 failed authentications/min per source → 5 min block.
- **DMN-020** (`08-p1xd-daemon.md`, M1, R2): `POST` returns `202` with an operation id at once; progress is published as events (`GET /v1/events?op=<id>`, server-sent events) and stored, so a CLI can re-attach.
- **DMN-021** (`08-p1xd-daemon.md`, M1, R2): One operation per target at a time; a second gets `409` (CLI exit 6).
- **DMN-022** (`08-p1xd-daemon.md`, M1, R2): Operations are resumable: on p1xd restart, running operations are rolled back (create) or retried (start/stop).
- **API-001** (`10-api.md`, M1, R4): Within `/v1`, fields and endpoints MAY be added, never removed or changed in meaning. Clients MUST ignore unknown fields.
- **API-002** (`10-api.md`, M1, R4): `GET /v1/health` returns `api_version`; the CLI uses it for CLI-041.
