# Scripts: the secure space

These scripts are the reference implementation of milestone **M0** (see
[`specs/13-roadmap-decisions.md`](../specs/13-roadmap-decisions.md)): a private, encrypted space
between the user's computer and their server. `p1x install` (M1) runs the same steps, then
installs the platform on top.

| File | Runs on | What it does |
|---|---|---|
| `install.sh` | user's computer | Orchestrates everything below, over SSH. Start here. |
| `local/wg-local.sh` | user's computer | Installs WireGuard and mosh, creates the computer's key, brings the tunnel up. |
| `server/p1x-server` | server (root) | Installs packages, WireGuard server, kernel settings, SSH hardening, firewall. Manages peers. |
| `server/p1x-firewall` | server (root) | The firewall (iptables + ip6tables): `bootstrap` and `locked` profiles, atomic apply, automatic rollback. |
| `tests/mock-install-test.sh` | anywhere | Runs `install.sh` end to end against fake `ssh`/`wg`. No server needed. |
| `tests/firewall-netns-test.sh` | Linux, root | Applies the firewall for real in a throw-away network namespace. |

## Quick start

```bash
# On your computer. The server: Debian 12/13 or Ubuntu 22.04/24.04, key login, passwordless sudo.
# Your provider's firewall / security group must allow UDP 51820 inbound.
./install.sh --ssh debian@203.0.113.10
```

Result:

```
this computer 10.8.0.2  --WireGuard udp/51820-->  10.8.0.1  server
public ports on the server: UDP 51820 only
ssh p1x-203-0-113-10        # SSH through the VPN
mosh p1x-203-0-113-10       # mosh through the VPN
```

## Safety: you can't lock yourself out

Every firewall change is applied with `p1x-firewall apply`, which **first** schedules an automatic
rollback (180 s) and only then changes the rules. `install.sh` opens a **new** connection to prove
access still works and only then runs `p1x-firewall confirm`. If anything breaks (VPN blocked by the
provider, laptop crash, network drop), the server goes back to the previous rules by itself.

Break-glass (from the provider's web console): `sudo p1x-firewall open-ssh`.

## Options

```
./install.sh --ssh <user>@<host> [--port 22] [--identity ~/.ssh/key] [--name <remote>]
             [--wg-port 51820] [--peer-ip 10.8.0.2] [--no-lockdown] [--no-ssh-hardening]
             [--no-ssh-config] [--yes]
```

Add a second device (on the new device, then on a device that has access):

```bash
./local/wg-local.sh deps && ./local/wg-local.sh keygen --remote prod     # prints the new public key
ssh p1x-prod sudo p1x-server add-peer --name desktop --pubkey <key> --ip 10.8.0.3
./local/wg-local.sh up --remote prod --server-pubkey <server key> --endpoint <host>:51820 --address 10.8.0.3/24
```

Remove a device: `ssh p1x-prod sudo p1x-server remove-peer --name desktop`.

## Tests

```bash
bash tests/mock-install-test.sh          # PASS: install.sh mock end-to-end
sudo bash tests/firewall-netns-test.sh   # PASS: firewall profiles, atomic apply, confirm, automatic rollback
shellcheck install.sh local/wg-local.sh server/p1x-server server/p1x-firewall tests/*.sh
```

Not yet tested on a real server: first real run should be on a disposable instance.
