# 13 — Roadmap, decisions, open questions

## 1. Milestones

| Milestone | Content | Exit criteria |
|---|---|---|
| **M0 — Secure space** (this package) | `scripts/`: server setup, WireGuard both sides, firewall with profiles and rollback, SSH hardening, multi-device peers | script tests pass; first run on a disposable real server |
| **M1 — CLI + daemon skeleton** | Go binary; `p1x install` (M0 steps + p1xd); `p1x doctor`; `p1x connect --host`; `p1x device …` | acceptance steps 1–4, 11, 15–17 |
| **M2 — Projects** | Firecracker + jailer, golden image, `p1x remote git`, `p1x create project`, terminal connect | steps 5–8, 12–13 |
| **M3 — Daily use** | `connect` list with activity, idle stop, MCP server + `p1x mcp` bridge + client setup, LLM proxy, `logs pull`, assistants + pipeline + `p1x models` | steps 9–10, 14, 18–20 |
| **M4 — Distribution** | Homebrew tap, npm packages, signed releases, `upgrade` | step 1; security checklist |

## 2. Decisions

| # | Decision | Alternatives | Why |
|---|---|---|---|
| D1 | **WireGuard**, self-hosted, split tunnel | Tailscale/Headscale; SSH tunnels; OpenVPN | No third party; one UDP port; silent to scanners; in the Linux kernel; simple config |
| D2 | **iptables API** (`iptables-nft` backend), whole tables via `iptables-restore` | native nftables; ufw | Requested; universal; atomic restore; easy to read. Revisit native nftables in v2 (same kernel engine) |
| D3 | **Rollback timer + confirm from a new connection** for every firewall change | apply and hope; provider console | Makes lock-outs impossible by design |
| D4 | **Firecracker microVMs** with the jailer | Docker containers; full VMs | Kernel-level isolation for agent-run code, boots in seconds, small overhead |
| D5 | **One microVM per role**, one namespace (`/24`) per project | one VM per project; one per task | Parallel work per part; project isolation via routing; predictable addresses |
| D6 | **Idle stop + start on connect** | autoscaling pool | Simpler; capacity follows use; disks persist |
| D7 | **Deploy keys** by default | user token in every VM | One repository per microVM if compromised |
| D8 | **Secrets via MMDS**, tmpfs only | files on VM disks | Nothing secret in images or disk copies |
| D9 | **MCP server of the OpenCode instance** in each microVM + local **stdio bridge** `p1x mcp` | expose OpenCode's HTTP API directly; put tokens in client configs | Works with any MCP client; token stays in the keychain; writes only through the agent on a branch |
| D10 | **HAProxy** as MCP gateway | custom gateway in p1xd | Mature, config only; per-tool rules live in the MCP server itself |
| D11 | **One Go binary** for CLI, daemon and guest | separate programs | One version to ship; assets embedded |
| D12 | **Host access** in `connect`, marked admin | SSH only outside p1x | Same tool for everything; still VPN-only |
| D13 | **Team of assistants on model tiers**, run as a pipeline with a reviewer gate per step | one agent does everything; fixed model names | Strong model only where thinking matters, fast Cerebras model for the volume, independent review; tiers survive model changes |
| D14 | **Per-assistant proxy path** | infer the assistant from the model slug | Exact attribution in logs, budgets and routing even when two assistants share a model |

## 3. Open questions

| # | Question | Owner | Needed by |
|---|---|---|---|
| Q1 | Is the name `p1x` free on npm and Homebrew core? Which GitHub organisation is `<org>`? | product | M4 |
| Q2 | GitHub App instead of personal tokens (cleaner permissions, no personal token)? | engineering | M2 |
| Q3 | OpenCode server API for sessions: stable enough, or read OpenCode's storage directly? | engineering | M3 |
| Q4 | Per-project OpenRouter keys with spending limits (DMN-052): available for the user's account type? | engineering | M3 |
| Q5 | Userspace WireGuard inside p1x to avoid the local sudo prompt (mosh needs a real route)? | engineering | after M4 |
| Q6 | Teams: several users on one server (accounts in p1xd, per-user devices and projects) | product | v2 |
| Q7 | Docker inside microVMs for projects that need it (nested containers in Firecracker) | engineering | v2 |
| Q8 | `sudo` for the `dev` user inside microVMs (installing packages) vs. a stricter default | security | M2 |
| Q9 | Default model per tier at release time (presets data), and how often to refresh it | product | M3 |
| Q10 | Run the pipeline orchestration in OpenCode itself (subagents calling subagents) instead of `p1x guest`? | engineering | M3 |
