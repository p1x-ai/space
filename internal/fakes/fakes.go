// Package fakes provides deterministic in-memory implementations of internal/ports for fast unit & integration tests.
package fakes

import (
	"context"
	"errors"
	"fmt"
	"sync"
	"time"

	"github.com/p1x-ai/space/internal/ports"
)

// Clock is a controllable test clock.
type Clock struct {
	mu  sync.Mutex
	now time.Time
}

func NewClock(t time.Time) *Clock { return &Clock{now: t} }

func (c *Clock) Now() time.Time {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.now
}

func (c *Clock) Advance(d time.Duration) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.now = c.now.Add(d)
}

// Keychain is an in-memory Keychain fake.
type Keychain struct {
	mu   sync.Mutex
	data map[string]string
}

func NewKeychain() *Keychain { return &Keychain{data: make(map[string]string)} }

func (k *Keychain) Get(service, account string) (string, error) {
	k.mu.Lock()
	defer k.mu.Unlock()
	v, ok := k.data[service+"/"+account]
	if !ok {
		return "", errors.New("secret not found")
	}
	return v, nil
}

func (k *Keychain) Set(service, account, secret string) error {
	k.mu.Lock()
	defer k.mu.Unlock()
	k.data[service+"/"+account] = secret
	return nil
}

func (k *Keychain) Delete(service, account string) error {
	k.mu.Lock()
	defer k.mu.Unlock()
	delete(k.data, service+"/"+account)
	return nil
}

// SSHRunner records commands and delegates to an optional handler.
type SSHRunner struct {
	mu      sync.Mutex
	Calls   []string
	Handler func(host string, port int, user, cmd string) (ports.SSHResult, error)
}

func (s *SSHRunner) Run(_ context.Context, host string, port int, user, _ string, cmd string) (ports.SSHResult, error) {
	s.mu.Lock()
	s.Calls = append(s.Calls, fmt.Sprintf("%s@%s:%d %s", user, host, port, cmd))
	h := s.Handler
	s.mu.Unlock()
	if h != nil {
		return h(host, port, user, cmd)
	}
	return ports.SSHResult{}, nil
}

func (s *SSHRunner) Copy(_ context.Context, host string, port int, user, _ string, localPath, remotePath string) error {
	s.mu.Lock()
	s.Calls = append(s.Calls, fmt.Sprintf("scp %s -> %s@%s:%d:%s", localPath, user, host, port, remotePath))
	s.mu.Unlock()
	return nil
}

// Firecracker is an in-memory microVM runtime fake.
type Firecracker struct {
	mu      sync.Mutex
	Running map[string]ports.VMConfig
}

func NewFirecracker() *Firecracker {
	return &Firecracker{Running: make(map[string]ports.VMConfig)}
}

func (f *Firecracker) Start(_ context.Context, cfg ports.VMConfig) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.Running[cfg.Name] = cfg
	return nil
}

func (f *Firecracker) Stop(_ context.Context, vmName string, _ time.Duration) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	delete(f.Running, vmName)
	return nil
}

func (f *Firecracker) IsRunning(_ context.Context, vmName string) (bool, error) {
	f.mu.Lock()
	defer f.mu.Unlock()
	_, ok := f.Running[vmName]
	return ok, nil
}

// Network is an in-memory bridge/tap/DNS fake.
type Network struct {
	mu      sync.Mutex
	Bridges map[string]string
	Taps    map[string]string
	Hosts   map[string]string
}

func NewNetwork() *Network {
	return &Network{
		Bridges: make(map[string]string),
		Taps:    make(map[string]string),
		Hosts:   make(map[string]string),
	}
}

func (n *Network) EnsureProjectBridge(_ context.Context, bridgeName, gatewayCIDR string) error {
	n.mu.Lock()
	defer n.mu.Unlock()
	n.Bridges[bridgeName] = gatewayCIDR
	return nil
}

func (n *Network) DeleteProjectBridge(_ context.Context, bridgeName string) error {
	n.mu.Lock()
	defer n.mu.Unlock()
	delete(n.Bridges, bridgeName)
	return nil
}

func (n *Network) EnsureTap(_ context.Context, tapName, bridgeName string) error {
	n.mu.Lock()
	defer n.mu.Unlock()
	n.Taps[tapName] = bridgeName
	return nil
}

func (n *Network) DeleteTap(_ context.Context, tapName string) error {
	n.mu.Lock()
	defer n.mu.Unlock()
	delete(n.Taps, tapName)
	return nil
}

func (n *Network) ReloadDNS(_ context.Context, hosts map[string]string) error {
	n.mu.Lock()
	defer n.mu.Unlock()
	n.Hosts = make(map[string]string, len(hosts))
	for k, v := range hosts {
		n.Hosts[k] = v
	}
	return nil
}
