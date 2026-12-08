# 11 — Packaging and release

## 1. Ways to get p1x

| Way | Command | Notes |
|---|---|---|
| Homebrew (macOS, Linux) | `brew install <org>/tap/p1x` | Formula depends on `wireguard-tools` and `mosh`. |
| npm (global) | `npm install -g p1x` | Installs the binary for the current OS/CPU. |
| npx (no install) | `npx p1x@latest <command>` | Same package; good for a first try and CI. |
| From source | `git clone https://github.com/<org>/p1x && cd p1x && make install` | Needs Go (version in `go.mod`). Installs to `~/.local/bin`. |
| Direct | GitHub Releases: `p1x_<version>_<os>_<arch>.tar.gz` | With `checksums.txt` and its signature. |

**PKG-001** All ways MUST deliver byte-identical binaries for a given version and platform (except source builds).

## 2. Platforms

| OS | CPU | Role |
|---|---|---|
| macOS 13+ | arm64, x86_64 | CLI |
| Linux (glibc or static) | x86_64, arm64 | CLI and server (`p1x daemon`, `p1x guest …`) |
| Windows | — | not supported; use WSL2 (Linux build) |

Binaries are static (`CGO_ENABLED=0`), so the same Linux binary runs on the laptop, the server and in microVMs.

## 3. Build

- GoReleaser builds all platforms, `checksums.txt`, the Homebrew formula (tap repository
  `<org>/homebrew-tap`) and the npm packages.
- **PKG-010** `checksums.txt` MUST be signed (Sigstore cosign, keyless, from the release workflow);
  `p1x upgrade` verifies the signature before replacing itself.
- **PKG-011** Builds are reproducible (`-trimpath`, fixed build date from the tag).

## 4. npm layout

```
p1x                       main package: bin/p1x.js (small launcher), no binary
@p1x/cli-darwin-arm64     optionalDependency, "os": ["darwin"], "cpu": ["arm64"], contains the binary
@p1x/cli-darwin-x64
@p1x/cli-linux-x64
@p1x/cli-linux-arm64
```

- The launcher resolves the installed platform package and `exec`s its binary with the same arguments.
- **PKG-020** No `postinstall` download scripts (they break in locked-down environments).
- **PKG-021** If no platform package matches, the launcher prints the supported platforms and the
  Homebrew / release download alternatives.

## 5. Local dependencies

| Tool | Needed for | brew | npm / npx / source |
|---|---|---|---|
| ssh | install, connect | system | system |
| wireguard-tools | VPN | dependency | installed by `p1x install` (asks for sudo), or `p1x doctor` prints the command |
| mosh | terminal on weak networks | dependency | same as above; optional (falls back to ssh) |

## 6. Versions and upgrades

- Semantic versioning. `0.x` while the API may change.
- **PKG-030** `p1x upgrade` replaces the CLI (when it was installed from a release, Homebrew or npm,
  it tells the user to use that tool instead).
- **PKG-031** `p1x upgrade --remote` copies the CLI's own binary to the server, restarts p1xd, rebuilds
  the golden image if its recipe changed, and keeps microVMs on their current image (VM-011).
- **PKG-032** The CLI and p1xd must have the same major version (ARC-002).

## 7. Repository layout (source)

```
cmd/p1x/            main
internal/cli/       commands, prompts (TUI), output
internal/daemon/    p1xd: API, operations, activity, idle stop
internal/guest/     guest init, MCP server, LLM proxy
internal/vm/        Firecracker + jailer, images, networking
internal/secure/    WireGuard, firewall rendering, rollback protocol
assets/             embedded scripts, unit files, templates (from scripts/ in this spec)
api/                p1xd.openapi.yaml (source of truth; server stubs generated)
```
