# Context Pack: `ws/5-install-devices`

Owning requirements: **21**

## Fixed Values (from `internal/spec`)
- VPN: `10.8.0.0/24` (`p1x0`, server `10.8.0.1`, UDP `51820`)
- VMs: `10.9.n.0/24` on per-project bridge `br-p1x-<n>` (gw `.1`, `front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+)
- API: `https://10.8.0.1:7070` (TLS pinned, SHA-256 bearer) · MCP proxy: `http://10.8.0.1:8080/project-<name>/<role>/mcp`
- Guest: OpenCode `:4096` · MCP `:3000` · LLM proxy `127.0.0.1:8787/as/<assistant>/api/v1`
- CLI naming update: `p1x teleport` (alias `connect`) opens `<project-name>/<role>` list

## Requirements

- **SEC-022** (`02-secure-space.md`, M1, R1): The server MUST accept a device only after its public key is added with `p1x-server add-peer` (or `p1x device add`), with a fixed `/32` address.
- **SEC-024** (`02-secure-space.md`, M1, R1): `p1x device remove <name>` (`p1x-server remove-peer`) MUST revoke a device immediately (live `wg set … remove`) and persistently.
- **SEC-025** (`02-secure-space.md`, M1, R1): Key rotation: `p1x device rotate` creates a new key, enrols it, proves access through it, then removes the old key.
- **INS-001** (`04-install.md`, M1, R1): SSH **key** login works (`BatchMode=yes`) -> exit 3: "run `ssh-copy-id -p <port> <user>@<host>`"
- **INS-002** (`04-install.md`, M1, R1): `sudo -n true` works, or user is root -> exit 3
- **INS-003** (`04-install.md`, M1, R1): OS is Debian 12/13 or Ubuntu 22.04/24.04 -> exit 5 (or `--force`)
- **INS-004** (`04-install.md`, M1, R1): CPU x86_64 or arm64; `/dev/kvm` usable -> exit 5: "enable nested virtualisation or use bare metal"
- **INS-005** (`04-install.md`, M1, R1): ≥ 16 GB RAM (64 GB recommended), ≥ 100 GB free on `/var` -> exit 5
- **INS-006** (`04-install.md`, M1, R1): Kernel has WireGuard (`modprobe wireguard`) -> exit 5
- **INS-007** (`04-install.md`, M1, R1): No Docker (SEC-062) -> exit 5 (or `--force`)
- **INS-008** (`04-install.md`, M1, R1): Local: `ssh`, `wireguard-tools`, `mosh` -> installed by p1x (asks for sudo), or exit 2 with the command to run
- **INS-010** (`04-install.md`, M1, R1): Phase B MUST only start after Phase A is confirmed. If Phase B fails, the secure space stays in place and `p1x install` can be run again to finish.
- **INS-011** (`04-install.md`, M1, R1): The API token and TLS certificate fingerprint MUST be returned over the SSH session (already authenticated and encrypted), never over plain HTTP.
- **INS-020** (`04-install.md`, M1, R1): Running it again on an installed server MUST keep: server and device keys, enrolled devices, projects, microVMs, secrets, settings in `/etc/p1x/network.env`.
- **INS-021** (`04-install.md`, M1, R1): It MUST repair what is missing or broken (service stopped, package removed, rules changed) and upgrade p1xd and the golden image if the CLI is newer.
- **INS-022** (`04-install.md`, M1, R1): If the server is already `locked`, phase A connects through the VPN; if the VPN is down on this computer and public SSH is closed, it exits 3 with the hint `p1x vpn up`.
- **INS-023** (`04-install.md`, M1, R1): A second device uses `p1x device add`, not `p1x install` (which would enrol it but warn).
- **INS-030** (`04-install.md`, M1, R1): Server-side steps log to `/var/log/p1x/install.log`; on failure, the CLI shows the failing step, the last 20 log lines, and the retry command.
- **CON-030** (`07-connect.md`, M1, R3): Host access uses the same account as install (`ssh_user`), with the same key, and is only reachable through the VPN once the server is `locked` (SEC-033).
- **CON-031** (`07-connect.md`, M1, R3): Because it is administrative, the first use of Enter on `host` in a session asks `Open an admin shell on the server? [y/N]`; `--host` on the command line skips the question.
- **CON-032** (`07-connect.md`, M1, R3): `~/.ssh/config` contains `Host p1x-<remote>` (written by install), so `ssh p1x-prod` and `mosh p1x-prod` work without p1x.
