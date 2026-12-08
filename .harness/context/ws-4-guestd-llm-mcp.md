# Context Pack: `ws/4-guestd-llm-mcp`

Owning requirements: **20**

## Fixed Values (from `internal/spec`)
- VPN: `10.8.0.0/24` (`p1x0`, server `10.8.0.1`, UDP `51820`)
- VMs: `10.9.n.0/24` on per-project bridge `br-p1x-<n>` (gw `.1`, `front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+)
- API: `https://10.8.0.1:7070` (TLS pinned, SHA-256 bearer) · MCP proxy: `http://10.8.0.1:8080/project-<name>/<role>/mcp`
- Guest: OpenCode `:4096` · MCP `:3000` · LLM proxy `127.0.0.1:8787/as/<assistant>/api/v1`
- CLI naming update: `p1x teleport` (alias `connect`) opens `<project-name>/<role>` list

## Requirements

- **CON-020** (`07-connect.md`, M3, R1): The local tool runs `p1x mcp <name>/<role>` as a **stdio** MCP server. The bridge forwards to the gateway over the VPN, adding the token from the keychain. The token is **never written** into the local tool's configuration.
- **CON-021** (`07-connect.md`, M3, R1): If the microVM is stopped, the bridge starts it on the first request (and says so in the MCP `initialize` instructions).
- **CON-022** (`07-connect.md`, M3, R1): If the VPN is down, the bridge returns an MCP error with the hint `p1x vpn up`.
- **CON-023** (`07-connect.md`, M3, R1): p1x MUST back up a file before changing it (`<file>.p1x-bak`) and change only its own `p1x-<name>-<role>` key. It MUST NOT reformat the rest of the file beyond what its JSON writer requires.
- **CON-024** (`07-connect.md`, M3, R1): After setup, p1x runs a test: `initialize` + `tools/list` through the bridge, and prints `ok MCP crm/api: 9 tools`.
- **CON-025** (`07-connect.md`, M3, R1): `p1x connect crm/api --mcp --remove` removes the entry.
- **VM-040** (`09-microvm.md`, M3, R1): File tools MUST resolve paths inside `/srv/code` and refuse `..`, absolute paths and symlinks pointing outside.
- **VM-041** (`09-microvm.md`, M3, R1): The MCP server has no tool to write files or run commands directly: changes go through `run_task`, so they are made by the agent, on a branch, and committed.
- **VM-042** (`09-microvm.md`, M3, R1): Every MCP call is logged (time, tool, duration, caller device) for LAST USED and audit.
- **VM-050** (`09-microvm.md`, M3, R1): Request headers (and so API keys) MUST NOT be logged.
- **VM-051** (`09-microvm.md`, M3, R1): The proxy MUST remove `Accept-Encoding` upstream so logged bodies are plain text.
- **VM-052** (`09-microvm.md`, M3, R1): Logs older than `log_retention_days` are deleted; `p1x logs pull` copies them to the laptop first.
- **LLM-040** (`14-assistants-models.md`, M3, R1): Each assistant uses its own proxy path, so the proxy knows who is calling:
- **LLM-041** (`14-assistants-models.md`, M3, R1): The proxy adds OpenRouter request options from the assistant's routing settings:
- **LLM-042** (`14-assistants-models.md`, M3, R2): When `allow_fallbacks = false` and Cerebras can't serve the call, the proxy returns the error to OpenCode and the pipeline retries once after 10 s; then it uses the tier's `fallback_tier` if one is set (default for `fast`: none, so the step waits and the task shows `waiting for model`).
- **LLM-043** (`14-assistants-models.md`, M3, R2): The proxy MUST record the provider that actually served each call (from the response), so `p1x models stats` can show whether builder calls really ran on Cerebras.
- **LLM-050** (`14-assistants-models.md`, M3, R1): Budgets are settings (§8) at server, project and role level; the most specific wins.
- **LLM-080** (`14-assistants-models.md`, M3, R2): Every raw record of the LLM proxy has `assistant`, `task_id` (when known) and `cost_usd`.
- **LLM-081** (`14-assistants-models.md`, M3, R2): Datasets are split by assistant: `~/llm-logs/datasets/<assistant>/YYYY-MM-DD.jsonl`, so each assistant can be evaluated (and later tuned) on its own job.
- **LLM-082** (`14-assistants-models.md`, M3, R2): Reviewer verdicts are logged with the step they judged; an approved-then-reverted step is a useful negative example for evals.
