# 04 — `p1x install --remote --ssh <user>@<host>`

Prepares a server and the VPN to it, then saves it as a *remote*.

## 1. Synopsis

```
p1x install --remote --ssh <user>@<host>
            [--port 22] [--identity <ssh-key>] [--name <remote>]
            [--wg-port 51820] [--vpn-net 10.8.0.0/24] [--peer-ip 10.8.0.2]
            [--openrouter-key-from-env] [--no-lockdown] [--no-ssh-hardening]
            [--no-ssh-config] [--force] [--yes] [--dry-run]
```

`<user>` is an account with `sudo` (passwordless) or `root`: `debian` on Debian cloud images,
`ubuntu` on Ubuntu, `admin` on some providers.

## 2. Preconditions

| ID | Condition | If not met |
|---|---|---|
| INS-001 | SSH **key** login works (`BatchMode=yes`) | exit 3: "run `ssh-copy-id -p <port> <user>@<host>`" |
| INS-002 | `sudo -n true` works, or user is root | exit 3 |
| INS-003 | OS is Debian 12/13 or Ubuntu 22.04/24.04 | exit 5 (or `--force`) |
| INS-004 | CPU x86_64 or arm64; `/dev/kvm` usable | exit 5: "enable nested virtualisation or use bare metal" |
| INS-005 | ≥ 16 GB RAM (64 GB recommended), ≥ 100 GB free on `/var` | exit 5 |
| INS-006 | Kernel has WireGuard (`modprobe wireguard`) | exit 5 |
| INS-007 | No Docker (SEC-062) | exit 5 (or `--force`) |
| INS-008 | Local: `ssh`, `wireguard-tools`, `mosh` | installed by p1x (asks for sudo), or exit 2 with the command to run |

All preconditions are checked **before** anything changes on the server.

## 3. Phases

Phase A is the secure space ([02](02-secure-space.md)); its reference implementation is
[`scripts/install.sh`](../scripts/install.sh). Phase B installs the platform, over the VPN.

| # | Phase | Step | Where | Script equivalent |
|---|---|---|---|---|
| 1 | A | Local tools | laptop | `wg-local.sh deps` |
| 2 | A | Preflight (§2) | server via public SSH | `install.sh` step 1 |
| 3 | A | Device key pair (private key stays local) | laptop | `wg-local.sh keygen` |
| 4 | A | Packages, WireGuard server, sysctl, SSH hardening, firewall `bootstrap` (timer armed) | server | `p1x-server install` |
| 5 | A | New public SSH → `p1x-firewall confirm` | server | `install.sh` step 4 |
| 6 | A | Tunnel up, new SSH through VPN (retry ≤ 16 s) | laptop | `wg-local.sh up` |
| 7 | A | `locked` profile (timer armed) → new SSH via VPN → confirm; check public SSH fails | server via VPN | `p1x-server lockdown` |
| 8 | B | Copy `p1x` binary, install `p1xd` service; create API token and TLS cert; return both over SSH | server via VPN | — |
| 9 | B | Firecracker + jailer, guest kernel, golden image, `br-p1x`, dnsmasq, HAProxy | server via VPN | earlier kit `setup-host.sh` |
| 10 | B | OpenRouter key (hidden prompt or env) → p1xd; validate with one call | laptop → p1xd | — |
| 11 | — | Save profile, pin cert, token to keychain, `~/.ssh/config` block, set current | laptop | `install.sh` step 7 |

**INS-010** Phase B MUST only start after Phase A is confirmed. If Phase B fails, the secure space stays
in place and `p1x install` can be run again to finish.

**INS-011** The API token and TLS certificate fingerprint MUST be returned over the SSH session
(already authenticated and encrypted), never over plain HTTP.

## 4. Output

```
$ p1x install --remote --ssh debian@203.0.113.10
Checking this computer
  ok   ssh, wireguard-tools, mosh
Checking debian@203.0.113.10
  ok   SSH key login, sudo
  ok   Debian 12 (bookworm), x86_64, KVM
  ok   64 GB RAM, 412 GB free
  This will install WireGuard and a firewall, disable SSH passwords and close public SSH.
  Afterwards the server is reachable only through the VPN. Continue? [y/N] y
Secure space
  ok   device key created (private key stays on this computer)
  ok   WireGuard, kernel settings, SSH keys-only, automatic updates
  ok   firewall: bootstrap (WireGuard + SSH public), confirmed from a new connection
  ok   tunnel p1x0 up: 10.8.0.2 -> 10.8.0.1
  ok   firewall: locked (only UDP 51820 public), confirmed through the VPN
  ok   public SSH is closed
Platform (about 5 minutes)
  ok   p1xd running on 10.8.0.1:7070 (certificate pinned)
  ok   Firecracker + jailer, guest kernel, golden image
  ok   bridge br-p1x, DNS, MCP gateway
OpenRouter API key (stored on the server only): ********
  ok   key works
Done. Remote "203-0-113-10" saved and set as current.
  ssh p1x-203-0-113-10     mosh p1x-203-0-113-10
Next: p1x remote git
```

With `--json`, a single object on success:

```json
{ "remote": "203-0-113-10", "vpn": { "device_ip": "10.8.0.2", "server_ip": "10.8.0.1", "interface": "p1x0" },
  "firewall": "locked", "p1xd": { "version": "0.1.0", "api": "https://10.8.0.1:7070" } }
```

## 5. Idempotency and re-runs

- **INS-020** Running it again on an installed server MUST keep: server and device keys, enrolled devices,
  projects, microVMs, secrets, settings in `/etc/p1x/network.env`.
- **INS-021** It MUST repair what is missing or broken (service stopped, package removed, rules changed)
  and upgrade p1xd and the golden image if the CLI is newer.
- **INS-022** If the server is already `locked`, phase A connects through the VPN; if the VPN is down on
  this computer and public SSH is closed, it exits 3 with the hint `p1x vpn up`.
- **INS-023** A second device uses `p1x device add`, not `p1x install` (which would enrol it but warn).

## 6. Failure handling

| Failure | State left | Message / next step |
|---|---|---|
| Preflight fails | nothing changed | exit 3/5 with the reason |
| Package install fails | packages partly installed; firewall untouched | retry `p1x install` |
| New public SSH fails after bootstrap firewall | rolls back to previous rules within 180 s | "firewall rolled back; check provider console" |
| No handshake / no SSH through VPN | bootstrap confirmed, public SSH still open | "allow UDP 51820 inbound in your provider's firewall", exit 3 |
| New SSH via VPN fails after lockdown | rolls back to bootstrap within 180 s | exit 1 with log path |
| Phase B fails | secure space ready and locked | re-run `p1x install`; it resumes at phase B |

**INS-030** Server-side steps log to `/var/log/p1x/install.log`; on failure, the CLI shows the failing
step, the last 20 log lines, and the retry command.

## 7. Uninstall

`p1x remote remove <name> [--purge-server]`: removes the local profile, keys, `~/.ssh/config` block and
tunnel. With `--purge-server` (asks to type the name): stops microVMs, removes p1xd, WireGuard and p1x
rules, re-opens public SSH **first** (rollback protocol), then deletes `/var/lib/p1x`.

## 8. Acceptance

| ID | Test |
|---|---|
| INS-T1 | Fresh Debian 12 VM with KVM: install completes in < 10 min; `p1x doctor` all green |
| INS-T2 | Run again: completes, reports "already up to date", changes nothing (compare rules, keys, peer list) |
| INS-T3 | Provider blocks UDP 51820: install stops at step 6 with the provider hint; public SSH still works |
| INS-T4 | Cut the laptop's network during step 7: server back to `bootstrap` within 180 s; re-run finishes |
| INS-T5 | Server without KVM: exit 5 before any change (verify no packages installed) |
| INS-T6 | Docker installed: exit 5; with `--force`, warning then success |
