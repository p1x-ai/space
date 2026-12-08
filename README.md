<p align="center">
  <img src="docs/assets/project-illustration.png" alt="p1x — Private, secure microVM workspaces for AI coding agents" width="100%" />
</p>

<h1 align="center">p1x</h1>

<p align="center">
  <strong>Private, isolated microVM workspaces for AI coding agents on your own Linux server.</strong><br/>
  One WireGuard port open. One jailed Firecracker microVM per role. Instant <code>p1x teleport</code> back into any project.
</p>

<p align="center">
  <a href="#quickstart">Quickstart</a> ·
  <a href="#daily-workflow-p1x-teleport">Teleport</a> ·
  <a href="#security--architecture">Security &amp; Architecture</a> ·
  <a href="#virtualization">Virtualization</a> ·
  <a href="#llm-proxy--logging">LLM Proxy</a> ·
  <a href="#technical-reference">Technical Reference</a> ·
  <a href="#contributing--development">Contributing</a>
</p>

> **Status:** Architecture, specifications, and repository skeleton phase (pre-v0.1). No production binary is released yet.

---

## See It in Action

<p align="center">
  <img src="docs/assets/p1x-cli-demo.gif" alt="p1x CLI terminal demo — install, create project, teleport, and remote OpenCode via OpenRouter" width="100%" />
</p>

---

## Quickstart

Go from a fresh Debian/Ubuntu server (with KVM) to working AI coding agents in five commands:

```bash
brew install p1x-ai/tap/p1x                      # or npm i -g p1x / npx / git clone
p1x install --remote --ssh debian@203.0.113.10   # WireGuard VPN + locked firewall + p1xd
p1x remote git                                   # scoped per-repo deploy keys
p1x create project crm --with=front,api,agent \
  --template front=node-typescript \
  --template api=go \
  --template agent=python                        # isolated microVMs with preinstalled LSPs
p1x teleport                                     # pick <project-name>/<role> and drop right in
```

### What You Get

- **Private by default:** After install, the only public port on your server is WireGuard (`UDP 51820`). Public SSH is closed.
- **Impossible to lock yourself out:** Every firewall change arms an automatic **180 s rollback timer** before applying rules and persists only after confirmation from a **new connection**.
- **Real project & agent isolation:** Each project gets its own L2 bridge and subnet; each role runs in a jailed Firecracker microVM with read-only OS/tool drives and a scoped deploy key.
- **Language & LSP templates:** Pick `base`, `go`, `node-typescript`, `python`, or `rust` per role so compilers, linters, and LSP servers (`gopls`, `tsserver`, `pyright`) are ready on first boot.
- **Remote OpenRouter & Cerebras with full observability:** Model calls run remotely through an in-VM proxy with per-assistant routing, spend caps, zero API-key logging, and exportable eval datasets.

---

## Daily Workflow: `p1x teleport`

Running `p1x teleport` opens a fast fuzzy-searchable list of every deployed workspace in **`<project-name>/<role>`** format (sorted by last used), waking stopped VMs automatically in seconds:

| Mode | Shortcut / Command | What It Does |
|---|---|---|
| **Terminal** | `Enter` or `p1x teleport crm/api` | Drops into `mosh → tmux → OpenCode` inside the microVM (SSH host key pinned; automatic SSH fallback if UDP is blocked). |
| **MCP** | `m` or `p1x teleport crm/api --mcp` | Connects a local AI tool (OpenCode, Cursor, Claude Code) to the remote agent over a local stdio bridge (`p1x mcp crm/api`)—tokens stay in your OS keychain. |
| **Host** | `p1x teleport --host` | Opens an admin shell on the Linux server itself over the WireGuard tunnel. |

<details>
<summary><strong>View the 5-step install, API &amp; teleport workflow diagram</strong></summary>

<p align="center">
  <img src="docs/assets/p1x-architecture-teleport.png" alt="p1x — Install, API & Teleport Flow" width="100%" />
</p>

</details>

---

## Security & Architecture

Traffic flows strictly from enrolled devices over a split-tunnel WireGuard VPN (`p1x0`). Compromised agent code inside a microVM cannot reach your laptop, other projects, host services, or push directly to `main`/`master`.

<p align="center">
  <img src="docs/assets/p1x-network-topology.png" alt="p1x — End-to-End Network & Proxy Architecture" width="100%" />
</p>

---

## Virtualization

Each microVM runs under the Firecracker **jailer** (unique UID/GID, cgroups, seccomp) with **3-drive storage**: shared read-only base OS (`/dev/vda`), shared read-only language/LSP template (`/dev/vdb`), and a per-VM sparse read-write data disk (`/dev/vdc`) that survives OS and template upgrades.

<p align="center">
  <img src="docs/assets/p1x-virtualization-proxy.png" alt="p1x — Firecracker KVM Virtualization & 3-Drive Storage" width="100%" />
</p>

---

## LLM Proxy & Logging

Inside each microVM, every assistant calls its own local proxy path (`127.0.0.1:8787/as/<assistant>/api/v1`) routed remotely to OpenRouter and Cerebras—enforcing task & daily spend caps and writing redacted logs plus per-assistant JSONL datasets (`p1x logs pull`).

<p align="center">
  <img src="docs/assets/p1x-llm-proxy.png" alt="p1x — Per-Assistant LLM Proxy, OpenRouter/Cerebras Routing & Logging" width="100%" />
</p>

---

## Technical Reference

<details>
<summary><strong>Runtime Architecture (One Binary, Three Roles)</strong></summary>

- **Laptop CLI (`p1x`)** — macOS (Mach-O) / Linux (ELF): interactive commands, local WireGuard setup, pinned TLS client, OS keychain (`0600` fallback), `p1x mcp` stdio bridge.
- **Server daemon (`p1x daemon` / `p1xd`)** — Linux static ELF (`CGO_ENABLED=0`): VPN-only TLS API (`https://10.8.0.1:7070`), SQLite WAL operations & SSE event replay, Firecracker/jailer orchestration, per-project bridges, static `dnsmasq` hosts, and MCP reverse proxy (`:8080`).
- **Guest runtime (`p1x guest-init` + `p1x guestd`)** — Linux static ELF inside each microVM: tiny root init reads MMDS v2 once into `tmpfs`, blocks `169.254.169.254`, and serves narrow `vsock` lifecycle RPC; unprivileged `dev`-owned `guestd` hosts MCP (`:3000`), LLM proxy (`:8787`), budgets, logs, and the multi-assistant task pipeline.

</details>

<details>
<summary><strong>Fixed Network, Ports &amp; Naming Conventions</strong></summary>

| Item | Value |
|---|---|
| VPN network | `10.8.0.0/24` — server `10.8.0.1`, devices `10.8.0.2`–`.254` |
| WireGuard | interface `p1x0`, UDP `51820` (only public port) |
| microVM network | `10.9.0.0/16` — namespace *n* is `10.9.n.0/24`, gateway `10.9.n.1` on `br-p1x-<n>` |
| Role addresses | `front` `.11`, `api` `.12`, `agent` `.13`, custom roles `.14`+ |
| p1xd API | `https://10.8.0.1:7070` (pinned TLS cert, SHA-256 bearer token) |
| MCP gateway | `http://10.8.0.1:8080/project-<name>/<role>/mcp` |
| Guest services | OpenCode `:4096`, MCP `:3000`, LLM proxy `127.0.0.1:8787` |
| Naming | namespace `project-<name>`, microVM `vm-project-<name>-<role>`, short `<name>/<role>`, DNS `<role>.project-<name>.internal` |

</details>

<details>
<summary><strong>Repository Layout</strong></summary>

```text
.
├── cmd/p1x/                     # Single Go binary entrypoint (CLI, daemon, guest-init, guestd)
├── internal/
│   ├── spec/                    # Shared fixed constants, naming rules, exit codes
│   ├── model/                   # Core domain structs (Device, Project, VM, Template, Task, Op)
│   ├── ports/                   # External boundary interfaces (SSH, Firecracker, Net, Git, OpenCode, Keychain)
│   ├── fakes/                   # Deterministic in-memory fakes for unit & integration tests
│   ├── secure/                  # Canonical Go firewall renderer, crash-safe rollback, WireGuard, SSH hardening
│   ├── cli/                     # Command tree, output/JSON, 0600 store/keychain, install, teleport, doctor, upgrade
│   ├── daemon/                  # p1xd TLS/auth, SQLite WAL, ops/SSE, MCP proxy, DNS, Git providers, projects, activity
│   ├── vm/                      # Firecracker/jailer, per-project bridges, 3-drive storage, MMDS, VM templates
│   └── guest/                   # Root guest-init (vsock) + unprivileged guestd (llmproxy, mcp, config, pipeline)
├── api/                         # p1xd.openapi.yaml (source of truth) + oapi-codegen config & generated stubs
├── assets/                      # Embedded scripts, systemd units, template manifests, assistant prompts, image recipes
├── npm/p1x/                     # npm launcher package (no postinstall downloads)
├── docs/                        # Design decisions, diagrams, and human acceptance runbooks
├── specs/costing-and-delivery/  # 11-workstream 4-wave delivery plan & calibrated OpenRouter costing
├── p1x-specs/                   # Original product specifications & M0 reference scripts (READ-ONLY)
├── p1x-review.html              # Offline OpenCode-terminal-styled plan & cost review workbench
├── Makefile                     # build, test, lint, generate, install (~/.local/bin)
└── .goreleaser.yaml             # Reproducible cross-platform release skeleton
```

</details>

<details>
<summary><strong>Specifications, Costing &amp; Delivery Plan</strong></summary>

- **Product specifications (read-only):** [`p1x-specs/README.md`](p1x-specs/README.md) (162 requirement IDs across 12 families).
- **API contract:** [`api/p1xd.openapi.yaml`](api/p1xd.openapi.yaml) (OpenAPI 3.1).
- **Architecture decisions &amp; open questions:** [`docs/decisions.md`](docs/decisions.md).
- **Optimized delivery &amp; costing:** [`specs/costing-and-delivery/README.md`](specs/costing-and-delivery/README.md) (11 workstreams in 4 waves, calibrated OpenRouter model plan, JSON &amp; CSV costing).
- **Interactive review workbench:** Open [`p1x-review.html`](p1x-review.html) locally in a browser.

</details>

---

## Contributing & Development

<details>
<summary><strong>Toolchain, Build Commands &amp; Safety Rules</strong></summary>

### Recommended Host Toolchain &amp; LSPs

| Tier | Tools |
|---|---|
| **Tier 1 (Essential)** | `go` (1.24+), `gopls`, `staticcheck`, `shellcheck`, `oapi-codegen`, `@redocly/cli` |
| **Tier 2 (High ROI)** | `golangci-lint`, `bash-language-server`, `yaml-language-server`, `gitleaks`, `govulncheck`, `shfmt` |

### Make Targets

```bash
make generate   # Validate api/p1xd.openapi.yaml and generate Go stubs into api/gen/
make build      # Static build (CGO_ENABLED=0, -trimpath) -> ./bin/p1x
make test       # Run unit & race tests (go test -race ./...)
make lint       # Run go vet, staticcheck, shellcheck, and gitleaks
make install    # Install ./bin/p1x to ~/.local/bin/p1x
```

### Safety Rules
- `p1x-specs/` is **read-only**; record spec conflicts and amendments in `docs/decisions.md`.
- Never run install, WireGuard, or iptables commands against a real server or host network during automated runs—use fakes and reviewed procedures in `docs/acceptance/`.
- Never commit API keys, private keys, or real tokens.

</details>
