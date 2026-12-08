# 14 — Assistants and models (LLM configuration in the microVMs)

Each microVM runs OpenCode with a fixed team of **assistants**. An assistant is an OpenCode agent with
a job, a model, permissions and limits. p1x defines the team, the models behind it, how tasks flow
between assistants, and how model calls are routed, limited and logged.

## 1. Model tiers

Assistants don't name models directly: they name a **tier**. Tiers map to OpenRouter model slugs in
configuration, so models can change without touching assistants.

| Tier | For | Qualities wanted | Example routing |
|---|---|---|---|
| `frontier` | thinking: plans, hard bugs, reviews | best reasoning and long context; speed secondary | any provider |
| `fast` | doing: many small edits and tool calls | very high tokens/s, good at code, tool calling | **Cerebras** only (§6) |
| `mid` | checking and writing: reviews, tests, docs | good quality, low price | any provider |
| `small` | chores: titles, summaries, commit messages, search | cheapest, fast | any provider |

**LLM-001** Tier slugs MUST be set at install (`p1x install` asks, or takes presets, §8) and MUST be
checked with one test call each (`p1x models test`).

**LLM-002** p1x MUST NOT hard-code model names. Presets ship as data, updated with releases.

## 2. The assistants

| Assistant | OpenCode agent | Mode | Default tier | Edits files | Runs commands | Job |
|---|---|---|---|---|---|---|
| **Planner** | `plan` | primary | `frontier` | no | read-only (`ls`, `cat`, `rg`, `git log/diff/status`) | Turns a request into a plan of small, checkable steps (§4) |
| **Builder** | `build` | primary | `fast` | yes | yes (in the microVM) | Does **one** plan step, runs its check, commits |
| **Reviewer** | `reviewer` | subagent | `frontier` (a different model family from the builder, LLM-012) | no | read-only + tests | Reviews a step's diff against the plan; verdict in JSON (§5) |
| **Tester** | `tester` | subagent | `mid` | yes (tests only, LLM-013) | yes | Writes or fixes tests for a step; runs the suite |
| **Explorer** | `explorer` | subagent | `small` | no | read-only | Finds code and answers "where / how" questions; feeds the planner; backs MCP `search` |
| **Debugger** | `debugger` | subagent | `frontier` | yes | yes | Called when the builder fails a step twice; finds the cause, fixes or re-plans the step |
| **Documenter** | `documenter` | subagent | `mid` | docs only (LLM-013) | no | Updates README/CHANGELOG; writes the pull request description |
| **Small model** | OpenCode `small_model` | — | `small` | — | — | Session titles (shown as LAST TASK), summaries, commit messages |

- **LLM-010** The team above is the default for every role (`front`, `api`, `agent`, custom). A project or a
  role MAY disable assistants (e.g. no `documenter`) or add custom ones (§9).
- **LLM-011** Primary agents (`plan`, `build`) are the ones the user switches between in the OpenCode TUI
  (Tab). Subagents are called by the pipeline (§3) or by the primary agents.
- **LLM-012** By default the reviewer MUST use a model from a **different family** than the builder, so the
  review is not the same model checking itself. `p1x models` warns when they share a family.
- **LLM-013** "Tests only" / "docs only" are enforced by the pipeline after each run: a tester or documenter
  commit that touches other paths is rejected and reverted. Test and doc paths come from the project's
  settings (defaults: `**/test/**`, `**/tests/**`, `**/*_test.*`, `**/*.test.*`, `**/*.spec.*` for tests;
  `**/*.md`, `docs/**` for docs).

### 2.1 Default settings per assistant

| Assistant | Temperature | Max output tokens | Max steps (tool calls) per run | Timeout |
|---|---|---|---|---|
| Planner | 0.2 | 8 000 | 30 | 10 min |
| Builder | 0.1 | 8 000 | 60 | 15 min |
| Reviewer | 0.1 | 4 000 | 30 | 10 min |
| Tester | 0.2 | 8 000 | 60 | 15 min |
| Explorer | 0.0 | 2 000 | 20 | 3 min |
| Debugger | 0.2 | 8 000 | 80 | 20 min |
| Documenter | 0.3 | 4 000 | 20 | 5 min |
| Small model | 0.3 | 300 | — | 30 s |

## 3. The pipeline

A **task** (from `run_task` over MCP, `p1x task run`, or `/p1x` in the OpenCode TUI) runs through the
assistants. The orchestrator is `p1x guest` in the microVM; it drives OpenCode through its server API
(`localhost:4096`), one session per assistant run.

```mermaid
flowchart TD
  R[Request] --> E[Explorer: gather context]
  E --> P[Planner: plan of steps + checks]
  P --> S{Next step?}
  S -- yes --> B[Builder: do the step, run its check]
  B --> V[Reviewer: diff vs plan + check result]
  V -- approve --> C[Commit 'step n: ...'] --> S
  V -- changes requested --> F{Retries < 2?}
  F -- yes --> B
  F -- no --> D[Debugger: fix or re-plan the step]
  D --> V
  S -- no --> T[Tester: missing tests, full suite]
  T --> W[Reviewer: whole branch]
  W -- approve --> O[Documenter: docs + PR text] --> X[Push per policy]
  W -- changes requested --> P
```

| Mode (`pipeline`) | Runs | Use |
|---|---|---|
| `full` (default) | everything above | normal tasks |
| `quick` | planner → builder per step → one review of the whole branch | small changes |
| `plan` | explorer → planner; stops with the plan | to approve a plan first |
| `build` | builder on an existing plan (`.p1x/plans/<id>.md`) | after approving a plan |
| `review` | reviewer on the current branch | review human or agent work |

- **LLM-020** Every step ends in a commit on the task's `agent/*` branch, so any step can be reverted.
- **LLM-021** A step gets at most 2 builder retries, then 1 debugger run. If still rejected, the task stops
  in state `needs_human` with the reviewer's last verdict; the LAST TASK column shows `⚠ needs you`.
- **LLM-022** The plan is saved as `.p1x/plans/<task-id>.md` on the branch (committed first), so the
  reviewer and the user see what each step was meant to do.
- **LLM-023** The whole task is bounded by a budget (§7); hitting it stops the task in `needs_human`.

## 4. Plan format (planner output)

The planner MUST answer with this structure (validated; one automatic retry on invalid output):

```markdown
# Plan: <one-line goal>
## Context
<what the explorer found that matters; files and functions involved>
## Steps
1. <what to change> — files: <paths> — check: `<command that proves it works>`
2. ...
## Risks
- <what could break; how the checks cover it>
## Out of scope
- <what this task will not do>
```

Rules: 1 to 12 steps; each step small enough for one builder run; every step has a check command.

## 5. Review verdict (reviewer output)

```json
{
  "verdict": "approve | changes_requested",
  "summary": "one sentence",
  "issues": [
    { "severity": "blocker | major | minor",
      "file": "src/leads/rate_limit.ts", "line": 42,
      "problem": "limit is per process, not per user",
      "fix": "key the bucket by user id" }
  ],
  "checks": { "command": "npm test -- rate_limit", "passed": true }
}
```

- **LLM-030** `approve` is only valid with no `blocker` or `major` issue and the step's check passing.
- **LLM-031** On `changes_requested`, the builder's retry receives the issues verbatim.

## 6. Routing (OpenRouter)

All calls go through the microVM's LLM proxy ([09 §6](09-microvm.md#6-llm-proxy)), which applies routing
per assistant before forwarding to OpenRouter.

**LLM-040** Each assistant uses its own proxy path, so the proxy knows who is calling:

```
http://127.0.0.1:8787/as/<assistant>/api/v1   →   https://openrouter.ai/api/v1
```

**LLM-041** The proxy adds OpenRouter request options from the assistant's routing settings:

| Setting | Added to the request | Default for `fast` | Default for others |
|---|---|---|---|
| `provider_order` | `"provider": {"order": [...]}` | `["Cerebras"]` | none |
| `allow_fallbacks` | `"provider": {"allow_fallbacks": …}` | `false` (fail rather than silently leave Cerebras) | `true` |
| `fallback_models` | `"models": [...]` | none | the tier's fallback list, if set |
| usage accounting | `"usage": {"include": true}` | always | always |

- **LLM-042** When `allow_fallbacks = false` and Cerebras can't serve the call, the proxy returns the error to
  OpenCode and the pipeline retries once after 10 s; then it uses the tier's `fallback_tier` if one is
  set (default for `fast`: none, so the step waits and the task shows `waiting for model`).
- **LLM-043** The proxy MUST record the provider that actually served each call (from the response),
  so `p1x models stats` can show whether builder calls really ran on Cerebras.

## 7. Budgets and limits

| Limit | Default | Enforced by | On reach |
|---|---|---|---|
| Per call | assistant's max output tokens (§2.1) | proxy (adds `max_tokens`) | normal model stop |
| Per task | USD 5 | orchestrator (sums `usage.cost` of the task's calls) | task stops in `needs_human` |
| Per microVM per day | USD 20 | proxy | calls refused with HTTP 429 and a clear message |
| Per project per month | none | OpenRouter key limit (per-project key, DMN-052) | provider refuses |

**LLM-050** Budgets are settings (§8) at server, project and role level; the most specific wins.

## 8. Configuration

### 8.1 Where it lives

| Level | Stored in | Set with |
|---|---|---|
| Server defaults | `/etc/p1x/models.toml` | `p1x models set --default …`, `p1x models preset …` |
| Project | p1xd database | `p1x models set crm …` |
| Role | p1xd database | `p1x models set crm/api …` |

The effective configuration (role > project > server) is sent to the microVM at boot through MMDS
([08 §9](08-p1xd-daemon.md#9-secrets-to-microvms-mmds)) and rendered by `p1x guest init` into OpenCode's
config and the proxy's routing table. Changes apply at the next task (no restart).

### 8.2 `/etc/p1x/models.toml`

```toml
[tiers]
frontier = "<frontier-model-slug>"
fast     = "<cerebras-served-model-slug>"
mid      = "<mid-model-slug>"
small    = "<small-model-slug>"

[tiers.fallbacks]            # optional, per tier
frontier = ["<other-frontier-slug>"]

[routing.fast]
provider_order  = ["Cerebras"]
allow_fallbacks = false

[assistants.planner]
tier = "frontier"
temperature = 0.2
max_output_tokens = 8000
max_steps = 30

[assistants.builder]
tier = "fast"
temperature = 0.1
max_output_tokens = 8000
max_steps = 60

[assistants.reviewer]
tier = "frontier"            # different family from builder (LLM-012)
temperature = 0.1

[assistants.tester]
tier = "mid"

[assistants.explorer]
tier = "small"

[assistants.debugger]
tier = "frontier"

[assistants.documenter]
tier = "mid"

[assistants.small]
tier = "small"

[budgets]
task_usd = 5
vm_day_usd = 20

[pipeline]
default = "full"
builder_retries = 2
test_paths = ["**/test/**", "**/tests/**", "**/*_test.*", "**/*.test.*", "**/*.spec.*"]
doc_paths  = ["**/*.md", "docs/**"]
```

### 8.3 Presets

| Preset | planner | builder | reviewer | tester | explorer | debugger | documenter |
|---|---|---|---|---|---|---|---|
| `balanced` (default) | frontier | fast | frontier | mid | small | frontier | mid |
| `fast` | frontier | fast | mid | fast | small | frontier | small |
| `quality` | frontier | mid | frontier | frontier | mid | frontier | mid |
| `cheap` | mid | fast | mid | small | small | mid | small |

### 8.4 Rendered OpenCode configuration (in the microVM)

Generated by `p1x guest init`; the user does not edit it.

```json
{
  "$schema": "https://opencode.ai/config.json",
  "model": "p1x-planner/<frontier-slug>",
  "small_model": "p1x-small/<small-slug>",
  "lsp": true,
  "agent": {
    "plan":       { "model": "p1x-planner/<frontier-slug>", "temperature": 0.2,
                    "permission": { "edit": "deny", "bash": { "*": "deny", "git log*": "allow", "git diff*": "allow", "rg *": "allow", "ls*": "allow", "cat *": "allow" } } },
    "build":      { "model": "p1x-builder/<fast-slug>", "temperature": 0.1,
                    "permission": { "edit": "allow", "bash": "allow" } },
    "reviewer":   { "mode": "subagent", "description": "Reviews a diff against the plan; JSON verdict",
                    "model": "p1x-reviewer/<frontier-slug>", "prompt": "{file:/etc/p1x/prompts/reviewer.md}",
                    "permission": { "edit": "deny" } },
    "tester":     { "mode": "subagent", "model": "p1x-tester/<mid-slug>",     "prompt": "{file:/etc/p1x/prompts/tester.md}" },
    "explorer":   { "mode": "subagent", "model": "p1x-explorer/<small-slug>", "prompt": "{file:/etc/p1x/prompts/explorer.md}",
                    "permission": { "edit": "deny" } },
    "debugger":   { "mode": "subagent", "model": "p1x-debugger/<frontier-slug>", "prompt": "{file:/etc/p1x/prompts/debugger.md}" },
    "documenter": { "mode": "subagent", "model": "p1x-documenter/<mid-slug>", "prompt": "{file:/etc/p1x/prompts/documenter.md}" }
  },
  "provider": {
    "p1x-planner": { "npm": "@ai-sdk/openai-compatible", "options": { "baseURL": "http://127.0.0.1:8787/as/planner/api/v1" },
                     "models": { "<frontier-slug>": {} } }
  }
}
```

(One `p1x-<assistant>` provider entry per assistant, all pointing at the proxy with their own path; the
OpenRouter key is added by the proxy, not stored in this file.)

- **LLM-060** The exact OpenCode keys (`agent`, `mode`, `permission`, `prompt`, provider definitions) MUST
  be verified against the pinned OpenCode version by the contract test (VM-030). The p1x settings above
  are the stable interface; the renderer absorbs OpenCode changes.
- **LLM-061** Prompts live in `/etc/p1x/prompts/<assistant>.md` in the image, versioned with p1x;
  a project MAY override one with `.p1x/prompts/<assistant>.md` in its repository.

## 9. Custom assistants

A project can add assistants, e.g. a `security` reviewer run on every branch:

```toml
# p1x models set crm --add-assistant security --from-file security.toml
[assistants.security]
tier = "frontier"
mode = "subagent"
edits = false
commands = "read-only"
prompt_file = ".p1x/prompts/security.md"
run_in_pipeline = "after:reviewer-branch"     # or "manual"
```

**LLM-070** Custom assistants are read-only unless `edits = true`; `run_in_pipeline` positions are
`after:plan`, `after:step`, `after:reviewer-branch`, `manual`.

## 10. Commands

```
p1x models [<name>[/<role>]]                     # effective config: tiers, assistants, routing, budgets
p1x models set <name>[/<role>]|--default
          [--tier frontier=<slug> ...] [--planner <tier|slug>] [--builder …] [--reviewer …]
          [--tester …] [--explorer …] [--debugger …] [--documenter …] [--small …]
          [--disable <assistant>] [--budget task=5 vm-day=20]
p1x models preset balanced|fast|quality|cheap [<name>|--default]
p1x models test [<name>/<role>]                  # one call per assistant: ok, latency, provider, cost
p1x models stats [<name>[/<role>]] [--since 7d]  # by assistant: calls, tokens, cost, p50 latency, providers
p1x task run <name>/<role> "<request>" [--pipeline full|quick|plan|build|review]
p1x task list|show|abort <name>/<role> [<task-id>]
```

`p1x models stats` example:

```
crm/api, last 7 days
  ASSISTANT   MODEL                 CALLS   TOKENS     COST     P50      PROVIDERS
  planner     <frontier-slug>          41    612 k    $4.10    9.8 s     (mixed)
  builder     <cerebras-slug>         388   2.9 M     $1.75    0.9 s     Cerebras 100%
  reviewer    <frontier-slug-b>       122    880 k    $3.02    6.1 s     (mixed)
  tester      <mid-slug>               57    301 k    $0.33    2.4 s
  explorer    <small-slug>             96    140 k    $0.04    0.6 s
  small       <small-slug>            210     35 k    $0.01    0.3 s
  tasks: 14 done, 1 needs_human; average $0.66 per task
```

## 11. Logging per assistant

- **LLM-080** Every raw record of the LLM proxy has `assistant`, `task_id` (when known) and `cost_usd`.
- **LLM-081** Datasets are split by assistant: `~/llm-logs/datasets/<assistant>/YYYY-MM-DD.jsonl`, so each
  assistant can be evaluated (and later tuned) on its own job.
- **LLM-082** Reviewer verdicts are logged with the step they judged; an approved-then-reverted step is a
  useful negative example for evals.

## 12. Acceptance

| ID | Test |
|---|---|
| LLM-T1 | `p1x models test crm/api`: one ok line per assistant; builder provider = Cerebras |
| LLM-T2 | `run_task` with `pipeline=full`: plan committed first; one commit per step; a reviewer verdict per step in the logs |
| LLM-T3 | Force a failing check: 2 builder retries, 1 debugger run, then `needs_human` |
| LLM-T4 | Tester commit touching `src/`: rejected and reverted (LLM-013) |
| LLM-T5 | Task budget USD 0.05: task stops in `needs_human` with "budget reached" |
| LLM-T6 | `p1x models set crm/api --reviewer mid` changes only that role; next task uses it |
| LLM-T7 | Reviewer and builder on the same model family: `p1x models` warns (LLM-012) |
| LLM-T8 | `datasets/builder/` and `datasets/reviewer/` exist after a task; no API key in any log |
