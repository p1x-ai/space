# 01 — Architecture

## 1. Components

```mermaid
flowchart LR
  subgraph Laptop["User's computer"]
    CLI["p1x CLI"]
    WGC["WireGuard p1x0<br/>10.8.0.2"]
    MOSH["mosh / ssh"]
  end
  subgraph Server["Server (Linux host)"]
    WGS["WireGuard p1x0<br/>10.8.0.1 · udp/51820"]
    FW["Firewall<br/>iptables + ip6tables"]
    D["p1xd<br/>API :7070"]
    HAP["HAProxy<br/>MCP :8080"]
    DNS["dnsmasq"]
    FC["Firecracker + jailer<br/>(KVM)"]
    subgraph NS1["namespace project-crm · 10.9.1.0/24"]
      V1["front .11"]
      V2["api .12"]
      V3["agent .13"]
    end
    subgraph NS2["namespace project-prospection · 10.9.2.0/24"]
      V4["front .11"]
      V5["api .12"]
      V6["agent .13"]
    end
  end
  OR["OpenRouter<br/>(models)"]
  GIT["Git host<br/>(GitHub, GitLab…)"]

  CLI --> WGC
  MOSH --> WGC
  WGC <== "encrypted UDP" ==> WGS
  WGS --> D
  WGS --> HAP
  WGS --> V2
  D --> FC
  FC --> NS1
  FC --> NS2
  HAP --> V2
  DNS -.-> HAP
  V2 -- "via LLM proxy, NAT" --> OR
  V2 -- "deploy key, NAT" --> GIT
```

| Component | Runs on | Role | Spec |
|---|---|---|---|
| `p1x` CLI | user's computer | All user commands. Holds only remote profiles, the device's VPN key and the p1xd token. | [03](03-cli-conventions.md)–[07](07-connect.md) |
| WireGuard client | user's computer | Encrypted tunnel to the server; split tunnel (only p1x networks). | [02](02-secure-space.md) |
| WireGuard server | server | The only public entry point. | [02](02-secure-space.md) |
| Firewall | server | Default deny; profiles `bootstrap` and `locked`; isolates namespaces. | [02](02-secure-space.md) |
| p1xd | server | Creates and runs microVMs, holds secrets, tracks activity. Same binary as the CLI. | [08](08-p1xd-daemon.md) |
| HAProxy | server | MCP gateway: token, rate limit, route to a microVM by path. | [09](09-microvm.md) |
| dnsmasq | server | Names `<role>.project-<name>.internal` for the VPN and microVMs. | [09](09-microvm.md) |
| Firecracker + jailer | server | One microVM per project role, each jailed (chroot, own uid, cgroups, seccomp). | [09](09-microvm.md) |
| microVM | server | OpenCode (agent), Git repo, LLM proxy, MCP server of the OpenCode instance, sshd/mosh/tmux. | [09](09-microvm.md) |
| `p1x mcp` bridge | user's computer | Local stdio MCP server for AI tools; forwards to a microVM's MCP endpoint over the VPN with the keychain token. | [07 §4](07-connect.md#4-mcp-connection) |
| OpenRouter | internet | Model API: frontier model plans, fast (Cerebras-served) model executes. | [09](09-microvm.md) |

## 2. One binary, two modes

`p1x` is a single Go binary.

- On the laptop it runs as the **CLI**.
- On the server, `p1x install` copies the same binary to `/usr/local/bin/p1x` and runs it as
  **`p1x daemon`** (systemd unit `p1xd`).
- Server-side assets (scripts, systemd units, HAProxy and dnsmasq templates, the LLM proxy, the guest
  image build recipe) are embedded in the binary.

**ARC-001** The CLI and p1xd MUST be built from the same source and version.
**ARC-002** The CLI MUST refuse to talk to a p1xd whose API major version differs, and MUST offer
`p1x upgrade --remote`.

## 3. Trust boundaries

```mermaid
flowchart TB
  I["Internet<br/>(untrusted)"] -- "UDP 51820 only" --> B1
  subgraph B1["Boundary 1: VPN — only enrolled devices"]
    H["Server host<br/>p1xd, HAProxy, dnsmasq, secrets"]
  end
  H -- "Boundary 2: jailer + KVM" --> VM["microVM<br/>(semi-trusted: runs agent code)"]
  VM -- "Boundary 3: firewall between namespaces" --> VM2["microVM of another project"]
  VM -- "egress: TCP 22/80/443 only, NAT" --> I
```

| Zone | Trust | Can reach |
|---|---|---|
| Internet | none | UDP 51820 on the server, nothing else |
| Enrolled device (VPN) | full (it's the user) | host: SSH, mosh, p1xd, MCP gateway, DNS; microVMs: SSH, mosh, OpenCode (4096) |
| Host | full | everything on the server |
| microVM | partial: runs code written by an AI agent | DNS on its gateway; internet on TCP 22/80/443; **not** the VPN devices, **not** other namespaces, **not** host services |

**ARC-003** A microVM MUST be treated as potentially compromised (prompt injection, malicious
dependency). Its only secrets are the credentials of its own repository and the model key it needs,
delivered at boot through MMDS ([09](09-microvm.md)).

## 4. Main flows

| Flow | Path |
|---|---|
| Terminal | laptop → VPN → `mosh dev@10.9.1.12` → tmux → `opencode attach` |
| MCP | local AI tool → `p1x mcp crm/api` (stdio) → VPN → HAProxy `:8080/project-crm/api/mcp` → microVM MCP server `:3000` → OpenCode server `:4096` |
| Host | laptop → VPN → `mosh <ssh_user>@10.8.0.1` (admin shell on the server) |
| Workflow | laptop → VPN → `api.project-crm.internal:4096` (OpenCode server, password) |
| Control | `p1x` CLI → VPN → p1xd `:7070` (TLS, pinned cert, bearer token) |
| Model call | OpenCode → LLM proxy (logs) → NAT → OpenRouter |
| Git | Git in microVM → deploy key → NAT → Git host |

## 5. Naming

| Thing | Rule | Example |
|---|---|---|
| Project | `[a-z][a-z0-9-]{1,19}` | `crm` |
| Namespace | `project-<name>` | `project-crm` |
| Role | `front`, `api`, `agent`, or custom `[a-z][a-z0-9]{1,11}` | `api` |
| microVM | `vm-project-<name>-<role>` | `vm-project-crm-api` |
| Short form | `<name>/<role>` | `crm/api` |
| DNS | `<role>.project-<name>.internal` | `api.project-crm.internal` |
| MCP path | `/project-<name>/<role>/mcp` | `/project-crm/api/mcp` |
