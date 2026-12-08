# Context Pack: `ws/1-secure-core`

Owning requirements: **24**

## Fixed Values (from `internal/spec`)
- VPN: `10.8.0.0/24` (`p1x0`, server `10.8.0.1`, UDP `51820`)
- VMs: `10.9.n.0/24` on per-project bridge `br-p1x-<n>` (gw `.1`, `front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+)
- API: `https://10.8.0.1:7070` (TLS pinned, SHA-256 bearer) · MCP proxy: `http://10.8.0.1:8080/project-<name>/<role>/mcp`
- Guest: OpenCode `:4096` · MCP `:3000` · LLM proxy `127.0.0.1:8787/as/<assistant>/api/v1`
- CLI naming update: `p1x teleport` (alias `connect`) opens `<project-name>/<role>` list

## Requirements

- **SEC-002** (`02-secure-space.md`, M0, R1): The ranges MUST be configurable at install (`--vpn-net`), and the CLI MUST warn when a local interface already uses an address in them (route clash).
- **SEC-020** (`02-secure-space.md`, M0, R1): All traffic between a device and the server, other than UDP 51820 itself, MUST go through WireGuard.
- **SEC-021** (`02-secure-space.md`, M0, R1): Each device MUST generate its own key pair locally. Private keys MUST NOT leave the device.
- **SEC-023** (`02-secure-space.md`, M0, R1): The server MUST NOT route VPN traffic to the internet (it is not an exit node).
- **SEC-060** (`02-secure-space.md`, M0, R1): p1x owns the `filter` and `nat` tables. Rule sets are loaded whole with `iptables-restore` (atomic: either all rules apply or none).
- **SEC-061** (`02-secure-space.md`, M0, R1): At install, conflicting managers MUST be handled: `ufw` active → disabled; `firewalld` active → stopped and disabled; `nftables.service` enabled → disabled (it would flush p1x rules at boot).
- **SEC-062** (`02-secure-space.md`, M0, R1): If Docker is installed, install MUST stop (exit 5) unless `--force`: Docker rewrites iptables chains and needs forwarding p1x doesn't allow.
- **SEC-063** (`02-secure-space.md`, M0, R1): Rules MUST persist across reboots via `iptables-persistent` (`/etc/iptables/rules.v4`, `rules.v6`), written only on `confirm`.
- **SEC-001** (`02-secure-space.md`, M0, R1): After a successful `p1x install`, the active profile MUST be `locked`, unless the user chose `--no-lockdown`.
- **SEC-043** (`02-secure-space.md`, M0, R1): VPN → internet (SEC-023).
- **SEC-070** (`02-secure-space.md`, M0, R1): IPv6: `INPUT DROP`, `FORWARD DROP`; accept `lo`, established, all ICMPv6 (needed for neighbour discovery and path MTU), UDP 51820, and TCP 22 in `bootstrap` only (same rate limit).
- **SEC-064** (`02-secure-space.md`, M0, R1): The documentation and the install output MUST tell the user to allow **UDP 51820 inbound** in the provider's firewall / security group, and MAY suggest closing everything else there too (defence in depth). When the VPN can't be reached after install, the error MUST name this as the likely cause.
- **SEC-030** (`02-secure-space.md`, M0, R1): SSH drop-in `/etc/ssh/sshd_config.d/00-p1x.conf` (`00-` because sshd keeps the first value it reads):
- **SEC-031** (`02-secure-space.md`, M0, R1): Applied only after `sshd -t` passes; on failure the file is removed and nothing changes.
- **SEC-032** (`02-secure-space.md`, M0, R1): Install MUST only proceed with key login already working (it's how p1x connects), so disabling passwords can't lock out the installing user. `--no-ssh-hardening` skips this.
- **SEC-033** (`02-secure-space.md`, M0, R1): Once `locked`, SSH is only reachable through the VPN.
- **SEC-034** (`02-secure-space.md`, M0, R1): Kernel settings, `/etc/sysctl.d/90-p1x.conf`: `ip_forward=1`; `rp_filter=1`; `accept_redirects=0`, `send_redirects=0`, `accept_source_route=0`; `log_martians=1`; `icmp_echo_ignore_broadcasts=1`; `tcp_syncookies=1`; IPv6 `accept_redirects=0`.
- **SEC-035** (`02-secure-space.md`, M0, R1): Automatic security updates (`unattended-upgrades`) MUST be enabled.
- **SEC-050** (`02-secure-space.md`, M0, R1): The rollback timer MUST be armed before the rules change.
- **SEC-051** (`02-secure-space.md`, M0, R1): Confirmation MUST come from a **new** connection, not the one that applied the change (an existing connection survives through conntrack even if new ones are blocked).
- **SEC-052** (`02-secure-space.md`, M0, R1): Two applies in a row without confirm MUST roll back to the last **confirmed** rules.
- **SEC-053** (`02-secure-space.md`, M0, R1): Rules MUST be written for boot only on confirm.
- **SEC-054** (`02-secure-space.md`, M0, R1): The timer uses a transient systemd timer (`p1x-fw-rollback`), with a background-process fallback.
- **SEC-055** (`02-secure-space.md`, M0, R1): Break-glass from the provider console: `p1x-firewall open-ssh` opens public SSH until the next apply or reboot.
