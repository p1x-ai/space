package spec_test

import (
	"testing"

	"github.com/p1x-ai/space/internal/spec"
)

func TestFixedValuesAndNaming(t *testing.T) {
	if spec.DefaultWGPort != 51820 || spec.DefaultP1xdPort != 7070 || spec.DefaultMCPProxyPort != 8080 {
		t.Fatalf("unexpected default ports")
	}
	if spec.FixedRoleOctet("front") != 11 || spec.FixedRoleOctet("api") != 12 || spec.FixedRoleOctet("agent") != 13 || spec.FixedRoleOctet("billing") != 0 {
		t.Fatalf("unexpected fixed role octets")
	}
	validProjects := []string{"crm", "prospection", "a1", "my-app-2"}
	for _, p := range validProjects {
		if !spec.ProjectNameRe.MatchString(p) {
			t.Errorf("expected valid project name %q", p)
		}
	}
	invalidProjects := []string{"", "a", "1crm", "CRM", "bad_name", "this-project-name-is-way-too-long"}
	for _, p := range invalidProjects {
		if spec.ProjectNameRe.MatchString(p) {
			t.Errorf("expected invalid project name %q", p)
		}
	}
	if !spec.RoleNameRe.MatchString("billing") || spec.RoleNameRe.MatchString("bad-role") || spec.RoleNameRe.MatchString("x") {
		t.Errorf("unexpected RoleNameRe behavior")
	}
}
