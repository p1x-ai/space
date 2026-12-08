# 05 — `p1x remote git`

Chooses how the server and its microVMs reach the user's Git repositories.

## 1. Synopsis

```
p1x remote git [--provider github|gitlab|bitbucket|ssh] [--host <git-host>]
               [--auth deploy-keys|token|ssh-key] [--token-from-env <VAR>]
               [--identity "<name> <email>"] [--branch-prefix agent/] [--protected main,master]
               [--push pr|branches|never] [--apply-to-all] [--yes]
p1x remote git --show        # current settings (never prints secrets)
```

## 2. Flow

```mermaid
flowchart TD
  A[Pick provider] --> B[Look for local credentials]
  B -->|found| C{Use one?}
  B -->|none| D[Ask for a token: show link + scopes]
  C -->|yes| E[Validate against provider API]
  C -->|no| D
  D --> E
  E -->|ok| F[Choose access mode for microVMs]
  E -->|fail| X[exit 4: names missing scope or repo]
  F --> G[Git options: identity, prefix, protected, push]
  G --> H[Send to p1xd, stored encrypted]
```

### 2.1 Local detection

**GIT-001** p1x MUST look for these, in order, without sending anything:

| Source | Command | Gives |
|---|---|---|
| GitHub CLI | `gh auth token --hostname <host>` | token |
| GitLab CLI | token for `<host>` in `glab`'s config (`~/.config/glab-cli/config.yml`) | token |
| Git credential helper | `printf 'protocol=https\nhost=<host>\n\n' \| git credential fill` | username + token/password |
| SSH agent | `ssh-add -L` | public keys (for `--auth ssh-key`) |

**GIT-002** The user MUST choose explicitly before any credential leaves the computer. The prompt shows
the source and the account name, never the secret.

### 2.2 Asking for a token

**GIT-003** When nothing usable is found (or the user declines), p1x shows the exact page and the
permissions to grant, then reads the token with hidden input (or `--token-from-env`).

| Provider | Where | Permissions needed |
|---|---|---|
| GitHub (fine-grained token) | Settings → Developer settings → Fine-grained tokens | Repository access: the chosen repos. Permissions: **Contents** read/write, **Pull requests** read/write, **Administration** read/write (only for `deploy-keys`), **Metadata** read |
| GitHub (classic) | Settings → Developer settings → Tokens (classic) | `repo` |
| GitLab | User settings → Access tokens | `api` (or `read_repository` + `write_repository` without PRs/deploy keys) |
| Bitbucket Cloud | Account settings → API tokens | repository read/write/admin, pull requests write |
| Other (SSH) | — | an SSH key with access (`--auth ssh-key`) |

### 2.3 Validation

**GIT-004** p1x MUST validate before saving, and report precisely what is missing:

| Provider | Call | Checks |
|---|---|---|
| GitHub | `GET /user`; `GET /repos/{owner}/{repo}` for each repo used later | account; `permissions.admin` / `push` |
| GitLab | `GET /api/v4/user`; `GET /api/v4/projects/:id` | account; access level ≥ Maintainer for deploy keys |
| Bitbucket | `GET /2.0/user`; `GET /2.0/repositories/{workspace}/{slug}` | account; admin for deploy keys |
| SSH | `git ls-remote <url>` from the server | read access |

## 3. Access modes for microVMs

| Mode | How a microVM gets access | Blast radius if a microVM is compromised |
|---|---|---|
| `deploy-keys` (default) | p1xd generates one ed25519 key per microVM and registers it as a **deploy key with write access on that repository only** (GitHub `POST /repos/{owner}/{repo}/keys`, GitLab `POST /projects/:id/deploy_keys`, Bitbucket `POST /2.0/repositories/{workspace}/{slug}/deploy-keys`) | one repository |
| `token` | the token is served to Git through a credential helper | every repository the token can reach |
| `ssh-key` | an existing SSH key is copied to the server | every repository the key can reach |

- **GIT-010** `deploy-keys` MUST be the default when the token allows it; otherwise p1x explains why it
  falls back to `token` and asks.
- **GIT-011** Pull requests are opened by **p1xd**, with the user's token, on behalf of a microVM. The
  token itself never enters a microVM in `deploy-keys` mode.
- **GIT-012** Deleting a project MUST remove its deploy keys from the provider.

## 4. Git options

| Option | Default | Applied as |
|---|---|---|
| Agent identity | `p1x-agent <agent@p1x.internal>` | `git config user.name/user.email` in each microVM |
| Branch prefix | `agent/` | agents create `agent/<date>-<slug>` branches |
| Protected branches | `main`, `master` | refused by a `pre-push` hook in each microVM (GIT-020) |
| Push policy | `pr`: push `agent/*` and open a pull request | `branches`: push only; `never`: commits stay in the microVM |

- **GIT-020** Each microVM MUST have a `pre-push` hook that rejects pushes to protected branches.
- **GIT-021** When the provider supports it, p1x SHOULD check that protected branches are protected on
  the provider too, and warn if not (the hook alone can be bypassed from inside a compromised microVM).

## 5. Storage

- **GIT-030** Credentials are stored by p1xd in `/var/lib/p1x/secrets/` (root only), encrypted at rest
  (AES-256-GCM, key in `/var/lib/p1x/secrets/master.key`, 0600). This protects disk images and backups,
  not a root compromise of the host.
- **GIT-031** Credentials MUST NOT be written into the golden image or any microVM disk. microVMs receive
  what they need at boot through MMDS ([09](09-microvm.md)) and keep it in memory (`tmpfs`).
- **GIT-032** `p1x remote git` again replaces the settings for **new** projects. `--apply-to-all`
  also updates existing microVMs (re-keys deploy keys if the mode changes).

## 6. Output

```
$ p1x remote git
? Git provider:  > GitHub   GitLab   Bitbucket   Other (SSH)
Looking for credentials on this computer...
  found  gh CLI, logged in as <user>
  found  SSH key in agent (ed25519)
? Use:  > gh CLI token  (p1x adds one deploy key per repository)
          Paste a new token
          Use the SSH key
  ok   token valid for <user>; can manage deploy keys
? Agent commit identity:  p1x-agent <agent@p1x.internal>
? Branch prefix:          agent/
? Protected branches:     main, master
? Push policy:  > push agent/* branches and open a pull request
  ok   saved on the server (encrypted; never in a VM image)
Next: p1x create project <name> --with=front,api,agent
```

## 7. Acceptance

| ID | Test |
|---|---|
| GIT-T1 | With `gh` logged in: no token typed; deploy keys created on project creation |
| GIT-T2 | Token without Administration permission: explains, offers `token` mode |
| GIT-T3 | Inside a microVM: `git push origin main` is refused by the hook |
| GIT-T4 | Inside a microVM: `git push` to another repository is refused by the provider (deploy key scope) |
| GIT-T5 | `grep -r <token> /var/lib/p1x/vms/` finds nothing |
| GIT-T6 | `p1x project delete crm`: its deploy keys are gone from the provider |
