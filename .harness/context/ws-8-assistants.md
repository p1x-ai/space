# Context Pack: `ws/8-assistants`

Owning requirements: **15**

## Fixed Values (from `internal/spec`)
- VPN: `10.8.0.0/24` (`p1x0`, server `10.8.0.1`, UDP `51820`)
- VMs: `10.9.n.0/24` on per-project bridge `br-p1x-<n>` (gw `.1`, `front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+)
- API: `https://10.8.0.1:7070` (TLS pinned, SHA-256 bearer) · MCP proxy: `http://10.8.0.1:8080/project-<name>/<role>/mcp`
- Guest: OpenCode `:4096` · MCP `:3000` · LLM proxy `127.0.0.1:8787/as/<assistant>/api/v1`
- CLI naming update: `p1x teleport` (alias `connect`) opens `<project-name>/<role>` list

## Requirements

- **LLM-001** (`14-assistants-models.md`, M3, R2): Tier slugs MUST be set at install (`p1x install` asks, or takes presets, §8) and MUST be checked with one test call each (`p1x models test`).
- **LLM-002** (`14-assistants-models.md`, M3, R2): p1x MUST NOT hard-code model names. Presets ship as data, updated with releases.
- **LLM-010** (`14-assistants-models.md`, M3, R2): The team above is the default for every role (`front`, `api`, `agent`, custom). A project or a role MAY disable assistants (e.g. no `documenter`) or add custom ones (§9).
- **LLM-011** (`14-assistants-models.md`, M3, R2): Primary agents (`plan`, `build`) are the ones the user switches between in the OpenCode TUI (Tab). Subagents are called by the pipeline (§3) or by the primary agents.
- **LLM-012** (`14-assistants-models.md`, M3, R1): By default the reviewer MUST use a model from a **different family** than the builder, so the review is not the same model checking itself. `p1x models` warns when they share a family.
- **LLM-013** (`14-assistants-models.md`, M3, R1): "Tests only" / "docs only" are enforced by the pipeline after each run: a tester or documenter commit that touches other paths is rejected and reverted. Test and doc paths come from the project's settings (defaults: `**/test/**`, `**/tests/**`, `**/*_test.*`, `**/*.test.*`, `**/*.spec.*` for tests; `**/*.md`, `docs/**` for docs).
- **LLM-020** (`14-assistants-models.md`, M3, R2): Every step ends in a commit on the task's `agent/*` branch, so any step can be reverted.
- **LLM-021** (`14-assistants-models.md`, M3, R2): A step gets at most 2 builder retries, then 1 debugger run. If still rejected, the task stops in state `needs_human` with the reviewer's last verdict; the LAST TASK column shows `⚠ needs you`.
- **LLM-022** (`14-assistants-models.md`, M3, R2): The plan is saved as `.p1x/plans/<task-id>.md` on the branch (committed first), so the reviewer and the user see what each step was meant to do.
- **LLM-023** (`14-assistants-models.md`, M3, R2): The whole task is bounded by a budget (§7); hitting it stops the task in `needs_human`.
- **LLM-030** (`14-assistants-models.md`, M3, R2): `approve` is only valid with no `blocker` or `major` issue and the step's check passing.
- **LLM-031** (`14-assistants-models.md`, M3, R2): On `changes_requested`, the builder's retry receives the issues verbatim.
- **LLM-060** (`14-assistants-models.md`, M3, R4): The exact OpenCode keys (`agent`, `mode`, `permission`, `prompt`, provider definitions) MUST be verified against the pinned OpenCode version by the contract test (VM-030). The p1x settings above are the stable interface; the renderer absorbs OpenCode changes.
- **LLM-061** (`14-assistants-models.md`, M3, R2): Prompts live in `/etc/p1x/prompts/<assistant>.md` in the image, versioned with p1x; a project MAY override one with `.p1x/prompts/<assistant>.md` in its repository.
- **LLM-070** (`14-assistants-models.md`, M3, R2): Custom assistants are read-only unless `edits = true`; `run_in_pipeline` positions are `after:plan`, `after:step`, `after:reviewer-branch`, `manual`.
