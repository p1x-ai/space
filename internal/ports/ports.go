// Package ports defines the 6 external boundary interfaces frozen in Phase 0
// so parallel workstreams compile and test cleanly against internal/fakes.
package ports

import (
	"context"
	"time"
)

// Clock abstracts wall-clock time for deterministic idle-stop, rollback, and budget tests.
type Clock interface {
	Now() time.Time
}

// SSHResult captures the outcome of a remote SSH command.
type SSHResult struct {
	Stdout   string
	Stderr   string
	ExitCode int
}

// SSHRunner executes commands and file copies against a remote host.
type SSHRunner interface {
	Run(ctx context.Context, host string, port int, user, identity string, cmd string) (SSHResult, error)
	Copy(ctx context.Context, host string, port int, user, identity string, localPath, remotePath string) error
}

// Keychain stores and retrieves sensitive local tokens (CLI-020).
type Keychain interface {
	Get(service, account string) (string, error)
	Set(service, account, secret string) error
	Delete(service, account string) error
}

// VMConfig describes a jailed Firecracker microVM with 3-drive storage.
type VMConfig struct {
	Name          string
	Project       string
	Role          string
	UID           int
	GID           int
	VCPU          int
	MemMiB        int
	Bridge        string
	Tap           string
	IP            string
	BaseImagePath string // /dev/vda RO
	ToolImagePath string // /dev/vdb RO
	DataImagePath string // /dev/vdc RW
	KernelPath    string
	MMDSPayload   map[string]any
}

// Firecracker manages microVM lifecycle and metadata delivery.
type Firecracker interface {
	Start(ctx context.Context, cfg VMConfig) error
	Stop(ctx context.Context, vmName string, grace time.Duration) error
	IsRunning(ctx context.Context, vmName string) (bool, error)
}

// Network manages per-project L2 bridges, taps, WireGuard peers, and DNS reload.
type Network interface {
	EnsureProjectBridge(ctx context.Context, bridgeName, gatewayCIDR string) error
	DeleteProjectBridge(ctx context.Context, bridgeName string) error
	EnsureTap(ctx context.Context, tapName, bridgeName string) error
	DeleteTap(ctx context.Context, tapName string) error
	ReloadDNS(ctx context.Context, hosts map[string]string) error
}

// RepoInfo summarizes a Git repository returned by a provider.
type RepoInfo struct {
	FullName      string
	SSHURL        string
	Private       bool
	DefaultBranch string
}

// GitProvider abstracts GitHub, GitLab, Bitbucket, and generic SSH hosts.
type GitProvider interface {
	ValidateToken(ctx context.Context) (account string, canManageDeployKeys bool, err error)
	ListRepos(ctx context.Context, query string) ([]RepoInfo, error)
	CreateRepo(ctx context.Context, name string, private bool) (RepoInfo, error)
	AddDeployKey(ctx context.Context, repo, title, pubKey string, readOnly bool) (keyID string, err error)
	DeleteDeployKey(ctx context.Context, repo, keyID string) error
	OpenPullRequest(ctx context.Context, repo, headBranch, baseBranch, title, body string) (prURL string, err error)
}

// OpenCodeSession represents a session returned by the OpenCode server API (DMN-032, Q3).
type OpenCodeSession struct {
	ID        string
	Title     string
	Branch    string
	Running   bool
	UpdatedAt time.Time
}

// OpenCodeClient abstracts the local OpenCode server (:4096) inside a microVM.
type OpenCodeClient interface {
	RunAgentPrompt(ctx context.Context, agent, prompt string) (sessionID string, output string, err error)
	LatestSession(ctx context.Context) (*OpenCodeSession, error)
	AbortSession(ctx context.Context, sessionID string) error
}
