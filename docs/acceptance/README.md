# Human Acceptance Runbooks

Automated tests (unit, fake-provider, fake-Firecracker, mock-install, OpenAPI contract) verify logic locally, but **cannot** certify real Linux kernels, KVM/jailer isolation, WireGuard/iptables rollback under packet loss, live Git/OpenRouter providers, or signed macOS/Linux releases.

Each physical acceptance step from `p1x-specs/specs/12-testing-acceptance.md` §2 (`01.md` … `20.md`) and the security checklist (`security-checklist.md`) will be written here alongside its owning workstream so every requirement marked `status = human` in `.harness/requirements.csv` has an exact, repeatable procedure.
