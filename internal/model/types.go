// Package model defines core domain structs shared across CLI, daemon, VM runtime, and guestd.
package model

import "time"

// RemoteProfile represents a laptop-side remote configuration (~/.config/p1x/remotes/<name>.toml).
type RemoteProfile struct {
	Name         string `toml:"name" json:"name"`
	PublicHost   string `toml:"public_host" json:"public_host"`
	SSHUser      string `toml:"ssh_user" json:"ssh_user"`
	SSHPort      int    `toml:"ssh_port" json:"ssh_port"`
	VPNServerIP  string `toml:"vpn_server_ip" json:"vpn_server_ip"`
	VPNAddress   string `toml:"vpn_address" json:"vpn_address"`
	WGInterface  string `toml:"wg_interface" json:"wg_interface"`
	WGPort       int    `toml:"wg_port" json:"wg_port"`
	ServerPubKey string `toml:"server_pubkey" json:"server_pubkey"`
	Locked       bool   `toml:"locked" json:"locked"`
	API          string `toml:"api" json:"api"`
	APITokenMode string `toml:"api_token" json:"api_token"` // "keychain" or "file"
}

// Device represents an enrolled VPN device stored by p1xd.
type Device struct {
	Name          string     `json:"name"`
	VPNIP         string     `json:"vpn_ip"`
	WGPubKey      string     `json:"public_key"`
	TokenSHA256   string     `json:"-"`
	CreatedAt     time.Time  `json:"created_at"`
	LastHandshake *time.Time `json:"last_handshake,omitempty"`
}

// TemplateManifest defines a cached read-only language/LSP/tool VM template drive.
type TemplateManifest struct {
	ID            string            `toml:"id" json:"id"`
	Version       string            `toml:"version" json:"version"`
	Arch          string            `toml:"arch" json:"arch"`
	ImageDigest   string            `toml:"image_digest" json:"image_digest"`
	Languages     []string          `toml:"languages" json:"languages"`
	LSPServers    []string          `toml:"lsp_servers" json:"lsp_servers"`
	Tools         []string          `toml:"tools" json:"tools"`
	OpenCodeLSP   map[string]any    `toml:"opencode_lsp" json:"opencode_lsp,omitempty"`
	Env           map[string]string `toml:"env" json:"env,omitempty"`
}

// RoutingOptions defines per-assistant OpenRouter routing controls (14-assistants-models.md §6).
type RoutingOptions struct {
	ProviderOrder  []string `toml:"provider_order" json:"provider_order,omitempty"`
	AllowFallbacks *bool    `toml:"allow_fallbacks" json:"allow_fallbacks,omitempty"`
	FallbackModels []string `toml:"fallback_models" json:"fallback_models,omitempty"`
	FallbackTier   string   `toml:"fallback_tier" json:"fallback_tier,omitempty"`
}

// AssistantConfig defines the effective runtime configuration of one assistant.
type AssistantConfig struct {
	Name            string         `toml:"name" json:"name"`
	Enabled         bool           `toml:"enabled" json:"enabled"`
	OpenCodeAgent   string         `toml:"opencode_agent" json:"opencode_agent"`
	Mode            string         `toml:"mode" json:"mode"` // primary | subagent | small_model
	Tier            string         `toml:"tier" json:"tier"`
	Model           string         `toml:"model" json:"model"`
	Temperature     float64        `toml:"temperature" json:"temperature"`
	MaxOutputTokens int            `toml:"max_output_tokens" json:"max_output_tokens"`
	MaxSteps        int            `toml:"max_steps" json:"max_steps"`
	TimeoutSec      int            `toml:"timeout_s" json:"timeout_s"`
	Edits           string         `toml:"edits" json:"edits"`       // none | all | tests | docs
	Commands        string         `toml:"commands" json:"commands"` // none | read-only | all
	PromptFile      string         `toml:"prompt_file" json:"prompt_file,omitempty"`
	RunInPipeline   string         `toml:"run_in_pipeline" json:"run_in_pipeline,omitempty"`
	Routing         RoutingOptions `toml:"routing" json:"routing"`
	Source          string         `toml:"-" json:"source"` // default | project | role
}

// BudgetsConfig defines spend limits (14-assistants-models.md §7).
type BudgetsConfig struct {
	TaskUSD  float64 `toml:"task_usd" json:"task_usd"`
	VMDayUSD float64 `toml:"vm_day_usd" json:"vm_day_usd"`
}

// EffectiveModelsConfig is the resolved configuration delivered to a microVM.
type EffectiveModelsConfig struct {
	Scope          string                     `json:"scope"`
	Preset         string                     `json:"preset"`
	Tiers          map[string]string          `json:"tiers"`
	Assistants     map[string]AssistantConfig `json:"assistants"`
	Budgets        BudgetsConfig              `json:"budgets"`
	DefaultPipe    string                     `json:"default_pipeline"`
	BuilderRetries int                        `json:"builder_retries"`
	TestPaths      []string                   `json:"test_paths"`
	DocPaths       []string                   `json:"doc_paths"`
	Warnings       []string                   `json:"warnings,omitempty"`
}

// ReviewIssue is one issue inside a reviewer's JSON verdict (14-assistants-models.md §5).
type ReviewIssue struct {
	Severity string `json:"severity"` // blocker | major | minor
	File     string `json:"file,omitempty"`
	Line     int    `json:"line,omitempty"`
	Problem  string `json:"problem"`
	Fix      string `json:"fix,omitempty"`
}

// ReviewChecks captures the step check command result.
type ReviewChecks struct {
	Command string `json:"command"`
	Passed  bool   `json:"passed"`
}

// ReviewVerdict is the structured JSON output required from reviewer runs (LLM-030, LLM-031).
type ReviewVerdict struct {
	Verdict string        `json:"verdict"` // approve | changes_requested
	Summary string        `json:"summary"`
	Issues  []ReviewIssue `json:"issues,omitempty"`
	Checks  *ReviewChecks `json:"checks,omitempty"`
}

// Operation represents a durable asynchronous p1xd operation (DMN-020..022).
type Operation struct {
	ID         string     `json:"id"`
	Kind       string     `json:"kind"`
	Target     string     `json:"target"`
	State      string     `json:"state"` // queued | running | done | failed | rolled_back
	StartedAt  time.Time  `json:"started_at"`
	FinishedAt *time.Time `json:"finished_at,omitempty"`
	Error      string     `json:"error,omitempty"`
}

// Event is one persisted SSE progress frame belonging to an Operation.
type Event struct {
	OpID    string    `json:"op"`
	Seq     int64     `json:"seq"`
	At      time.Time `json:"at"`
	Level   string    `json:"level"` // info | ok | warn | fail
	Target  string    `json:"target,omitempty"`
	Message string    `json:"message"`
}
