# Context Pack: `ws/11-dist-upgrade`

Owning requirements: **8**

## Fixed Values (from `internal/spec`)
- VPN: `10.8.0.0/24` (`p1x0`, server `10.8.0.1`, UDP `51820`)
- VMs: `10.9.n.0/24` on per-project bridge `br-p1x-<n>` (gw `.1`, `front` `.11`, `api` `.12`, `agent` `.13`, custom `.14`+)
- API: `https://10.8.0.1:7070` (TLS pinned, SHA-256 bearer) · MCP proxy: `http://10.8.0.1:8080/project-<name>/<role>/mcp`
- Guest: OpenCode `:4096` · MCP `:3000` · LLM proxy `127.0.0.1:8787/as/<assistant>/api/v1`
- CLI naming update: `p1x teleport` (alias `connect`) opens `<project-name>/<role>` list

## Requirements

- **PKG-001** (`11-packaging-release.md`, M4, R5): All ways MUST deliver byte-identical binaries for a given version and platform (except source builds).
- **PKG-010** (`11-packaging-release.md`, M4, R1): `checksums.txt` MUST be signed (Sigstore cosign, keyless, from the release workflow); `p1x upgrade` verifies the signature before replacing itself.
- **PKG-011** (`11-packaging-release.md`, M4, R5): Builds are reproducible (`-trimpath`, fixed build date from the tag).
- **PKG-020** (`11-packaging-release.md`, M4, R5): No `postinstall` download scripts (they break in locked-down environments).
- **PKG-021** (`11-packaging-release.md`, M4, R5): If no platform package matches, the launcher prints the supported platforms and the Homebrew / release download alternatives.
- **PKG-030** (`11-packaging-release.md`, M4, R1): `p1x upgrade` replaces the CLI (when it was installed from a release, Homebrew or npm, it tells the user to use that tool instead).
- **PKG-031** (`11-packaging-release.md`, M4, R1): `p1x upgrade --remote` copies the CLI's own binary to the server, restarts p1xd, rebuilds the golden image if its recipe changed, and keeps microVMs on their current image (VM-011).
- **PKG-032** (`11-packaging-release.md`, M4, R5): The CLI and p1xd must have the same major version (ARC-002).
