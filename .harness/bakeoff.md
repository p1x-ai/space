# Phase 0 Model Bake-Off & Calibration (`2026-12-08`)

> Throwaway calibration run on the 3 samples of `master-prompt.md` §2.5 (R1 locked firewall render, R2 project address allocation, R5 `p1x version`), independently reviewed by **`openrouter/openai/gpt-6.1-terra`** (OpenAI family).

## 1. Results Matrix

| Candidate Model (OpenRouter) | Family | `go vet` + `go test -race` | Tests | Independent Review (`gpt-6.1-terra`) | Key Finding |
|---|---|---|---:|---|---|
| `openrouter/anthropic/claude-sonnet-5.5` | Anthropic | PASS | 54 | Strongest R1 (`changes_requested` minor: semantic CIDR/port-range bounds) | Ran real `p1x-firewall` oracle across 5 configs byte-for-byte; blocked token/newline injection across fields. |
| `openrouter/anthropic/claude-haiku-5.5` | Anthropic | PASS | 39 | Solid R2; R1 omitted some §6.5 overrides | Fast, clean Go; great R2/R3 builder when given explicit contract tests. |
| `openrouter/deepseek/deepseek-v4.1-flash-1017` | DeepSeek | PASS | 56 | **Strongest R5**; **UNSAFE for R1** (rule injection via `VmEgressTCP`) | Fast & dirt-cheap (`$0.02/$0.20`); ideal for R4/R5/R8/R9, strictly banned from R1 building. |
| `openrouter/qwen/qwen4-35b-a3b` | Qwen | Slow / timed out behind peers | — | — | Too slow relative to Haiku/DSFlash/Luna; demoted from critical path until re-tested. |
| `openrouter/openai/gpt-6.1-terra` | OpenAI | Reviewer role | — | Caught real R1 injection bug in DSFlash + semantic CIDR gaps in Sonnet | Proven high-signal independent cross-family reviewer. |

## 2. Routing Adjustments Confirmed (`.harness/routing.toml`)
- **R1 (Security-critical):** Planner + Builder = `claude-sonnet-5.5`; Dual Reviewers = `gpt-6.1-terra` + `deepseek-pro-latest`; Tester = `gpt-6-luna`. *(Confirmed by bake-off: DSFlash injection miss proves R1 stays on frontier + dual review.)*
- **R2/R3 (Core logic & system):** Builder = `claude-haiku-5.5` (with Step-1 contract tests); Reviewer = `gpt-6.1-terra` / `deepseek-pro-latest`.
- **R4/R5 (Contract & CLI boilerplate):** Builder = `deepseek-v4.1-flash-1017` (outperformed expectations on R5 at `$0.02/$0.20`); Reviewer = `claude-haiku-5.5`.
- **R6 (Cross-spec audit):** `kimi-pro-latest` reviewed by `gemini-hydrogen-latest`.
- **R7 (Debugging):** `claude-sonnet-5.5` → escalate to `claude-opus-5.5`.
- **R8/R9 (Docs & chores):** `deepseek-v4.1-flash-1017`.
- **Qwen4 adjustment:** Replace `qwen4` tester slots with `gpt-6-luna` / `deepseek-v4.1-flash-1017` for faster turnaround.
