// Package spec defines fixed addresses, ports, naming rules, sizes, and exit codes shared across p1x.
// Source of truth: p1x-specs/README.md and p1x-specs/specs/01..14.
package spec

import "regexp"

// Version is overridden at link time via -ldflags.
var Version = "0.1.0-dev"

// APIVersion is the p1xd API major version (API-001, API-002, ARC-002).
const APIVersion = 1

// Fixed network defaults (p1x-specs/README.md & 02-secure-space.md §4-§6).
const (
	DefaultVPNNet       = "10.8.0.0/24"
	DefaultVPNServerIP  = "10.8.0.1"
	DefaultVPNFirstPeer = "10.8.0.2"
	DefaultWGInterface  = "p1x0"
	DefaultWGPort       = 51820

	DefaultVMNet        = "10.9.0.0/16"
	DefaultVMBridgeBase = "br-p1x" // per-project bridge: br-p1x-<n> (A1)
	DefaultVMEgressTCP  = "22,80,443"

	DefaultSSHPort        = 22
	DefaultP1xdPort       = 7070
	DefaultMCPProxyPort   = 8080
	DefaultGuestMCPPort   = 3000
	DefaultOpenCodePort   = 4096
	DefaultLLMProxyPort   = 8787
	DefaultMoshPorts      = "60000:61000"
	DefaultDNSServerPort  = 53
	MMDSAddress           = "169.254.169.254"
	DefaultRollbackSec    = 180
	DefaultIdleStopMin    = 60
	DefaultActivityPollS  = 60
	DefaultLogRetainDays  = 30
	DefaultMaxCommitRAM   = 1.5
	DefaultTaskBudgetUSD  = 5.0
	DefaultVMDayBudgetUSD = 20.0
	DefaultMinUID         = 100000
	DefaultMaxRoles       = 8
)

// Fixed role IP last octets (PRJ-002).
const (
	RoleOctetFront       = 11
	RoleOctetAPI         = 12
	RoleOctetAgent       = 13
	RoleOctetCustomStart = 14
)

// Fixed exit codes (03-cli-conventions.md §6).
const (
	ExitOK                = 0
	ExitUnexpected        = 1
	ExitUsage             = 2
	ExitRemoteUnreachable = 3
	ExitCredentials       = 4
	ExitServerUnsuitable  = 5
	ExitConflict          = 6
	ExitInterrupted       = 130
)

// Naming validation regexes (01-architecture.md §5, 06-create-project.md §2, api/p1xd.openapi.yaml).
var (
	ProjectNameRe   = regexp.MustCompile(`^[a-z][a-z0-9-]{1,19}$`)
	RoleNameRe      = regexp.MustCompile(`^[a-z][a-z0-9]{1,11}$`)
	DeviceNameRe    = regexp.MustCompile(`^[a-z0-9][a-z0-9-]{0,31}$`)
	AssistantNameRe = regexp.MustCompile(`^[a-z][a-z0-9-]{1,23}$`)
	WGPublicKeyRe   = regexp.MustCompile(`^[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=$`)
)

// VMSizeSpec defines vCPU, RAM (MiB), and disk (GiB) per size (06-create-project.md §3).
type VMSizeSpec struct {
	Name    string
	VCPU    int
	MemMiB  int
	DiskGiB int
}

// VMSizes maps size names to resource specifications.
var VMSizes = map[string]VMSizeSpec{
	"small":  {Name: "small", VCPU: 2, MemMiB: 4096, DiskGiB: 20},
	"medium": {Name: "medium", VCPU: 4, MemMiB: 16384, DiskGiB: 40},
	"large":  {Name: "large", VCPU: 8, MemMiB: 32768, DiskGiB: 80},
}

// FixedRoleOctet returns the fixed last octet for built-in roles (0 if custom).
func FixedRoleOctet(role string) int {
	switch role {
	case "front":
		return RoleOctetFront
	case "api":
		return RoleOctetAPI
	case "agent":
		return RoleOctetAgent
	default:
		return 0
	}
}
