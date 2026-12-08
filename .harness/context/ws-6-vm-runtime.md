# Context Pack: `ws/6-vm-runtime`

Owning requirements: **14**

## Fixed Values (from `internal/spec`)
- VPN: `10.8.0.0/24` (`p1x0`, server `10.8.0.1`, UDP `51820`)
- VMs: `10.9.n.0/24` on per-project bridge `br-p1x-<n>` (gw `.1`, `front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+)
- API: `https://10.8.0.1:7070` (TLS pinned, SHA-256 bearer) · MCP proxy: `http://10.8.0.1:8080/project-<name>/<role>/mcp`
- Guest: OpenCode `:4096` · MCP `:3000` · LLM proxy `127.0.0.1:8787/as/<assistant>/api/v1`
- CLI naming update: `p1x teleport` (alias `connect`) opens `<project-name>/<role>` list

## Requirements

- **ARC-003** (`01-architecture.md`, M2, R1): A microVM MUST be treated as potentially compromised (prompt injection, malicious dependency). Its only secrets are the credentials of its own repository and the model key it needs, delivered at boot through MMDS ([09](09-microvm.md)).
- **SEC-040** (`02-secure-space.md`, M2, R1): microVM → VPN devices (no `br-p1x → p1x0` rule).
- **SEC-041** (`02-secure-space.md`, M2, R1): microVM → another namespace: namespaces are different `/24`s, so their traffic is routed by the host and hits `FORWARD` (`br-p1x → br-p1x`), which has no accept rule. microVMs of the **same** namespace talk directly on the bridge (front ↔ api ↔ agent).
- **SEC-042** (`02-secure-space.md`, M2, R1): microVM egress other than TCP 22/80/443 (`VM_EGRESS_TCP`, configurable; empty = all TCP).
- **DMN-050** (`08-p1xd-daemon.md`, M2, R1): A microVM's MMDS contains only that microVM's data.
- **DMN-051** (`08-p1xd-daemon.md`, M2, R1): The guest init reads MMDS once at boot, writes secrets to `tmpfs` only, then blocks further MMDS access with a guest firewall rule (a compromised process later can't re-read it).
- **DMN-052** (`08-p1xd-daemon.md`, M2, R1): The OpenRouter key given to microVMs SHOULD be a per-project key with a spending limit, created by p1xd through OpenRouter's key management API when the user's key allows it; otherwise the user's key is used and `p1x doctor` warns.
- **VM-001** (`09-microvm.md`, M2, R1): Each microVM MUST run under the jailer with its own uid; no two microVMs share a uid.
- **VM-002** (`09-microvm.md`, M2, R1): CPU and memory MUST be capped by the jailer's cgroup to the size's limits.
- **VM-010** (`09-microvm.md`, M2, R1): The image MUST contain no secrets, no SSH host keys and an empty `/etc/machine-id`.
- **VM-012** (`09-microvm.md`, M2, R1): `dev` has no `sudo` by default (the agent runs as `dev`), so it can't undo the MMDS block or the guest firewall. `--allow-sudo` per project is an explicit opt-in (open question Q8).
- **VM-011** (`09-microvm.md`, M2, R3): Each image has a version; `p1x upgrade --remote` builds a new one; existing microVMs move to it on their next stop/start only if the user runs `p1x vm upgrade <target>` (their disks hold work).
- **VM-020** (`09-microvm.md`, M2, R3): Boot to `ready` (repository already cloned) MUST take < 5 s on the reference server.
- **VM-030** (`09-microvm.md`, M2, R3): OpenCode configuration keys MUST be verified against the pinned OpenCode version by a contract test at image build (they have changed between versions).
