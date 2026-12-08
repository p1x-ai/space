# 00 — Overview

## 1. Problem

AI coding agents are most useful when they can run code, tests and tools freely. Doing that on a
laptop is slow and risky: agents can reach personal files, the laptop's network, and every secret on it.
Running them on a server is better, but setting up a server securely (VPN, firewall, SSH, isolation,
Git access) takes days and is easy to get wrong.

## 2. Goal

`p1x` gives one developer a **secure space** on a server they own, in five commands, and a fast way
back into it every day:

| Step | Command | Outcome |
|---|---|---|
| 1 | `brew install <org>/tap/p1x` (or npm, npx, git clone) | The tool is on the laptop. |
| 2 | `p1x install --remote --ssh debian@203.0.113.10` | The server is set up; a WireGuard VPN joins it to the laptop; the server's only public port is UDP 51820. |
| 3 | `p1x remote git` | The server can reach the user's Git repositories, with the least access needed. |
| 4 | `p1x create project crm --with=front,api,agent` | One isolated microVM per part of the project, each with its repository and an AI agent (OpenCode). |
| 5 | `p1x connect` | A list of microVMs with *last used* and *last task*, plus the server itself. Three kinds of connection: **terminal** (Enter: the agent in a terminal), **MCP** (`m`: drive the remote OpenCode instance from a local AI tool), **host** (admin shell on the server). |

## 3. Users

- **Primary:** a developer (solo or freelance) who owns or rents a Linux server and wants AI agents
  to work on several projects, from a laptop, including on weak connections.
- **Secondary (later):** a small team sharing one server (out of scope for v1).

## 4. Principles

1. **Private by default.** Nothing on the server is public except the VPN port. (See [02](02-secure-space.md).)
2. **Nothing to edit by hand.** Every setting has a sensible default and a command to change it.
3. **Safe to retry.** Every command can be run again; it repairs instead of duplicating.
4. **Can't lock yourself out.** Network changes roll back by themselves unless access is proven.
5. **Least privilege.** Each microVM gets only its own repository and only the network it needs.
6. **Observable.** Every model call is logged; every agent change is a Git commit on a branch.

## 5. Scope

### In scope (v1)

- One server per *remote*; several remotes per laptop; several devices per user (laptop, desktop).
- Server: Debian 12/13, Ubuntu 22.04/24.04; x86_64 or arm64; KVM available.
- Laptop: macOS 13+, Linux (Debian/Ubuntu, Fedora, Arch). Windows via WSL2 only.
- Git hosts: GitHub, GitLab, Bitbucket, any host over SSH.
- Models through OpenRouter (frontier model to plan, Cerebras-served model to execute).

### Out of scope (v1)

- Several users sharing one server (accounts, permissions).
- Servers without KVM (no nested virtualisation).
- A web interface.
- Managing the server's provider (creating instances, DNS records, provider firewalls).

## 6. Success measures

| Measure | Target |
|---|---|
| Time from nothing to first `p1x connect` (server ready) | < 20 minutes |
| `p1x install` duration | < 10 minutes |
| Public attack surface after install | UDP 51820 only (verified by an external scan) |
| `p1x connect` list display | < 1 second |
| Connect to a running microVM | < 3 seconds |
| Connect to a stopped microVM (cold start) | < 10 seconds |
| Lock-outs caused by `p1x` | 0 (rollback protocol, [02 §8](02-secure-space.md#8-applying-changes-safely-rollback-protocol)) |

## 7. Documents

See the [README](../README.md) for the list and the fixed values (addresses, ports, names) shared by
all documents.
