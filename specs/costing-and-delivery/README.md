# p1x — Costing, Architecture Optimization & Delivery Plan

> **Status:** Planned (not executed). `p1x-specs/` remains read-only; this folder records the optimized delivery plan, architecture quick wins, LSP/toolchain stack, and calibrated OpenRouter cost model.
>
> **Files in this bundle:**
> - [`delivery-plan.json`](delivery-plan.json) — Machine-readable single source of truth (waves, 11 workstreams, 44 tasks, verified OpenRouter rates, per-task token calls, architecture wins, host tool readiness, human gates).
> - [`task-costing.csv`](task-costing.csv) — Flat spreadsheet table (1 row per task) with exact uncached/cached/output tokens and expected USD cost.
> - [`../../p1x-review.html`](../../p1x-review.html) — Interactive OpenCode-terminal-styled review workbench built directly from this exact model.

---

## 1. Executive Summary

| Metric | Original Plan (17 streams, Verda, no LSP) | Optimized Plan (11 streams, OpenRouter, LSP + 3 rules) |
|---|---:|---:|
| **Workstreams / Waves** | 17 streams (milestone-gated) | **11 workstreams in 4 saturated waves** (≤4 parallel) |
| **Focused agent effort** | 260–396 agent-hours | **150–220 agent-hours** |
| **Automated gates time** | 7–14 days | **~2–4 days** |
| **Total tokens (midpoint incl. rework)** | 200.0M in / 13.6M out | **61.00M in** (27.51M uncached + 33.49M cached) / **7.00M out** |
| **Expected model cost (midpoint)** | $292.30 *(single frontier: $536.00)* | **$37.38** *(band `-30%..+40%`: **$26.17 – $52.34**)* |
| **Model family diversity** | 3 families | **5 independent families** (Anthropic, OpenAI, DeepSeek, Qwen, Google/Moonshot) |
| **Physical / human gates** | Separate | **Separate (unchanged — never claimed by mocks)** |

---

## 2. Six Architecture Quick Wins

| # | Win | Est. Saving | Spec Impact | Security / Quality Gain |
|---|---|---:|---|---|
| 1 | **3-Drive Firecracker VMs** (`/dev/vda` RO base + `/dev/vdb` RO template at `/opt/p1x-tools` + `/dev/vdc` RW sparse data) | 15–25 h | Amends `VM-011` disk layout | Instant VM creation, zero-loss OS/template upgrades, hypervisor-enforced immutability against agent rootkits |
| 2 | **Unified unprivileged `p1x guestd`** (MCP `:3000` + LLM proxy `:8787` + pipeline + budgets in one `dev` process; tiny `<200`-line root init/vsock) | 25–35 h | Internal guest packaging | Direct in-memory task cost/ID tracking, atomic live model reloads, zero log-tailing races, intact root/dev privilege boundary |
| 3 | **In-`p1xd` MCP reverse proxy on `:8080`** (~80 lines stdlib `httputil.ReverseProxy` replacing HAProxy) | 15–20 h | **Overrides D10** *(requires approval)* | Resolves P0 device-vs-VM MCP auth mismatch natively; eliminates HAProxy templating, reloads, and log scraping |
| 4 | **Static `dnsmasq` config + plain hosts file + `SIGHUP`** | 6–8 h | Fully compliant | 25 lines of Go instead of template generation; works cleanly with per-project `br-p1x*` bridges |
| 5 | **Single Go security core (`internal/secure`) + thin break-glass wrapper** | 12–16 h | Fully compliant | Fixes netns systemd-escape bug in M0 scripts; puts all new security logic once in Go while keeping `p1x-firewall open-ssh` compatible |
| 6 | **Phase-0 `internal/ports` + fakes + Day-0 `opencode v2.4.5` probe** | 20–30 h | Resolves Q3 / `VM-030` early | Eliminates cross-branch interface collisions and proves OpenCode config/session contract on Day 0 |

---

## 3. Four-Wave Delivery Schedule (11 Workstreams)

- **Wave 0 — Foundation (Day 0 – 0.5, sequential, 12–16 h):** Extract 162 req IDs, build 11 Context Packs, Day-0 OpenCode v2.4.5 probe, 3-task bake-off, freeze `internal/spec`, `internal/ports`, fakes, and `oapi-codegen` stubs → *Human Checkpoint 0*.
- **Wave 1 — 4 Independent Parallel Tracks (Day 0.5 – 1.5, 4/4 slots):**
  1. `ws/1-secure-core` (`R1`, 14–20 h) — M0 scripts safety fix + Go firewall/rollback/WireGuard
  2. `ws/2-cli-core` (`R5`, 18–26 h) — CLI grammar, output/JSON, 0600 profiles, keychain, VPN
  3. `ws/3-daemon-core` (`R1`, 24–34 h) — p1xd TLS/auth, SQLite WAL ops/SSE, in-p1xd MCP proxy (`:8080`)
  4. `ws/4-guestd-llm-mcp` (`R1`, 22–32 h, *pulled from M3*) — Unified `guestd`: OpenRouter/Cerebras proxy, budgets, logs, MCP sandbox & stdio bridge
- **Wave 2 — 4 Parallel Tracks (Day 1.5 – 2.5, 4/4 slots):**
  5. `ws/5-install-devices` (`R1`, 18–26 h) — Phase A→B install, signed Linux artifact fetch, doctor, enrolment/rotation, host shell
  6. `ws/6-vm-runtime` (`R1`, 22–32 h) — Per-project `br-p1x-N` bridges, Firecracker/jailer, 3-drive storage, root vsock init
  7. `ws/7-git-providers` (`R1`, 12–18 h) — Credential consent, deploy keys, protected branches, PR poller
  8. `ws/8-assistants` (`R2`, 16–24 h, *pulled from M3*) — Assistant pipeline engine, plan/verdict parsers, test/docs path guards, `models`/`task` CLI
- **Wave 3 — Assembly & Distribution (Day 2.5 – 3.2, 3 parallel):**
  9. `ws/9-templates` (`R3`, 10–16 h) — `base`/`go`/`node-ts`/`python` manifests, isolated tool-bundle builder, OpenCode LSP merger
  10. `ws/10-projects-connect` (`R2`, 16–24 h) — Project create/rollback, activity cache, idle stop, `logs pull`, `p1x connect` TUI
  11. `ws/11-dist-upgrade` (`R1`, 12–18 h) — GoReleaser, npm launcher, Homebrew, cosign-verified local/remote upgrades
- **Wave 4 — Final Integration & Skeptical Audit (Day 3.2 – 4.0, 12–18 h):** Full 162-ID trace, cross-spec/security/dependency audit, R7 debugging reserve, acceptance runbooks → *Final Human Gate*.

---

## 4. Progressive Cost Waterfall (Verified OpenRouter Pricing)

| Stage | Assumptions | Input Tokens | Output Tokens | Midpoint Cost |
|---|---|---:|---:|---:|
| **0A. Single Frontier** | `claude-sonnet-5.5` everywhere, 17 streams, no LSP/cache, 2.0× rework | 200.00M | 13.60M | **$536.00** |
| **0B. Verda Baseline** | Kimi/GLM/DSF mix, 17 streams, no LSP/cache, 2.0× rework | 200.00M | 13.60M | **$292.30** |
| **0C. OpenRouter Raw** | Uncalibrated OpenRouter mix, 17 streams, no LSP/cache | 200.00M | 13.60M | **$166.14** |
| **1. + Arch Wins + LSP** | 11 streams + `gopls` + linters + Step-1 tests (1.45× rework, 0% cache) | 81.20M | 7.00M | **$72.48** |
| **2. + 3 Calibration Rules** | Context Packs + 60–65% prompt caching + R1–R9 routing + selective Cerebras | **61.00M** *(27.51M unc + 33.49M cac)* | **7.00M** | **$37.38** |

---

## 5. Stage 2 Breakdown by Task Group (R1–R9)

| Group | Tasks | Uncached In | Cached In | Output | Est. Cost | Share |
|---|---:|---:|---:|---:|---:|---:|
| **R1** (Security-critical + human gates) | 19 | 6.50M | 7.01M | 1.35M | **$15.57** | 41.6% |
| **R2** (Core logic & concurrency) | 7 | 5.02M | 8.98M | 1.65M | **$6.21** | 16.6% |
| **R7** (Debugging & escalations reserve) | 1 | 1.07M | 1.93M | 0.35M | **$6.15** | 16.4% |
| **R6** (Cross-spec audits) | 2 | 1.80M | 2.70M | 0.30M | **$4.03** | 10.8% |
| **R5** (Bulk CLI & packaging) | 5 | 5.43M | 2.57M | 1.30M | **$2.25** | 6.0% |
| **R3** (Shell & system integration) | 2 | 3.29M | 3.21M | 0.70M | **$2.00** | 5.3% |
| **R4** (Contract & generated code) | 5 | 2.21M | 3.29M | 0.70M | **$0.98** | 2.6% |
| **R8** (Docs & acceptance procedures) | 2 | 0.96M | 1.54M | 0.35M | **$0.11** | 0.3% |
| **R9** (Explore & chores) | 1 | 1.22M | 2.27M | 0.30M | **$0.09** | 0.2% |
| **TOTAL** | **44** | **27.51M** | **33.49M** | **7.00M** | **$37.38** | **100.0%** |

---

## 6. Stage 2 Spend by OpenRouter Model

| Model Slug | Family | Rate (`in / out / cache`) | Uncached In | Cached In | Output | Spend | Share |
|---|---|---:|---:|---:|---:|---:|---:|
| `anthropic/claude-sonnet-5.5` | Anthropic | `$2.00 / $10.00 / $0.10` | 3.58M | 6.58M | 1.08M | **$18.62** | 49.8% |
| `openai/gpt-6.1-terra` | OpenAI | `$1.00 / $5.00 / $0.05` | 2.86M | 5.30M | 0.73M | **$6.79** | 18.2% |
| `~moonshotai/kimi-pro-latest` | Moonshot | `$0.24 / $8.15 / $0.20` | 1.16M | 1.74M | 0.18M | **$2.09** | 5.6% |
| `openai/gpt-oss-120b` *(Cerebras pin)* | OpenAI | `$0.35 / $0.75 / —` | 4.16M | 0.00M | 0.77M | **$2.04** | 5.5% |
| `~google/gemini-hydrogen-latest` | Google | `$1.50 / $7.50 / $0.075` | 0.64M | 0.96M | 0.12M | **$1.93** | 5.2% |
| `~deepseek/deepseek-pro-latest` | DeepSeek | `$0.126 / $4.40 / —` | 4.12M | 0.00M | 0.29M | **$1.81** | 4.8% |
| `anthropic/claude-opus-5.5` *(escalation)* | Anthropic | `$4.00 / $20.00 / $0.20` | 0.18M | 0.27M | 0.05M | **$1.77** | 4.7% |
| `anthropic/claude-haiku-5.5` | Anthropic | `$0.10 / $0.50 / $0.01` | 4.71M | 8.65M | 1.59M | **$1.35** | 3.6% |
| `qwen/qwen4-35b-a3b` | Qwen | `$0.06 / $0.36 / $0.003` | 1.80M | 2.65M | 0.66M | **$0.35** | 0.9% |
| `openai/gpt-6-luna` | OpenAI | `$0.10 / $0.50 / $0.01` | 1.07M | 1.61M | 0.41M | **$0.33** | 0.9% |
| `deepseek/deepseek-v4.1-flash-1017` | DeepSeek | `$0.02 / $0.20 / $0.001` | 3.22M | 5.73M | 1.11M | **$0.29** | 0.8% |
| **TOTAL** | **5 families** | | **27.51M** | **33.49M** | **7.00M** | **$37.38** | **100.0%** |

---

## 7. Host Toolchain & Mandatory Human Gates

- **Missing tools to install before Phase 0:** `go`, `gopls`, `staticcheck`, `shellcheck`, `oapi-codegen`, `@redocly/cli`, `golangci-lint`, `bash-language-server`, `yaml-language-server`, `gitleaks`, `govulncheck`.
- **Already present:** `rg`, `jq`, `git`, `node` v22.22.1, `npm`, `python3`, `opencode` v2.4.5.
- **Excluded from automated cost/time:** Cloud server / bare-metal KVM rental, live OpenRouter test calls for `p1x models test`, and human acceptance execution across Steps 1–20.
