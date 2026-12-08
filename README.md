<p align="center">
  <img src="docs/assets/project-illustration.png" alt="p1x — Project Illustration" width="100%" />
</p>

# p1x

`p1x` is a single-binary CLI, server daemon (`p1xd`), and guest runtime that gives a developer a **private, secure space** on their own Linux server, where AI coding agents work on projects inside isolated Firecracker microVMs.

```bash
brew install p1x-ai/tap/p1x                      # or npm, npx, git clone
p1x install --remote --ssh debian@203.0.113.10   # server + WireGuard VPN + locked firewall
p1x remote git                                   # least-privilege Git access (deploy keys)
p1x create project crm --with=front,api,agent \
  --template front=node-typescript \
  --template api=go \
  --template agent=python                        # one jailed microVM per role + LSP template
p1x teleport                                     # pick <project-name>/<role> (terminal, MCP, host)
```

<p align="center">
  <img src="docs/assets/p1x-cli-demo.gif" alt="p1x CLI terminal demo — install, create project, teleport, and task pipeline" width="100%" />
</p>

> **Repository status:** Skeleton & specification phase. No production implementation has been written yet. See [`specs/costing-and-delivery/`](specs/costing-and-delivery/README.md) and open [`p1x-review.html`](p1x-review.html) to inspect the 4-wave build plan, tasks, and calibrated cost model.

---

## Architecture Overview

### End-to-End Network & Proxy Topology

<p align="center">
  <img src="docs/assets/p1x-network-topology.png" alt="p1x — End-to-End Network & Proxy Architecture (User Device, Internet/WireGuard, Remote Host, Bridges, OpenRouter & Git)" width="100%" />
</p>

### Inside a Jailed Firecracker MicroVM & LLM Proxy

<p align="center">
  <img src="docs/assets/p1x-virtualization-proxy.png" alt="p1x — Firecracker KVM Virtualization Cutaway, 3-Drive Storage & LLM Proxy Logging" width="100%" />
</p>

### Install, API & `p1x teleport` Workflow

<p align="center">
  <img src="docs/assets/p1x-architecture-teleport.png" alt="p1x — Install, API & Teleport Flow" width="100%" />
</p>

- **One source tree, three runtime roles** (`ARC-001`):
  - **Laptop CLI (`p1x`)** — macOS (Mach-O) / Linux (ELF): interactive commands, local WireGuard setup, pinned TLS client, OS keychain, `p1x mcp` stdio bridge.
  - **Server daemon (`p1x daemon` / `p1xd`)** — Linux static ELF (`CGO_ENABLED=0`): VPN-only TLS API (`10.8.0.1:7070`), SQLite WAL operations & SSE events, Firecracker/jailer orchestration, per-project bridges, DNS hosts, and MCP reverse proxy (`10.8.0.1:8080`).
  - **Guest runtime (`p1x guest-init` + `p1x guestd`)** — Linux static ELF inside each microVM: tiny root init reads MMDS once, writes secrets to `tmpfs`, blocks `169.254.169.254`, and serves narrow `vsock` lifecycle RPC; unprivileged `dev`-owned `guestd` runs MCP (`:3000`), OpenRouter/Cerebras LLM proxy (`127.0.0.1:8787`), budgets, logs, and the multi-assistant task pipeline.
- **Security model (private by default):**
  - Only **UDP `51820`** (WireGuard) is publicly reachable after `p1x install`.
  - Every firewall change arms an automatic **180 s rollback timer** before mutating rules and persists only after confirmation from a **new connection**.
  - **Per-project bridges** (`br-p1x-<n>`) isolate projects at L2 as well as L3; each microVM runs under the Firecracker **jailer** with a unique UID/GID, cgroup caps, and seccomp.
  - **3-drive microVM storage:** read-only shared base OS (`/dev/vda`), read-only shared language/LSP template (`/dev/vdb` at `/opt/p1x-tools`), and per-VM read-write sparse data disk (`/dev/vdc` for `/srv`, `/home/dev`, SSH host keys).
  - Secrets never live in VM images or disk copies; microVMs receive only their own credentials at boot via MMDS v2 into `tmpfs`.

### Fixed Network & Naming Conventions

| Item | Value |
|---|---|
| VPN network | `10.8.0.0/24` — server `10.8.0.1`, devices `10.8.0.2`–`.254` |
| WireGuard | interface `p1x0`, UDP `51820` |
| microVM network | `10.9.0.0/16` — namespace *n* is `10.9.n.0/24`, gateway `10.9.n.1` on `br-p1x-<n>` |
| Role addresses | `front` `.11`, `api` `.12`, `agent` `.13`, custom roles `.14`+ |
| p1xd API | `https://10.8.0.1:7070` (pinned TLS cert, SHA-256 bearer token) |
| MCP gateway | `http://10.8.0.1:8080/project-<name>/<role>/mcp` |
| Naming | namespace `project-<name>`, microVM `vm-project-<name>-<role>`, short `<name>/<role>`, DNS `<role>.project-<name>.internal` |

---

## Repository Layout

```text
.
├── cmd/p1x/                     # Single Go binary entrypoint (CLI, daemon, guest-init, guestd)
├── internal/
│   ├── spec/                    # Shared fixed constants, naming rules, exit codes
│   ├── model/                   # Core domain structs (Device, Project, VM, Template, Task, Op)
│   ├── ports/                   # External boundary interfaces (SSH, Firecracker, Net, Git, OpenCode, Keychain)
│   ├── fakes/                   # Deterministic in-memory fakes for fast unit/integration tests
│   ├── secure/                  # Canonical Go firewall renderer, crash-safe rollback, WireGuard, SSH hardening
│   ├── cli/                     # Command tree, output/JSON, 0600 store/keychain, install, connect, doctor, upgrade
│   ├── daemon/                  # p1xd TLS/auth, SQLite WAL, ops/SSE, MCP proxy, DNS, Git providers, projects, activity
│   ├── vm/                      # Firecracker/jailer, per-project bridges, 3-drive storage, MMDS, VM templates
│   └── guest/                   # Root guest-init (vsock) + unprivileged guestd (llmproxy, mcp, config, pipeline)
├── api/                         # p1xd.openapi.yaml (source of truth) + oapi-codegen config & generated stubs
├── assets/                      # Embedded scripts, systemd units, template manifests, assistant prompts, image recipes
├── npm/p1x/                     # npm launcher package (no postinstall downloads)
├── docs/                        # Design decisions (Q1–Q10 + architecture wins) & human acceptance runbooks
├── specs/costing-and-delivery/  # Optimized 11-workstream 4-wave delivery plan, OpenRouter costing JSON/CSV/README
├── p1x-specs/                   # Original product specifications & M0 reference scripts (READ-ONLY)
├── p1x-review.html              # Interactive OpenCode-terminal-styled plan & cost review workbench
├── master-prompt.md             # Multi-agent orchestration workflow specification
├── Makefile                     # build, test, lint, generate, install (~/.local/bin)
└── .goreleaser.yaml             # Reproducible cross-platform release skeleton
```

---

## Specifications & Delivery Plan

- **Product specifications (read-only):** [`p1x-specs/README.md`](p1x-specs/README.md) — 162 requirement IDs across 12 families (`SEC`, `LLM`, `CON`, `DMN`, `VM`, `CLI`, `GIT`, `PRJ`, `PKG`, `INS`, `ARC`, `API`).
- **API contract:** [`api/p1xd.openapi.yaml`](api/p1xd.openapi.yaml) (OpenAPI 3.1).
- **Architecture decisions & open questions:** [`docs/decisions.md`](docs/decisions.md).
- **Delivery schedule & costing:** [`specs/costing-and-delivery/README.md`](specs/costing-and-delivery/README.md)
  - 11 cohesive workstreams across 4 saturated parallel waves (≤4 concurrent streams)
  - 150–220 focused agent-hours (~2–4 days automated gates with LSP/linters)
  - Calibrated OpenRouter midpoint cost: **$37.38** (band `$26.17–$52.34`) across 5 independent model families
- **Interactive workbench:** Open [`p1x-review.html`](p1x-review.html) locally in a browser (offline-capable).

---

## Development Setup

### Required Host Toolchain & LSPs

| Tier | Tools |
|---|---|
| **Tier 1 (Essential)** | `go` (1.24+), `gopls` (Go LSP), `staticcheck`, `shellcheck`, `oapi-codegen`, `@redocly/cli` |
| **Tier 2 (High ROI)** | `golangci-lint`, `bash-language-server`, `yaml-language-server`, `gitleaks`, `govulncheck`, `shfmt` |

### Common Targets

```bash
make generate   # Validate api/p1xd.openapi.yaml and generate Go stubs into api/gen/
make build      # Static build (CGO_ENABLED=0, -trimpath) -> ./bin/p1x
make test       # Run unit & race tests (go test -race ./...)
make lint       # Run go vet, staticcheck, shellcheck, and gitleaks
make install    # Install ./bin/p1x to ~/.local/bin/p1x
```

### Safety Rules
- `p1x-specs/` is **read-only**; record spec conflicts and amendments in `docs/decisions.md`.
- Never run install, WireGuard, or iptables commands against a real server or host network during automated runs—use fakes and reviewed human-run procedures in `docs/acceptance/`.
- Never commit API keys, private keys, or real tokens.
