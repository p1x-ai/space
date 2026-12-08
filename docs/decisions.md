# Architecture Decisions & Open-Question Defaults

`p1x-specs/` is read-only. This file records defaults for open questions (`13-roadmap-decisions.md` §3) and concrete architecture amendments needed to resolve cross-spec contradictions before implementation begins.

---

## 1. Open Questions (`13-roadmap-decisions.md` §3)

| # | Question | Default for this build | Status |
|---|---|---|---|
| **Q1** | `<org>` and npm/Homebrew package names | Keep `<org>` as one build variable (`p1x-ai`, source repo `p1x-ai/space`); publish nothing automatically. | **Human confirms** |
| **Q2** | GitHub App vs personal tokens | Personal tokens and per-repo deploy keys as specified; keep `ports.GitProvider` ready for an App adapter. | Default active |
| **Q3** | OpenCode session API stability | Abstract behind `ports.OpenCodeClient`; run Day-0 contract test against pinned `opencode v2.4.5`, with Git log fallback (`DMN-032`). | Verify in Phase 0 |
| **Q4** | Per-project OpenRouter keys (`DMN-052`) | Implement key creation with automatic fallback to single key + local budgets + `p1x doctor` warning. | Default active |
| **Q5** | Userspace WireGuard | Out of scope (after M4). | Deferred |
| **Q6** | Multi-user teams | Out of scope (v2). | Deferred |
| **Q7** | Docker inside microVMs | Out of scope (v2). | Deferred |
| **Q8** | `sudo` for `dev` inside microVMs | Stricter default: no `sudo`; explicit opt-in `--allow-sudo` per project. | **Human confirms** |
| **Q9** | Default models per tier | Ship presets as data files; populate slugs after Phase-0 OpenRouter bake-off. | **Human confirms** |
| **Q10** | Pipeline orchestration in OpenCode vs `p1x guest` | Orchestrate inside unified `p1x guestd` (in-process with LLM proxy & MCP). | Default active |

---

## 2. Architecture Quick Wins & Spec Amendments

| # | Decision | Resolves | Status |
|---|---|---|---|
| **A1** | **Per-project bridges (`br-p1x-<n>`)** instead of one shared `br-p1x` | Fixes L2 ARP/IP spoofing bypass between projects (`SEC-041`). | Required |
| **A2** | **3-drive Firecracker storage** (`/dev/vda` RO base, `/dev/vdb` RO template at `/opt/p1x-tools`, `/dev/vdc` RW sparse data) | Enables instant VM creation, language/LSP templates, zero-loss upgrades (`VM-011`), and immutable OS/tool drives. | Proposed |
| **A3** | **Unified unprivileged `p1x guestd`** + tiny root `p1x guest-init` (`vsock`) | Gives authenticated guest-ready/SSH-host-key/live-reload channel while keeping MMDS bootstrap-only (`DMN-051`) and unifying budgets/MCP/pipeline in memory. | Proposed |
| **A4** | **In-`p1xd` MCP reverse proxy on `:8080`** (overrides D10 HAProxy) | Fixes P0 device-token vs per-VM `mcp_token` mismatch and removes HAProxy templating/log scraping. | **Needs sign-off** |
| **A5** | **Cross-OS signed Linux artifact delivery** during `p1x install` / `upgrade --remote` | Fixes impossibility of copying a macOS Mach-O CLI binary to a Linux server (`PKG-031`). | Required |
| **A6** | **Static `dnsmasq` config + plain hosts file + `SIGHUP`** | Simplifies DNS management across per-project bridges with zero config templating. | Proposed |
| **A7** | **Bootstrap device enrolment + pending-peer key rotation** | Makes `SEC-022` / `SEC-025` implementable over a VPN-only daemon without overlapping `/32` peers. | Required |
