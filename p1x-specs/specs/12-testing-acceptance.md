# 12 — Testing and acceptance

## 1. Test levels

| Level | What | Where | When |
|---|---|---|---|
| Static | `go vet`, `staticcheck`, `shellcheck` on all scripts, OpenAPI validation | CI | every push |
| Unit | name rules, address allocation, firewall rendering, config writers, MCP tool path checks | CI | every push |
| Script | [`scripts/tests/mock-install-test.sh`](../scripts/tests/mock-install-test.sh): install flow with fake ssh/wg | CI | every push |
| Firewall | [`scripts/tests/firewall-netns-test.sh`](../scripts/tests/firewall-netns-test.sh): real rules in a network namespace | CI (root container) | every push |
| Contract | OpenCode config keys and server API (sessions) against the pinned OpenCode version | CI | image recipe change |
| Integration | p1xd + Firecracker on a KVM runner: create project, start/stop, MMDS, isolation | self-hosted bare-metal runner | nightly, release |
| End to end | the acceptance test below on a fresh cloud server and a fresh laptop VM (macOS + Linux) | release pipeline | each release |

## 2. Acceptance test (release gate)

On a new laptop (macOS and Linux) and a new Debian 12 server with KVM. Each line names the
requirements it covers.

| # | Step | Expected | Covers |
|---|---|---|---|
| 1 | `brew install <org>/tap/p1x` (and separately `npm i -g p1x`, `npx p1x@latest version`) | p1x runs; same version | PKG-001 |
| 2 | `p1x install --remote --ssh debian@<ip>` | done in < 10 min; `p1x doctor` green | INS-* |
| 3 | External scan: `nmap -Pn -sT -p- <ip>`; `nmap -sU -p 51820 <ip>` | all TCP filtered; 51820 open\|filtered | SEC-001, SEC-T1/T2 |
| 4 | Run step 2 again | "already up to date"; rules, keys, peers unchanged | INS-020 |
| 5 | `p1x remote git` with `gh` logged in | no token typed; validated | GIT-001…004 |
| 6 | `p1x create project crm --with=front,api,agent` | 3 microVMs < 2 min; repositories cloned | PRJ-* |
| 7 | `p1x create project prospection --with=api` | `10.9.2.0/24`; from `crm/api`, `10.9.2.12` unreachable | SEC-041 |
| 8 | `p1x connect` → Enter on `crm/api` | OpenCode TUI in the microVM | CON-010 |
| 9 | Run a task; back to the list | LAST TASK = task title, LAST USED = just now | CON-T1, DMN-030 |
| 10 | `p1x connect crm/api --mcp --client opencode`; in local OpenCode: list tools, `run_task` | tools listed; `agent/*` branch created in the microVM; no token in local config | CON-020…025 |
| 11 | `p1x connect --host` | shell on the server through 10.8.0.1 | CON-030 |
| 12 | From the microVM: `git push origin main` | refused by hook | GIT-020 |
| 13 | From the microVM: reach 10.8.0.2, 10.9.1.1:7070, TCP 25 outside | all time out | SEC-040, SEC-042 |
| 14 | Wait 60 min idle | `stopped`; Enter starts it < 10 s, files and sessions kept | CON-040/041 |
| 15 | `p1x device add desktop` on a second computer, then `p1x device remove desktop` | access, then immediate loss of access | SEC-022, SEC-024 |
| 16 | On a fresh server, cut the laptop's network during the lockdown step of `p1x install` | rolled back to `bootstrap` within 180 s; re-running install finishes | SEC-050…052, INS-T4 |
| 17 | Reboot the server | `locked`, WireGuard, p1xd, microVMs marked running come back | SEC-063, DMN-003 |
| 18 | `p1x logs pull crm/api` | `raw/` and `datasets/<assistant>/` on the laptop; no API keys inside | VM-050, LLM-081 |
| 19 | `p1x models test crm/api`; then a `full` pipeline task | one ok line per assistant, builder on Cerebras; plan committed, one commit and one verdict per step | LLM-T1, LLM-T2 |
| 20 | A task whose check can never pass | 2 retries, 1 debugger run, `needs_human`, shown in `p1x connect` | LLM-021 |

## 3. Security review checklist (before 1.0)

- [ ] External penetration test of the public surface (UDP 51820 only).
- [ ] Escape tests from a microVM: jailer, seccomp, MMDS re-read after boot (DMN-051).
- [ ] Secrets scan of images, disks, logs, local client configs.
- [ ] Review of the rollback protocol under packet loss and clock changes.
- [ ] Dependency audit (Go modules, guest packages, OpenCode version).
