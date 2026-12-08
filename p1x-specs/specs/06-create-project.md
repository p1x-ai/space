# 06 — `p1x create project <name> --with=<roles>`

Creates a namespace for a project, with one microVM per role.

## 1. Synopsis

```
p1x create project <name> --with=<role>[,<role>...]
    [--repo <role>=<owner/repo>]...                 # one repository per role
    [--monorepo <owner/repo> [--path <role>=<dir>]...]
    [--new-repo <role>]...                          # create an empty repository on the provider
    [--size <role>=small|medium|large]...
    [--preset balanced|fast|quality|cheap]
    [--model <assistant>=<tier|openrouter-slug>]...  # planner, builder, reviewer, tester, ... (see 14)
    [--keep-on-error] [--yes] [--json]
```

Example: `p1x create project crm --with=front,api,agent,billing`

## 2. Names and addresses

| Thing | Rule | Example |
|---|---|---|
| Project name | `[a-z][a-z0-9-]{1,19}`, unique on the remote | `crm` |
| Roles | `front`, `api`, `agent`, or custom `[a-z][a-z0-9]{1,11}`; 1 to 8 roles; no duplicates | `billing` |
| Namespace | `project-<name>` | `project-crm` |
| Subnet | `10.9.<n>.0/24`, lowest free *n* in 1…254 | `10.9.1.0/24` |
| Gateway | `10.9.<n>.1` on `br-p1x` | `10.9.1.1` |
| microVM | `vm-project-<name>-<role>` | `vm-project-crm-billing` |
| Address | `front` .11, `api` .12, `agent` .13, custom roles .14, .15, … in `--with` order | `10.9.1.14` |
| DNS | `<role>.project-<name>.internal` | `billing.project-crm.internal` |
| MCP route | `/project-<name>/<role>/mcp` on the gateway `10.8.0.1:8080` | `/project-crm/billing/mcp` |

- **PRJ-001** Invalid names or roles: exit 2, the message gives the rule. Existing project: exit 6.
- **PRJ-002** Fixed roles keep their address even when others are absent (`--with=api` → api is `.12`).

## 3. Roles and sizes

| Role | Meant for |
|---|---|
| `front` | user interface code (web, mobile) |
| `api` | back-end code |
| `agent` | the project's own AI agents, prompts, tools |
| custom | any other part (billing, data, infra…) |

All roles run the same image; the role only sets name, address, repository and defaults.
Every microVM gets the same team of assistants (planner, builder, reviewer, …), configured per
project or per role: see [14 — Assistants and models](14-assistants-models.md).

| Size | vCPU | RAM | Disk |
|---|---|---|---|
| small | 2 | 4 GB | 20 GB |
| medium (default) | 4 | 16 GB | 40 GB |
| large | 8 | 32 GB | 80 GB |

**PRJ-003** Disks are sparse and guest RAM is only used when touched. p1xd MUST refuse a create that
would exceed `max_committed_ram` (default 1.5 × host RAM) and say which sizes to lower.

## 4. Repositories

**PRJ-010** For each role without `--repo`, `--monorepo` or `--new-repo`, on a TTY, p1x prompts:

```
? Repository for crm/front:   > acme/crm-web          (type to filter your repositories)
                                (create new) acme/crm-front
                                (empty: no remote)
```

The list comes from p1xd (`GET /v1/git/repos`), which calls the provider with the stored credentials.

- **PRJ-011** `--monorepo`: every role clones the same repository; `--path <role>=<dir>` sets the directory
  OpenCode works in. One deploy key per microVM still applies.
- **PRJ-012** `--new-repo`: p1xd creates a private, empty repository named `<name>-<role>`.
- **PRJ-013** Without a TTY, every role MUST have a repository flag, or the command exits 2 listing the
  missing roles.

## 5. What happens

```mermaid
sequenceDiagram
  participant C as p1x CLI
  participant D as p1xd
  participant F as Firecracker (jailer)
  participant G as Git host
  C->>D: POST /v1/projects {name, roles, repos, sizes, models}
  D->>D: validate; reserve subnet + addresses (one transaction)
  D-->>C: 202 + operation id
  D->>D: namespace: gateway 10.9.n.1, DNS records, HAProxy routes
  par for each role
    D->>G: add deploy key (or create repository)
    D->>F: copy golden image, write config, start
    F-->>D: booted; MMDS serves identity, keys, settings
    D->>D: wait until ready (repo cloned, OpenCode and MCP server up)
  end
  D-->>C: events: one line per microVM, then done
```

- **PRJ-020** All microVMs of a project are created in parallel.
- **PRJ-021** On failure, everything created for this project is removed (microVMs, deploy keys, new
  repositories, DNS, routes, subnet) unless `--keep-on-error`. The error names the failing role and why.
- **PRJ-022** The operation continues if the CLI disconnects: `p1x project show crm` shows progress, and
  the CLI can re-attach to `/v1/events`.

## 6. Output

```
$ p1x create project crm --with=front,api,agent,billing
? Repository for crm/front:    > acme/crm-web
? Repository for crm/api:      > acme/crm-api
? Repository for crm/agent:    > acme/crm-agents
? Repository for crm/billing:  > (create new) acme/crm-billing
Creating namespace project-crm (10.9.1.0/24)
  ok   vm-project-crm-front    10.9.1.11  medium  acme/crm-web
  ok   vm-project-crm-api      10.9.1.12  medium  acme/crm-api
  ok   vm-project-crm-agent    10.9.1.13  medium  acme/crm-agents
  ok   vm-project-crm-billing  10.9.1.14  medium  acme/crm-billing (new)
Done in 41 s.
Next: p1x connect crm/api            (terminal)
      p1x connect crm/api --mcp      (use it from your local AI tool)
```

`--json`: the project object of the API ([10](10-api.md)), with each microVM.

## 7. Related commands

| Command | Effect |
|---|---|
| `p1x project list` | name, namespace, subnet, roles, state summary |
| `p1x project show <name>` | details, microVMs, repositories, models, last activity |
| `p1x project add-role <name> <role> [--repo …] [--size …]` | adds one microVM (next free custom address) |
| `p1x project delete <name>` | type-the-name confirmation; stops and removes microVMs, deploy keys, DNS, routes; disks kept 7 days in `/var/lib/p1x/trash/` unless `--purge` |

## 8. Performance and acceptance

| ID | Target / test |
|---|---|
| PRJ-P1 | 3 roles, repositories < 500 MB: ready in < 2 minutes |
| PRJ-P2 | Golden image copied with reflinks when the filesystem supports them |
| PRJ-T1 | `--with=front,api,agent`: microVMs at .11/.12/.13, repositories cloned, listed by `p1x connect` |
| PRJ-T2 | Custom role `billing` gets .14 and DNS `billing.project-crm.internal` |
| PRJ-T3 | A second project gets `10.9.2.0/24`; from `crm/api`, `10.9.2.12` is unreachable (SEC-041) |
| PRJ-T4 | Deploy-key creation fails for one repository: nothing of the project remains, exit 4 |
| PRJ-T5 | Kill the CLI during creation; `p1x project show crm` shows the finished project |
