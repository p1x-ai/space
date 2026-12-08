# p1x Build Progress

- **Current Phase:** Phase 0 — COMPLETE (awaiting human Phase-0 checkpoint to launch Wave 1)
- **Repository:** `https://github.com/p1x-ai/space` (`main`)
- **Toolchain:** Go `1.27.4`, `gopls v0.24.0`, `staticcheck 0.8.2`, `oapi-codegen v2.9.0`, `shellcheck 0.10.0`, `gitleaks 8.24.2` (all userspace in `~/.local/`)
- **Gates on `main`:** `make build lint test` PASS (`api/gen/p1xd.gen.go` 10,405 lines, `internal/spec` passing, `gitleaks` 0 leaks)

## Requirement Inventory (`.harness/requirements.csv`)
- **Total unique IDs extracted:** **170** (`162` bold prose IDs + `8` table rows `INS-001..008`)
- **By milestone:** `M0`: 24 · `M1`: 49 · `M2`: 43 · `M3`: 46 · `M4`: 8
- **Context packs generated:** 11 files in `.harness/context/`

## Workstreams (4-Wave Plan)

| Wave | Branch | Risk | State | Notes |
|---|---|---|---|---|
| Wave 0 | `main` | R6 | **done** | Frozen `internal/{spec,model,ports,fakes}`, OpenAPI stubs, bake-off, OpenCode v2.4.5 probe |
| Wave 1 | `ws/1-secure-core` | R1 | ready | 24 reqs (`SEC-*`, hardened M0 scripts + Go firewall/rollback/WG) |
| Wave 1 | `ws/2-cli-core` | R5 | ready | 17 reqs (`CLI-*`, `ARC-001..002`, `p1x teleport` grammar, 0600 store/keychain) |
| Wave 1 | `ws/3-daemon-core` | R1 | ready | 11 reqs (`API-*`, `DMN-001..022`, TLS/auth, SQLite WAL ops/SSE, MCP proxy `:8080`) |
| Wave 1 | `ws/4-guestd-llm-mcp` | R1 | ready | 20 reqs (`CON-020..025`, `VM-040..052`, `LLM-040..050/080..082`) |
| Wave 2 | `ws/5-install-devices` | R1 | queued | Depends on Wave 1 (`ws/1`, `ws/2`, `ws/3`) |
| Wave 2 | `ws/6-vm-runtime` | R1 | queued | Depends on Wave 1 (`ws/1`, `ws/3`) |
| Wave 2 | `ws/7-git-providers` | R1 | queued | Depends on Wave 1 (`ws/2`, `ws/3`) |
| Wave 2 | `ws/8-assistants` | R2 | queued | Depends on Wave 1 (`ws/4`) |
| Wave 3 | `ws/9-templates` | R3 | queued | Depends on Wave 2 (`ws/6`, `ws/8`) |
| Wave 3 | `ws/10-projects-connect` | R2 | queued | Depends on Wave 2 (`ws/5`, `ws/6`, `ws/7`, `ws/8`) |
| Wave 3 | `ws/11-dist-upgrade` | R1 | queued | Depends on Wave 2 (`ws/5`) |
| Wave 4 | `main (audit)` | R6 | queued | Depends on Wave 3 |

## Spec Issues Recorded (`p1x-specs/` kept read-only)
1. **`p1x-specs/api/p1xd.openapi.yaml`:** `components.parameters.device` collides with `components.schemas.Device` under `oapi-codegen`. Resolved in mutable copy `api/p1xd.openapi.yaml` via `x-go-name: DeviceParam` (and `ProjectParam`, `RoleParam`, `ScopeParam`).
2. **`p1x-specs/scripts/tests/mock-install-test.sh:46`:** Fake `sudo` uses `shift; "$@"` (assumes `sudo -n`), breaking `wg-local.sh`'s `sudo mkdir -p` without `-n`. Will fix in mutable `assets/scripts/tests/mock-install-test.sh` during `ws/1-secure-core`.
3. **`p1x-specs/scripts/tests/firewall-netns-test.sh`:** `p1x-firewall` uses `systemd-run` when `/run/systemd/system` exists, which can escape the test netns. Will fix in mutable `assets/scripts/server/p1x-firewall` and `assets/scripts/tests/firewall-netns-test.sh` during `ws/1-secure-core`.
4. **Architectural resolutions (`docs/decisions.md`):** Per-project bridges (`br-p1x-n`), 3-drive Firecracker storage, unified `guestd` + tiny root `vsock` `guest-init`, in-`p1xd` MCP proxy (`:8080`, overrides D10), cross-OS signed Linux binary delivery, `p1x teleport` command naming.

## Needs Human
- **Phase 0 Checkpoint:** Confirm calibrated OpenRouter routing (`.harness/routing.toml`) and 6 architecture decisions (`docs/decisions.md`) to launch Wave 1 (4 parallel worktrees).

## Next Actions
1. Create 4 git worktrees for Wave 1 (`ws/1-secure-core`, `ws/2-cli-core`, `ws/3-daemon-core`, `ws/4-guestd-llm-mcp`).
2. Run full explore → plan → build → review (2× for R1) → test → branch review → integrate pipeline in parallel across all 4 Wave-1 workstreams.
