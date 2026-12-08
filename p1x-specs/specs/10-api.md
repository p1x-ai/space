# 10 — p1xd API

The full contract is [`api/p1xd.openapi.yaml`](../api/p1xd.openapi.yaml) (OpenAPI 3.1, validated).
This page explains the rules around it.

## 1. Transport and auth

| Item | Value |
|---|---|
| Base URL | `https://10.8.0.1:7070` — through the VPN only |
| TLS | self-signed certificate created at install; the CLI pins its SHA-256 fingerprint (DMN-011) |
| Auth | `Authorization: Bearer <token>`; one token per enrolled device, revoked with the device |
| Format | JSON (UTF-8); times in RFC 3339 UTC |
| Versioning | path prefix `/v1`; additive changes within a major version (API-001) |

- **API-001** Within `/v1`, fields and endpoints MAY be added, never removed or changed in meaning.
  Clients MUST ignore unknown fields.
- **API-002** `GET /v1/health` returns `api_version`; the CLI uses it for CLI-041.

## 2. Endpoints

| Method | Path | Purpose | CLI |
|---|---|---|---|
| GET | `/v1/health` | version, resources, firewall profile | `doctor`, `version` |
| GET | `/v1/targets` | rows of `p1x connect` (microVMs + host) | `connect` |
| GET / POST | `/v1/devices` | list / enrol devices | `device list/add` |
| DELETE | `/v1/devices/{device}` | revoke a device | `device remove` |
| PUT | `/v1/secrets/openrouter` | set the model key | `install` |
| GET / PUT | `/v1/git` | Git settings | `remote git` |
| GET | `/v1/git/repos` | repositories for prompts | `create project` |
| GET / POST | `/v1/projects` | list / create | `project list`, `create project` |
| GET / DELETE | `/v1/projects/{project}` | show / delete | `project show/delete` |
| POST | `/v1/projects/{project}/roles` | add a role | `project add-role` |
| GET | `/v1/vms/{project}/{role}` | one microVM | |
| POST | `/v1/vms/{project}/{role}/start`, `/stop` | start / stop | `vm start/stop`, `connect` |
| GET | `/v1/vms/{project}/{role}/diff` | branch diff summary | `connect` key `d` |
| GET | `/v1/vms/{project}/{role}/llm-calls` | latest model calls (metadata) | `connect` key `l` |
| GET / PATCH | `/v1/models?scope=default\|<project>\|<project>/<role>` | effective model config; change one scope | `models`, `models set/preset` |
| POST | `/v1/models/test?scope=` | one test call per assistant | `models test` |
| GET | `/v1/models/stats?scope=&since=` | usage by assistant | `models stats` |
| GET / POST | `/v1/vms/{project}/{role}/tasks` | list / run a task through the pipeline | `task list/run` |
| GET / DELETE | `/v1/vms/{project}/{role}/tasks/{task}` | task details / abort | `task show/abort` |
| GET | `/v1/operations/{id}` | operation state | |
| GET | `/v1/events?op=&since=` | progress (server-sent events) | all long commands |

MCP traffic does **not** go through this API: it goes through the gateway (HAProxy, `:8080`) to the
microVM's MCP server ([09 §5](09-microvm.md#5-mcp-server)).

## 3. Errors

```json
{ "error": { "code": 6, "kind": "project_exists", "message": "project crm already exists",
             "hint": "p1x project show crm" } }
```

| HTTP | `code` (CLI exit) | When |
|---|---|---|
| 400 / 422 | 2 | invalid input (name rules, unknown role, bad key) |
| 401 / 403 | 4 | missing or revoked token |
| 404 | 2 | unknown project, role, device |
| 409 | 6 | exists, address in use, operation already running |
| 424 | 4 | provider rejected a credential (scope, repository access) |
| 503 | 5 | server not suitable for the request (no RAM left, KVM gone) |
| 500 | 1 | unexpected |

## 4. Operations and events

1. `POST /v1/projects` → `202 {"id":"op_7f3…","kind":"create_project","target":"crm","state":"queued"}`
2. `GET /v1/events?op=op_7f3…` → stream:

```
event: progress
data: {"op":"op_7f3…","seq":4,"at":"2026-12-08T10:12:03Z","level":"ok","target":"crm/api","message":"vm-project-crm-api 10.9.1.12 ready"}
```

3. The stream ends with an event whose `message` is `done` or `failed`; `GET /v1/operations/{id}`
   gives the final state. With `since=<seq>`, a reconnecting client receives only what it missed.
