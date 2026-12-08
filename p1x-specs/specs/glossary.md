# Glossary

| Term | Meaning |
|---|---|
| **Remote** | A server set up by `p1x install`, saved on the laptop under a name (default: its IP with dashes). |
| **Device** | A computer enrolled in a remote's VPN, with its own WireGuard key and API token. |
| **Secure space** | The private network between a user's devices and their server: WireGuard + firewall + hardened SSH ([02](02-secure-space.md)). |
| **Profile (firewall)** | `bootstrap` (WireGuard + SSH public) or `locked` (WireGuard only public). |
| **Rollback protocol** | Every firewall change is undone automatically after 180 s unless confirmed from a new connection. |
| **Break-glass** | `p1x-firewall open-ssh` from the provider's console when the VPN is lost. |
| **p1xd** | The `p1x` binary running as a daemon on the server; the CLI's API. |
| **Project** | A unit of work (`crm`), with one namespace and one microVM per role. |
| **Namespace** | `project-<name>`: a project's own `/24` subnet, DNS zone and MCP routes; isolated from other namespaces. |
| **Role** | A part of a project: `front`, `api`, `agent`, or a custom name. One microVM each. |
| **microVM** | A Firecracker virtual machine, `vm-project-<name>-<role>`, running OpenCode on one repository. |
| **Short form** | `<name>/<role>`, e.g. `crm/api`, used on the command line. |
| **Golden image** | The disk image every microVM is copied from. No secrets, no identity. |
| **Jailer** | Firecracker's launcher that confines each microVM (chroot, own uid, cgroups, seccomp). |
| **MMDS** | Firecracker's metadata service: how a microVM receives its identity and secrets at boot. |
| **OpenCode** | The AI coding agent running in each microVM. |
| **Assistant** | An OpenCode agent with a job, model tier, permissions and limits: planner, builder, reviewer, tester, explorer, debugger, documenter, small model ([14](14-assistants-models.md)). |
| **Tier** | `frontier`, `fast` (Cerebras), `mid`, `small`: what assistants name instead of a model; mapped to OpenRouter slugs in `/etc/p1x/models.toml`. |
| **Pipeline** | How a task flows through assistants: explore → plan → build/review per step → test → branch review → docs → push. |
| **needs_human** | Task state when retries, debugger or budget are exhausted; shown as `⚠ needs you`. |
| **MCP** | Model Context Protocol. Each microVM's OpenCode instance is exposed as an MCP server; `p1x mcp` bridges it to local tools. |
| **MCP gateway** | HAProxy on `10.8.0.1:8080`: checks the token and routes `/project-<name>/<role>/mcp` to the right microVM. |
| **LLM proxy** | Logs every model call of a microVM (request, answers, tokens, provider) to local files. |
| **Terminal / MCP / Host connection** | The three kinds of `p1x connect`: mosh into a microVM's OpenCode; local AI tool to a microVM's OpenCode via MCP; admin shell on the server. |
| **LAST USED / LAST TASK** | Columns of `p1x connect`: newest activity (terminal, model call, MCP), and the newest OpenCode session title. |
| **Idle stop** | p1xd stops a microVM after 60 min without activity; any connection starts it again. |
| **Deploy key** | An SSH key registered on one repository only; the default way microVMs reach Git. |
