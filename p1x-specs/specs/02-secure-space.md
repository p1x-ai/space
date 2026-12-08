# 02 — The secure space (VPN, firewall, SSH)

The **secure space** is the private network between a user's devices and their server. It is created
by `p1x install` (reference implementation: [`scripts/`](../scripts/README.md)) and is the base every
other feature relies on.

## 1. Goals

1. From the internet, the server shows **one** open port: UDP 51820 (WireGuard). WireGuard does not
   answer unauthenticated packets, so the server looks closed to a scanner.
2. Only **enrolled devices** (each with its own key) can reach the server and its microVMs.
3. Traffic between a device and the server is **encrypted and authenticated** end to end, on any network.
4. A **compromised microVM** can't reach the user's devices, other projects, or host services.
5. A mistake while changing the firewall **can't lock the user out**.

## 2. Threat model

| Threat | Example | Controls |
|---|---|---|
| Internet scanning and brute force | SSH password guessing bots | Only UDP 51820 public (SEC-001); SSH keys only (SEC-030); rate limit during bootstrap (SEC-012) |
| Untrusted local network | café WiFi, hotel, 4G | WireGuard encryption (SEC-020); split tunnel leaves other traffic untouched |
| Stolen or lost laptop | | Per-device keys, revocable with `remove-peer` (SEC-024); keys in files `0600`/keychain |
| Compromised microVM | agent runs a malicious package; prompt injection | No route to VPN devices or other namespaces (SEC-040, SEC-041); egress limited to TCP 22/80/443 (SEC-042); jailer (see [09](09-microvm.md)) |
| Lateral movement between projects | CRM agent reads prospection code | One subnet per namespace, routed through the host, dropped (SEC-041) |
| Operator error | wrong firewall rule over SSH | Atomic apply + automatic rollback + confirm from a new connection (SEC-050…SEC-055) |
| Conflicting firewall software | ufw, firewalld, Docker | Detected and disabled, or install stops (SEC-060…SEC-063) |
| Server provider | can read disks | Out of scope; secrets encrypted at rest only against disk/backup leaks ([08](08-p1xd-daemon.md)) |

## 3. Topology

```
 user's devices                         server
 ┌──────────────────┐   UDP 51820    ┌───────────────────────────────────────────┐
 │ laptop 10.8.0.2  │◀═════════════▶│ p1x0 10.8.0.1   p1xd :7070  HAProxy :8080 │
 │ desktop 10.8.0.3 │   WireGuard   │                  dnsmasq :53               │
 └──────────────────┘               │ br-p1x  10.9.1.1 ─ project-crm  .11 .12 .13│
   split tunnel:                     │         10.9.2.1 ─ project-pros .11 .12 .13│
   10.8.0.0/24, 10.9.0.0/16          └───────────────────────┬───────────────────┘
                                                             │ NAT, TCP 22/80/443
                                                             ▼ internet (Git, OpenRouter, packages)
```

## 4. Address plan

| Network | Range | Notes |
|---|---|---|
| VPN | `10.8.0.0/24` | server `.1`; devices `.2`–`.254` in enrolment order |
| microVMs | `10.9.0.0/16` | namespace *n* = `10.9.n.0/24`, *n* = 1…254, lowest free first |
| Namespace gateway | `10.9.n.1` | on `br-p1x`, added when the namespace is created |
| microVM | `10.9.n.11` front, `.12` api, `.13` agent, `.14`+ custom | |

**SEC-002** The ranges MUST be configurable at install (`--vpn-net`), and the CLI MUST warn when a
local interface already uses an address in them (route clash).

## 5. WireGuard

| Item | Value |
|---|---|
| Interface | `p1x0` on the server; `p1x0`, `p1x1`, … on a device (one per remote) |
| Port | UDP 51820 (`--wg-port`) |
| Server config | `/etc/wireguard/p1x0.conf` (0600); key `/etc/wireguard/p1x0.key` (0600) |
| Device config | Linux `/etc/wireguard/p1xN.conf`; macOS `$(brew --prefix)/etc/wireguard/p1xN.conf` (0600) |
| Device key | `~/.config/p1x/wg/<remote>.key` (0600) |
| Device `AllowedIPs` | `10.8.0.0/24, 10.9.0.0/16` (split tunnel) |
| Keepalive | `PersistentKeepalive = 25` on devices (keeps NAT mappings open on 4G) |
| DNS | not pushed; the device's DNS is untouched |

Requirements:

- **SEC-020** All traffic between a device and the server, other than UDP 51820 itself, MUST go through WireGuard.
- **SEC-021** Each device MUST generate its own key pair locally. Private keys MUST NOT leave the device.
- **SEC-022** The server MUST accept a device only after its public key is added with `p1x-server add-peer`
  (or `p1x device add`), with a fixed `/32` address.
- **SEC-023** The server MUST NOT route VPN traffic to the internet (it is not an exit node).
- **SEC-024** `p1x device remove <name>` (`p1x-server remove-peer`) MUST revoke a device immediately (live `wg set … remove`) and persistently.
- **SEC-025** Key rotation: `p1x device rotate` creates a new key, enrols it, proves access through it, then removes the old key.

## 6. Firewall

### 6.1 Ownership and technology

- p1x uses the **iptables** command set (`iptables`, `ip6tables`, `iptables-restore`). On Debian 12+ and
  Ubuntu 22.04+ these are `iptables-nft`: the rules live in the kernel's nftables.
- **SEC-060** p1x owns the `filter` and `nat` tables. Rule sets are loaded whole with `iptables-restore`
  (atomic: either all rules apply or none).
- **SEC-061** At install, conflicting managers MUST be handled: `ufw` active → disabled; `firewalld`
  active → stopped and disabled; `nftables.service` enabled → disabled (it would flush p1x rules at boot).
- **SEC-062** If Docker is installed, install MUST stop (exit 5) unless `--force`: Docker rewrites
  iptables chains and needs forwarding p1x doesn't allow.
- **SEC-063** Rules MUST persist across reboots via `iptables-persistent` (`/etc/iptables/rules.v4`, `rules.v6`),
  written only on `confirm`.

### 6.2 Profiles

| Profile | Public (internet) | When |
|---|---|---|
| `bootstrap` | UDP 51820; TCP 22 (rate-limited: 10 new connections / 60 s / source) ; ICMP echo (5/s) | During install, until SSH through the VPN is proven |
| `locked` | UDP 51820; ICMP echo (5/s) | Normal state after install |

**SEC-001** After a successful `p1x install`, the active profile MUST be `locked`, unless the user
chose `--no-lockdown`.

### 6.3 IPv4 rules (both profiles)

Default policies: `INPUT DROP`, `FORWARD DROP`, `OUTPUT ACCEPT`.

| Chain | Match | Action | Why |
|---|---|---|---|
| INPUT | `-i lo` | ACCEPT | local services |
| INPUT | conntrack `ESTABLISHED,RELATED` | ACCEPT | replies |
| INPUT | conntrack `INVALID` | DROP | |
| INPUT | `-i p1x0 -s 10.8.0.0/24` | → P1X-IN-VPN | enrolled devices |
| INPUT | `-i br-p1x -s 10.9.0.0/16` | → P1X-IN-VM | microVMs |
| INPUT | `-i <public>` | → P1X-IN-PUBLIC | internet |
| P1X-IN-PUBLIC | udp 51820 | ACCEPT | WireGuard |
| P1X-IN-PUBLIC | icmp echo-request, limit 5/s burst 10 | ACCEPT | reachability checks (`ALLOW_PUBLIC_PING=0` to drop) |
| P1X-IN-PUBLIC | tcp 22, *bootstrap only*, `recent` 10/60 s | ACCEPT | SSH during install |
| P1X-IN-VPN | tcp 22, udp 60000:61000 | ACCEPT | SSH, mosh to the host |
| P1X-IN-VPN | tcp 7070, tcp 8080 | ACCEPT | p1xd API, MCP gateway |
| P1X-IN-VPN | tcp/udp 53, icmp echo | ACCEPT | DNS, ping |
| P1X-IN-VM | tcp/udp 53 | ACCEPT | DNS only — microVMs can't reach p1xd, SSH or HAProxy |
| FORWARD | conntrack `ESTABLISHED,RELATED` | ACCEPT | replies |
| FORWARD | conntrack `INVALID` | DROP | |
| P1X-FWD | `p1x0 → br-p1x`, tcp 22, 4096; udp 60000:61000; icmp echo | ACCEPT | devices to microVMs: SSH, OpenCode, mosh |
| P1X-FWD | `br-p1x → <public>`, tcp 22, 80, 443; icmp echo | ACCEPT | microVM egress: Git, HTTPS (OpenRouter, packages) |
| nat POSTROUTING | `-s 10.9.0.0/16 -o <public>` | MASQUERADE | microVMs to internet |

Everything else is dropped, in particular:

- **SEC-040** microVM → VPN devices (no `br-p1x → p1x0` rule).
- **SEC-041** microVM → another namespace: namespaces are different `/24`s, so their traffic is routed
  by the host and hits `FORWARD` (`br-p1x → br-p1x`), which has no accept rule. microVMs of the **same**
  namespace talk directly on the bridge (front ↔ api ↔ agent).
- **SEC-042** microVM egress other than TCP 22/80/443 (`VM_EGRESS_TCP`, configurable; empty = all TCP).
- **SEC-043** VPN → internet (SEC-023).

### 6.4 IPv6

The private networks are IPv4 only. **SEC-070** IPv6: `INPUT DROP`, `FORWARD DROP`; accept `lo`,
established, all ICMPv6 (needed for neighbour discovery and path MTU), UDP 51820, and TCP 22 in
`bootstrap` only (same rate limit).

### 6.5 Settings file

`/etc/p1x/network.env` — read by `p1x-firewall` and `p1x-server`:

```bash
PUB_IF=eth0                 # detected from the default route at install
WG_IF=p1x0
WG_PORT=51820
VPN_NET=10.8.0.0/24
VM_BRIDGE=br-p1x
VM_NET=10.9.0.0/16
VM_EGRESS_TCP="22,80,443"
SSH_PORT=22
P1XD_PORT=7070
MCP_PORT=8080
MOSH_PORTS=60000:61000
ALLOW_PUBLIC_PING=1
```

### 6.6 Provider firewalls

**SEC-064** The documentation and the install output MUST tell the user to allow **UDP 51820
inbound** in the provider's firewall / security group, and MAY suggest closing everything else there too
(defence in depth). When the VPN can't be reached after install, the error MUST name this as the
likely cause.

## 7. SSH and kernel hardening

**SEC-030** SSH drop-in `/etc/ssh/sshd_config.d/00-p1x.conf` (`00-` because sshd keeps the first value it reads):

```
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin prohibit-password
PermitEmptyPasswords no
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
```

- **SEC-031** Applied only after `sshd -t` passes; on failure the file is removed and nothing changes.
- **SEC-032** Install MUST only proceed with key login already working (it's how p1x connects), so
  disabling passwords can't lock out the installing user. `--no-ssh-hardening` skips this.
- **SEC-033** Once `locked`, SSH is only reachable through the VPN.

**SEC-034** Kernel settings, `/etc/sysctl.d/90-p1x.conf`: `ip_forward=1`; `rp_filter=1`;
`accept_redirects=0`, `send_redirects=0`, `accept_source_route=0`; `log_martians=1`;
`icmp_echo_ignore_broadcasts=1`; `tcp_syncookies=1`; IPv6 `accept_redirects=0`.

**SEC-035** Automatic security updates (`unattended-upgrades`) MUST be enabled.

## 8. Applying changes safely (rollback protocol)

Every firewall change follows this protocol, implemented by `p1x-firewall apply` / `confirm`:

```mermaid
sequenceDiagram
  participant L as p1x (laptop)
  participant S as server
  L->>S: p1x-firewall apply locked  (over an existing connection)
  S->>S: render + iptables-restore --test (abort if invalid, nothing changed)
  S->>S: save current rules (last confirmed state)
  S->>S: arm rollback timer (180 s)  ← BEFORE changing anything
  S->>S: iptables-restore (atomic)
  L->>S: NEW connection (proves the new rules allow access)
  alt new connection works
    L->>S: p1x-firewall confirm
    S->>S: cancel timer, write /etc/iptables/rules.v4|v6
  else no confirm within 180 s (laptop crashed, VPN blocked…)
    S->>S: restore saved rules
  end
```

- **SEC-050** The rollback timer MUST be armed before the rules change.
- **SEC-051** Confirmation MUST come from a **new** connection, not the one that applied the change
  (an existing connection survives through conntrack even if new ones are blocked).
- **SEC-052** Two applies in a row without confirm MUST roll back to the last **confirmed** rules.
- **SEC-053** Rules MUST be written for boot only on confirm.
- **SEC-054** The timer uses a transient systemd timer (`p1x-fw-rollback`), with a background-process fallback.
- **SEC-055** Break-glass from the provider console: `p1x-firewall open-ssh` opens public SSH until the next apply or reboot.

Install sequence:

```mermaid
sequenceDiagram
  participant L as laptop
  participant S as server (public IP)
  participant V as server (10.8.0.1 via VPN)
  L->>S: preflight (key login, sudo)
  L->>L: generate device key
  L->>S: p1x-server install --peer-pubkey … (bootstrap profile, timer armed)
  L->>S: new SSH → p1x-firewall confirm
  L->>L: bring WireGuard up
  L->>V: new SSH through VPN (retry ≤ 16 s)
  L->>V: p1x-server lockdown (locked profile, timer armed)
  L->>V: new SSH through VPN → p1x-firewall confirm
  L->>S: SSH on public IP must now fail (reported)
```

## 9. Devices (multi-device)

| Command (CLI) | Script equivalent | Effect |
|---|---|---|
| `p1x device add <name>` | `wg-local.sh keygen` on the new device + `p1x-server add-peer` | Enrols a device at the next free address. The CLI prints a one-time enrolment code for the new device. |
| `p1x device list` | `wg show p1x0` | Name, address, last handshake. |
| `p1x device remove <name>` | `p1x-server remove-peer` | Revokes immediately. |
| `p1x device rotate` | | New key for this device (SEC-025). |

## 10. Checks (`p1x doctor`)

| Check | Pass when |
|---|---|
| Tunnel | latest handshake < 3 min |
| p1xd reachable | `GET /v1/health` through the VPN |
| Firewall profile | `locked`, no pending rollback |
| Public surface | p1xd reports listening sockets bound to public addresses: none except WireGuard |
| Time | server clock within 2 s (TLS and logs) |
| Updates | unattended-upgrades enabled, no reboot pending > 7 days |

## 11. Acceptance

| ID | Test | Expected |
|---|---|---|
| SEC-T1 | From outside: `nmap -Pn -sT -p- <ip>` | all TCP filtered |
| SEC-T2 | From outside: `nmap -sU -p 51820 <ip>` | open\|filtered |
| SEC-T3 | Kill the laptop's network during lockdown | server back to previous profile within 180 s |
| SEC-T4 | From a microVM: connect to 10.8.0.2 (device), 10.9.2.12 (other namespace), 10.9.1.1:7070 (p1xd) | all time out |
| SEC-T5 | From a microVM: `curl https://openrouter.ai`, `git ls-remote git@github.com:…` | work |
| SEC-T6 | From a microVM: outbound TCP 25 / 6667 | time out |
| SEC-T7 | `p1x device remove laptop` then ping 10.8.0.1 from that laptop | fails at once |
| SEC-T8 | Reboot the server | `locked` rules and WireGuard back before SSH is needed |
| SEC-T9 | `ssh -o PubkeyAuthentication=no user@10.8.0.1` | `Permission denied (publickey)` |

Automated pieces: [`scripts/tests/firewall-netns-test.sh`](../scripts/tests/firewall-netns-test.sh) (profiles,
atomic apply, rollback, isolation rules), [`scripts/tests/mock-install-test.sh`](../scripts/tests/mock-install-test.sh)
(install order, two confirmations, lockdown over the VPN).
