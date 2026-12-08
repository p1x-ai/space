# Context Pack: `ws/9-templates`

Owning scope: **Data-driven language/LSP/tool VM templates** (`base`, `go`, `node-typescript`, `python`) + isolated `/opt/p1x-tools` read-only ext4 bundle builder + allowlisted OpenCode LSP config merger.

## Fixed Values & Architecture Decisions
- 3-drive Firecracker storage (`A2`):
  - `/dev/vda` RO shared `base.ext4`
  - `/dev/vdb` RO shared `template-<id>.ext4` mounted at `/opt/p1x-tools`
  - `/dev/vdc` RW per-VM sparse `data.ext4` (`/srv/code`, `/home/dev`, SSH host key, machine-id)
- `RoleSpec.template` & `Vm.template`, plus `GET /v1/templates` and `--template <role>=<id>`.
- Security invariants:
  - **VM-010**: Zero secrets, zero SSH host keys, empty `/etc/machine-id` in every base/template image.
  - **VM-030 / LLM-060**: Final merged `opencode.json` for every shipped template MUST pass contract test against pinned OpenCode (`v2.4.5`).
  - Templates MUST be allowlisted to runtime/LSP/tool settings only—never overriding provider proxy URLs, credentials, assistant permissions, reviewer independence, or budgets.
  - Template image builds run in isolated disposable builder VMs with zero user Git/model credentials.
