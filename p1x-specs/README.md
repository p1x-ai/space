# p1x — specifications

`p1x` is a command-line tool that gives a developer a **private, secure space** on their own server,
where AI coding agents work on their projects inside isolated microVMs.

```bash
brew install <org>/tap/p1x                      # or npm, npx, git clone
p1x install --remote --ssh debian@203.0.113.10  # server + VPN + firewall
p1x remote git                                  # Git access: local credentials or a token
p1x create project crm --with=front,api,agent   # one microVM per role
p1x connect                                     # pick a microVM, press Enter
```

Status: **draft v0.1** — December 2026.

## Contents

| # | Document | About |
|---|---|---|
| 00 | [Overview](specs/00-overview.md) | Goal, users, the five-command journey, scope |
| 01 | [Architecture](specs/01-architecture.md) | Components, where they run, trust boundaries, data flows |
| 02 | [Secure space](specs/02-secure-space.md) | VPN, firewall (iptables), SSH, threat model, lockdown with rollback |
| 03 | [CLI conventions](specs/03-cli-conventions.md) | Grammar, flags, output, prompts, config files, exit codes |
| 04 | [`p1x install`](specs/04-install.md) | Preparing a server and the VPN |
| 05 | [`p1x remote git`](specs/05-remote-git.md) | Git access: detection, tokens, deploy keys, policies |
| 06 | [`p1x create project`](specs/06-create-project.md) | Namespaces, roles, microVMs |
| 07 | [`p1x connect`](specs/07-connect.md) | The microVM list and connecting |
| 08 | [p1xd daemon](specs/08-p1xd-daemon.md) | The server-side service: jobs, storage, activity |
| 09 | [microVMs](specs/09-microvm.md) | Image, boot, services, isolation |
| 10 | [API](specs/10-api.md) | p1xd HTTP API (full contract: [`api/p1xd.openapi.yaml`](api/p1xd.openapi.yaml)) |
| 11 | [Packaging and release](specs/11-packaging-release.md) | brew, npm, npx, git clone, versions |
| 12 | [Testing and acceptance](specs/12-testing-acceptance.md) | Test levels and the acceptance test |
| 13 | [Roadmap and decisions](specs/13-roadmap-decisions.md) | Milestones, decisions, open questions |
| 14 | [Assistants and models](specs/14-assistants-models.md) | Planner, builder, reviewer, tester, explorer, debugger, documenter; model tiers, pipeline, routing, budgets |
| — | [Glossary](specs/glossary.md) | Terms used everywhere |

**Scripts** — [`scripts/`](scripts/README.md): the working secure-space installer (milestone M0):
`install.sh` (run on the user's computer), the server side (`p1x-server`, `p1x-firewall`),
WireGuard for the user's computer (`wg-local.sh`), and their tests.

## Conventions

- **MUST**, **MUST NOT**, **SHOULD**, **MAY** are used as in RFC 2119.
- Requirements have IDs (`SEC-012`, `INS-004`, …). Tests and code refer to them.
- Examples use the documentation address `203.0.113.10`, the user `debian`, the project `crm`.
- `<org>` is the GitHub organisation, not chosen yet.

## Fixed values used across documents

| Item | Value |
|---|---|
| VPN network | `10.8.0.0/24` — server `10.8.0.1`, devices `10.8.0.2`–`.254` |
| WireGuard | interface `p1x0` (both sides), UDP `51820` |
| microVM network | `10.9.0.0/16` — namespace *n* is `10.9.n.0/24`, host gateway `10.9.n.1` |
| microVM addresses | `front` .11, `api` .12, `agent` .13, custom roles .14 and up |
| Bridge | `br-p1x` |
| p1xd API | `https://10.8.0.1:7070` |
| MCP gateway (HAProxy) | `http://10.8.0.1:8080/project-<name>/<role>/mcp` → the microVM's OpenCode instance; local tools use `p1x mcp <name>/<role>` |
| Assistants (OpenCode agents) | planner `frontier`, builder `fast` (Cerebras), reviewer `frontier` (other family), tester `mid`, explorer `small`, debugger `frontier`, documenter `mid`, small model `small` |
| Connection kinds | terminal (mosh → OpenCode), MCP (local AI tool → remote OpenCode), host (admin shell on the server) |
| Names | namespace `project-<name>`, microVM `vm-project-<name>-<role>`, short form `<name>/<role>` |
| DNS | `<role>.project-<name>.internal` |
