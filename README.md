<p align="center">
  <img src="docs/assets/project-illustration.png" alt="p1x — Private microVM workspaces for AI coding agents" width="100%" />
</p>

<h1 align="center">p1x</h1>

<p align="center">
  <strong>Private, isolated Firecracker microVM workspaces for AI coding agents on your own Linux server.</strong><br/>
  Only WireGuard <code>UDP 51820</code> open · One jailed VM per role · Instant <code>p1x teleport</code>.
</p>

<p align="center">
  <a href="#quickstart">Quickstart</a> ·
  <a href="#teleport">Teleport</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#technical-reference">Reference</a> ·
  <a href="#development">Development</a>
</p>

> **Status:** Specifications & repository skeleton (pre-v0.1).

---

<p align="center">
  <img src="docs/assets/p1x-cli-demo.gif" alt="p1x CLI demo — install, create project, teleport, and remote OpenCode via OpenRouter" width="100%" />
</p>

## Quickstart

```bash
brew install p1x-ai/tap/p1x                      # or npm i -g p1x / npx / git clone
p1x install --remote --ssh debian@203.0.113.10   # WireGuard VPN + locked firewall + p1xd
p1x remote git                                   # scoped per-repo deploy keys
p1x create project crm --with=front,api,agent \
  --template front=node-typescript \
  --template api=go \
  --template agent=python                        # isolated microVMs with preinstalled LSPs
p1x teleport                                     # pick <project-name>/<role>
```

- **Private by default:** Only `UDP 51820` public; 180 s auto-rollback prevents lock-outs.
- **Isolated per role:** Dedicated project bridges (`br-p1x-n`), jailed microVMs, read-only OS/tool drives, scoped deploy keys.
- **Remote AI stack:** OpenRouter & Cerebras via in-VM proxy with budgets and redacted logs.

---

## Teleport

`p1x teleport` lists all deployed targets as **`<project-name>/<role>`** and wakes stopped VMs automatically:

| Mode | Trigger | Target |
|---|---|---|
| **Terminal** | `Enter` · `p1x teleport crm/api` | `mosh → tmux → OpenCode` (host key pinned; SSH fallback) |
| **MCP** | `m` · `p1x teleport crm/api --mcp` | Local AI tool → `p1x mcp crm/api` stdio bridge (keychain token) |
| **Host** | `p1x teleport --host` | Admin shell on `10.8.0.1` over VPN |

<details>
<summary>Install, API &amp; teleport workflow diagram</summary>

<p align="center">
  <img src="docs/assets/p1x-architecture-teleport.png" alt="p1x — Install, API & Teleport Flow" width="100%" />
</p>

</details>

---

## Architecture

### Network
<p align="center">
  <img src="docs/assets/p1x-network-topology.png" alt="p1x — Network Topology" width="100%" />
</p>

### Virtualization
<p align="center">
  <img src="docs/assets/p1x-virtualization-proxy.png" alt="p1x — Firecracker Virtualization & 3-Drive Storage" width="100%" />
</p>

### LLM Proxy &amp; Logging
<p align="center">
  <img src="docs/assets/p1x-llm-proxy.png" alt="p1x — LLM Proxy & Logging" width="100%" />
</p>

---

## Technical Reference

<details>
<summary><strong>Runtime roles, fixed networks &amp; ports</strong></summary>

- **Single binary (`p1x`):** Laptop CLI (macOS/Linux) · Server `p1xd` (`10.8.0.1:7070` TLS pinned, MCP proxy `:8080`, SQLite WAL) · Guest `guest-init` (root, MMDS once + `vsock`) &amp; `guestd` (`dev`, OpenCode `:4096`, MCP `:3000`, LLM proxy `:8787`).
- **Networks:** VPN `10.8.0.0/24` (`p1x0`, server `.1`, devices `.2`–`.254`) · VMs `10.9.n.0/24` on `br-p1x-n` (`front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+) · DNS `<role>.project-<name>.internal`.

</details>

<details>
<summary><strong>Repository layout &amp; specs</strong></summary>

- `cmd/p1x/` — Entrypoint (`CLI`, `daemon`, `guest-init`, `guestd`)
- `internal/{spec,model,ports,fakes}/` — Constants, domain types, external interfaces &amp; fakes
- `internal/{secure,cli,daemon,vm,guest}/` — Core implementation packages
- `api/p1xd.openapi.yaml` — OpenAPI 3.1 contract (`api/gen/` for generated stubs)
- `assets/` — Embedded scripts, systemd units, template manifests, prompts, image recipes
- `docs/decisions.md` · `specs/costing-and-delivery/` · `p1x-specs/` *(read-only)* · `p1x-review.html`

</details>

## Development

<details>
<summary><strong>Toolchain, Make targets &amp; safety rules</strong></summary>

- **Toolchain:** `go` 1.24+, `gopls`, `staticcheck`, `shellcheck`, `oapi-codegen`, `@redocly/cli`, `golangci-lint`, `gitleaks`, `govulncheck`.
- **Commands:** `make generate` · `make build` · `make test` · `make lint` · `make install` (`~/.local/bin`).
- **Safety:** `p1x-specs/` is read-only; never run real-server/host-network mutations during automated tests; never commit secrets.

</details>
