# Day-0 OpenCode v2.4.5 Contract Probe (`VM-030` / `LLM-060` / `DMN-032`)

Probed locally on `2026-12-08` against installed **`opencode v2.4.5`**.

## Confirmed CLI & Server Surface
- **Server:** `opencode serve --hostname <addr> --port <port> [--cors <origin>]`
- **Programmatic API CLI:** `opencode api [--server <url>] <operation | method path>`
- **Sessions:** `opencode session list`, `opencode session export`, `opencode session delete`
- **MCP:** `opencode mcp list`, `opencode mcp add`
- **Live reload:** `opencode reload`
- **Debug introspection:** `opencode debug agents`, `opencode debug config`, `opencode debug paths`

## Confirmed Paths
- Config dir: `~/.config/opencode`
- Data / SQLite DB: `~/.local/share/opencode/opencode.db`
- State dir: `~/.local/state/opencode`

## Confirmed Agent Schema Shape (from `opencode debug agents`)
- Built-in primary agents include `id: "build"` (`mode: "primary"`), with structured `permissions` rules (`action`, `resource`, `effect: "allow" | "ask" | "deny"`).
- **Contract takeaway (`LLM-060` / `VM-030`):** Keep `internal/guest/config/render.go` as the single translation layer absorbing OpenCode v2.4.5+ config schema specifics, and run an automated contract check against the pinned `opencode` binary whenever the guest image recipe or template manifests change.
- **Session tracking takeaway (`DMN-032` / Q3):** Abstract behind `ports.OpenCodeClient` with automatic fallback to `git log -1 --format='%s|%cI' --branches='agent/*'` if the server API is unavailable.
