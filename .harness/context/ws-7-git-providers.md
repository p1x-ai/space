# Context Pack: `ws/7-git-providers`

Owning requirements: **16**

## Fixed Values (from `internal/spec`)
- VPN: `10.8.0.0/24` (`p1x0`, server `10.8.0.1`, UDP `51820`)
- VMs: `10.9.n.0/24` on per-project bridge `br-p1x-<n>` (gw `.1`, `front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+)
- API: `https://10.8.0.1:7070` (TLS pinned, SHA-256 bearer) · MCP proxy: `http://10.8.0.1:8080/project-<name>/<role>/mcp`
- Guest: OpenCode `:4096` · MCP `:3000` · LLM proxy `127.0.0.1:8787/as/<assistant>/api/v1`
- CLI naming update: `p1x teleport` (alias `connect`) opens `<project-name>/<role>` list

## Requirements

- **GIT-001** (`05-remote-git.md`, M2, R1): p1x MUST look for these, in order, without sending anything:
- **GIT-002** (`05-remote-git.md`, M2, R1): The user MUST choose explicitly before any credential leaves the computer. The prompt shows the source and the account name, never the secret.
- **GIT-003** (`05-remote-git.md`, M2, R1): When nothing usable is found (or the user declines), p1x shows the exact page and the permissions to grant, then reads the token with hidden input (or `--token-from-env`).
- **GIT-004** (`05-remote-git.md`, M2, R1): p1x MUST validate before saving, and report precisely what is missing:
- **GIT-010** (`05-remote-git.md`, M2, R1): `deploy-keys` MUST be the default when the token allows it; otherwise p1x explains why it falls back to `token` and asks.
- **GIT-011** (`05-remote-git.md`, M2, R1): Pull requests are opened by **p1xd**, with the user's token, on behalf of a microVM. The token itself never enters a microVM in `deploy-keys` mode.
- **GIT-012** (`05-remote-git.md`, M2, R1): Deleting a project MUST remove its deploy keys from the provider.
- **GIT-020** (`05-remote-git.md`, M2, R1): Each microVM MUST have a `pre-push` hook that rejects pushes to protected branches.
- **GIT-021** (`05-remote-git.md`, M2, R1): When the provider supports it, p1x SHOULD check that protected branches are protected on the provider too, and warn if not (the hook alone can be bypassed from inside a compromised microVM).
- **GIT-030** (`05-remote-git.md`, M2, R1): Credentials are stored by p1xd in `/var/lib/p1x/secrets/` (root only), encrypted at rest (AES-256-GCM, key in `/var/lib/p1x/secrets/master.key`, 0600). This protects disk images and backups, not a root compromise of the host.
- **GIT-031** (`05-remote-git.md`, M2, R1): Credentials MUST NOT be written into the golden image or any microVM disk. microVMs receive what they need at boot through MMDS ([09](09-microvm.md)) and keep it in memory (`tmpfs`).
- **GIT-032** (`05-remote-git.md`, M2, R1): `p1x remote git` again replaces the settings for **new** projects. `--apply-to-all` also updates existing microVMs (re-keys deploy keys if the mode changes).
- **DMN-060** (`08-p1xd-daemon.md`, M2, R2): With push policy `pr`, p1xd watches `agent/*` branches pushed by microVMs (provider webhook is not used: polling every 60 s through the provider API), and opens a pull request with the session title as its title and the session summary as its body. One pull request per branch.
- **VM-060** (`09-microvm.md`, M2, R1): `pre-push` hook refuses protected branches (GIT-020).
- **VM-061** (`09-microvm.md`, M2, R1): Agents work on `agent/*` branches; OpenCode is configured to commit after each step.
- **VM-062** (`09-microvm.md`, M2, R1): The deploy key lives in `/run/p1x` (tmpfs), used through `GIT_SSH_COMMAND` / `core.sshCommand`.
