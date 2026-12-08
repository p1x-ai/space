#!/usr/bin/env bash
# wg-local.sh - WireGuard on the user's computer (macOS, Debian/Ubuntu, Fedora, Arch).
#
#   wg-local.sh deps                          install wireguard-tools, mosh (asks for sudo)
#   wg-local.sh keygen --remote <name>        create (or reuse) this computer's key pair; prints the public key
#   wg-local.sh up --remote <name> --server-pubkey <key> --endpoint <host:port>
#                  --address <10.8.0.2/24> [--allowed-ips 10.8.0.0/24,10.9.0.0/16] [--autostart]
#   wg-local.sh down   --remote <name>
#   wg-local.sh status --remote <name>
#
# Split tunnel: only the p1x networks go through the VPN; normal internet traffic and DNS
# are not touched. The private key never leaves this computer.
set -euo pipefail

P1X_HOME=${P1X_HOME:-${XDG_CONFIG_HOME:-$HOME/.config}/p1x}
KEY_DIR="$P1X_HOME/wg"
OS=$(uname -s)

die()  { echo "wg-local: error: $1" >&2; exit "${2:-1}"; }
ok()   { echo "  ok   $*" >&2; }
warn() { echo "  warn $*" >&2; }

sudo_() { if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi; }

wg_dir() {
  if [ "$OS" = Darwin ]; then echo "$(brew --prefix)/etc/wireguard"; else echo /etc/wireguard; fi
}

# Interface name: one per remote, p1x0, p1x1, ... (kept in $P1X_HOME/wg/<remote>.iface)
iface_for() {
  local remote=$1 f="$KEY_DIR/$1.iface" n=0
  if [ -f "$f" ]; then cat "$f"; return; fi
  while [ -n "$(grep -lx "p1x$n" "$KEY_DIR"/*.iface 2>/dev/null || true)" ]; do n=$((n + 1)); done
  echo "p1x$n" > "$f"; echo "p1x$n"
}

cmd_deps() {
  local missing=()
  command -v wg >/dev/null 2>&1       || missing+=(wireguard-tools)
  command -v wg-quick >/dev/null 2>&1 || missing+=(wireguard-tools)
  command -v mosh >/dev/null 2>&1     || missing+=(mosh)
  command -v ssh >/dev/null 2>&1      || die "ssh is missing: install OpenSSH first" 1
  if [ ${#missing[@]} -eq 0 ]; then ok "wireguard-tools and mosh already installed"; return 0; fi
  echo "  installing: wireguard-tools mosh" >&2
  if [ "$OS" = Darwin ]; then
    command -v brew >/dev/null 2>&1 || die "Homebrew is needed on macOS: https://brew.sh" 1
    brew install wireguard-tools mosh
  elif command -v apt-get >/dev/null 2>&1; then
    sudo_ apt-get update -qq && sudo_ apt-get install -y wireguard-tools mosh
  elif command -v dnf >/dev/null 2>&1; then
    sudo_ dnf install -y wireguard-tools mosh
  elif command -v pacman >/dev/null 2>&1; then
    sudo_ pacman -S --needed --noconfirm wireguard-tools mosh
  else
    die "unknown package manager: install wireguard-tools and mosh, then run again" 1
  fi
  ok "wireguard-tools and mosh installed"
}

cmd_keygen() {
  [ "${1:-}" = --remote ] || die "usage: keygen --remote <name>" 2
  local remote=$2
  mkdir -p "$KEY_DIR"; chmod 700 "$P1X_HOME" "$KEY_DIR"
  if [ ! -f "$KEY_DIR/$remote.key" ]; then
    (umask 077; wg genkey > "$KEY_DIR/$remote.key")
    wg pubkey < "$KEY_DIR/$remote.key" > "$KEY_DIR/$remote.pub"
    ok "new key pair for remote $remote"
  fi
  cat "$KEY_DIR/$remote.pub"
}

local_overlap_warning() {
  local addrs=""
  if [ "$OS" = Darwin ]; then addrs=$(ifconfig 2>/dev/null | awk '/inet /{print $2}' || true)
  elif command -v ip >/dev/null 2>&1; then addrs=$(ip -o -4 addr show 2>/dev/null | awk '{print $4}' | cut -d/ -f1 || true)
  fi
  if echo "$addrs" | grep -qE '^10\.(8\.0|9)\.'; then
    warn "this computer already has an address in 10.8.0.0/24 or 10.9.0.0/16: routes may clash"
  fi
}

cmd_up() {
  local remote="" spub="" endpoint="" address="" allowed="10.8.0.0/24,10.9.0.0/16" autostart=0
  while [ $# -gt 0 ]; do case "$1" in
    --remote) remote=$2; shift 2 ;; --server-pubkey) spub=$2; shift 2 ;;
    --endpoint) endpoint=$2; shift 2 ;; --address) address=$2; shift 2 ;;
    --allowed-ips) allowed=$2; shift 2 ;; --autostart) autostart=1; shift ;;
    *) die "up: unknown option $1" 2 ;; esac; done
  [ -n "$remote" ] && [ -n "$spub" ] && [ -n "$endpoint" ] && [ -n "$address" ] || die "up: missing options" 2
  [ -f "$KEY_DIR/$remote.key" ] || die "no key for $remote: run keygen first" 2
  local iface dir tmp
  iface=$(iface_for "$remote"); dir=$(wg_dir)
  local_overlap_warning
  tmp=$(mktemp); chmod 600 "$tmp"
  cat > "$tmp" <<EOF
# p1x remote: $remote (written by wg-local.sh)
[Interface]
PrivateKey = $(cat "$KEY_DIR/$remote.key")
Address = $address

[Peer]
PublicKey = $spub
Endpoint = $endpoint
AllowedIPs = $allowed
PersistentKeepalive = 25
EOF
  sudo_ mkdir -p "$dir"; sudo_ chmod 700 "$dir"
  sudo_ install -m 600 "$tmp" "$dir/$iface.conf"; rm -f "$tmp"
  local wgq; wgq=$(command -v wg-quick)      # absolute path: sudo may not see Homebrew's PATH
  sudo_ "$wgq" down "$iface" >/dev/null 2>&1 || true
  sudo_ "$wgq" up "$iface" >/dev/null 2>&1 || sudo_ "$wgq" up "$iface"
  ok "tunnel $iface up: $address -> $endpoint (only $allowed goes through it)"
  if [ "$autostart" = 1 ]; then
    if [ "$OS" = Linux ] && command -v systemctl >/dev/null 2>&1; then
      sudo_ systemctl enable --quiet "wg-quick@$iface"; ok "starts at boot (wg-quick@$iface)"
    else
      warn "autostart on macOS: import $dir/$iface.conf in the WireGuard app, or run 'p1x vpn up' after login"
    fi
  fi
  echo "$iface"
}

cmd_down() {
  [ "${1:-}" = --remote ] || die "usage: down --remote <name>" 2
  sudo_ "$(command -v wg-quick)" down "$(iface_for "$2")"
}

cmd_status() {
  [ "${1:-}" = --remote ] || die "usage: status --remote <name>" 2
  sudo_ "$(command -v wg)" show "$(iface_for "$2")"
}

case "${1:-}" in
  deps)   cmd_deps ;;
  keygen) shift; cmd_keygen "$@" ;;
  up)     shift; cmd_up "$@" ;;
  down)   shift; cmd_down "$@" ;;
  status) shift; cmd_status "$@" ;;
  *) sed -n '2,12p' "$0"; exit 2 ;;
esac
