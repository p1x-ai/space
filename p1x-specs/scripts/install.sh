#!/usr/bin/env bash
# install.sh - create the p1x secure space between this computer and a server.
# Prototype of "p1x install --remote --ssh <user>@<host>". Run on the user's computer.
#
#   ./install.sh --ssh debian@203.0.113.10 [--port 22] [--identity ~/.ssh/id_ed25519]
#                [--name <remote>] [--wg-port 51820] [--peer-ip 10.8.0.2]
#                [--no-lockdown] [--no-ssh-hardening] [--no-ssh-config] [--yes]
#
# What it does
#   1. checks this computer (ssh, wireguard-tools, mosh) and the server (key login, sudo)
#   2. creates this computer's WireGuard key (the private key never leaves it)
#   3. installs the server side: WireGuard, kernel settings, SSH hardening, firewall
#   4. proves a NEW public SSH connection still works, then confirms the firewall
#   5. brings the tunnel up here and proves SSH works through it (10.8.0.1)
#   6. locks the firewall: only WireGuard (UDP) stays public; proves access, confirms
#   7. saves the remote in ~/.config/p1x and adds "ssh p1x-<remote>" to ~/.ssh/config
# Every firewall change rolls back by itself after 180 s unless confirmed: no lock-out.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
WGL="$HERE/local/wg-local.sh"
P1X_HOME=${P1X_HOME:-${XDG_CONFIG_HOME:-$HOME/.config}/p1x}

TARGET="" PORT=22 IDENTITY="" NAME="" WG_PORT=51820 PEER_IP=10.8.0.2
LOCKDOWN=1 HARDEN=1 SSH_CONFIG=1 YES=0

die()  { echo "install: error: $1" >&2; exit "${2:-1}"; }
step() { printf '\n\033[1m%s\033[0m\n' "$*" >&2; }
ok()   { echo "  ok   $*" >&2; }
warn() { echo "  warn $*" >&2; }

while [ $# -gt 0 ]; do case "$1" in
  --ssh) TARGET=$2; shift 2 ;; --port) PORT=$2; shift 2 ;; --identity) IDENTITY=$2; shift 2 ;;
  --name) NAME=$2; shift 2 ;; --wg-port) WG_PORT=$2; shift 2 ;; --peer-ip) PEER_IP=$2; shift 2 ;;
  --no-lockdown) LOCKDOWN=0; shift ;; --no-ssh-hardening) HARDEN=0; shift ;;
  --no-ssh-config) SSH_CONFIG=0; shift ;; --yes|-y) YES=1; shift ;;
  -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
  *) die "unknown option $1 (see --help)" 2 ;; esac; done

[[ "$TARGET" == *@* ]] || die "--ssh <user>@<host> is required, e.g. --ssh debian@203.0.113.10" 2
USER_=${TARGET%@*}; HOST=${TARGET#*@}
[ -n "$NAME" ] || NAME=$(echo "$HOST" | tr '.:' '--' | tr -cd 'a-zA-Z0-9-' | tr '[:upper:]' '[:lower:]')
SERVER_VPN_IP=10.8.0.1

SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new
          -o ServerAliveInterval=15 -o ServerAliveCountMax=4)
[ -n "$IDENTITY" ] && SSH_OPTS+=(-i "$IDENTITY" -o IdentitiesOnly=yes)

ssh_pub() { ssh "${SSH_OPTS[@]}" -p "$PORT" "$USER_@$HOST" "$@"; }
ssh_vpn() { ssh "${SSH_OPTS[@]}" -p 22 "$USER_@$SERVER_VPN_IP" "$@"; }
SUDO=""; [ "$USER_" = root ] || SUDO="sudo -n"

retry() { local n=$1; shift; for _ in $(seq "$n"); do "$@" && return 0; sleep 2; done; return 1; }

# ---------------------------------------------------------------------------------------
step "1/7  Checking this computer"
bash "$WGL" deps

step "1/7  Checking $USER_@$HOST"
ssh_pub true 2>/dev/null || die "SSH login failed. p1x needs key login: ssh-copy-id -p $PORT $USER_@$HOST" 3
ok "SSH key login"
ssh_pub "$SUDO true" 2>/dev/null || die "$USER_ needs passwordless sudo (default on Debian/Ubuntu cloud images), or use root" 3
ok "sudo"
FPR=$(ssh-keygen -F "$HOST" -l 2>/dev/null | awk '/SHA256/{print $3; exit}' || true)
[ -n "$FPR" ] && ok "server host key $FPR (compare with your provider's console if unsure)"
if [ "$YES" = 0 ]; then
  echo >&2
  echo "  This will install WireGuard and a firewall on $HOST, disable SSH passwords," >&2
  echo "  and (unless --no-lockdown) close public SSH: afterwards the server is reachable" >&2
  echo "  only through the VPN from this computer. Every step rolls back if access breaks." >&2
  read -r -p "  Continue? [y/N] " a; [[ "$a" =~ ^[yY] ]] || die "cancelled" 1
fi

# ---------------------------------------------------------------------------------------
step "2/7  WireGuard key for this computer"
LAPTOP_PUB=$(bash "$WGL" keygen --remote "$NAME")
ok "public key $LAPTOP_PUB"

# ---------------------------------------------------------------------------------------
step "3/7  Installing the server side (about 1 minute)"
RDIR=$(ssh_pub 'mktemp -d /tmp/p1x-setup.XXXXXX')
scp -q "${SSH_OPTS[@]}" -P "$PORT" "$HERE/server/p1x-server" "$HERE/server/p1x-firewall" "$USER_@$HOST:$RDIR/"
EXTRA=""; [ "$HARDEN" = 1 ] || EXTRA="--no-ssh-hardening"
OUT=$(ssh_pub "$SUDO bash $RDIR/p1x-server install --peer-pubkey '$LAPTOP_PUB' --peer-name '$(hostname -s | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9-' | cut -c1-32)' --peer-ip $PEER_IP --wg-port $WG_PORT $EXTRA") \
  || die "server install failed; see /var/log/p1x/install.log on the server (the firewall rolls back by itself)" 1
ssh_pub "rm -rf $RDIR" || true

SERVER_PUB=""
while IFS='=' read -r k v; do            # plain loop: works with macOS bash 3.2
  case "$k" in
    P1X_SERVER_PUBKEY) SERVER_PUB=$v ;;
    P1X_SERVER_VPN_IP) SERVER_VPN_IP=$v ;;
  esac
done <<< "$OUT"
[ -n "$SERVER_PUB" ] || die "server did not return its WireGuard key" 1

# ---------------------------------------------------------------------------------------
step "4/7  Confirming the bootstrap firewall"
retry 3 ssh_pub true || die "a new SSH connection fails: the firewall will roll back within 3 minutes" 1
ssh_pub "$SUDO p1x-firewall confirm" >/dev/null
ok "new public SSH connection works; firewall confirmed (WireGuard + SSH public, rest closed)"

# ---------------------------------------------------------------------------------------
step "5/7  Starting the VPN on this computer"
IFACE=$(bash "$WGL" up --remote "$NAME" --server-pubkey "$SERVER_PUB" \
          --endpoint "$HOST:$WG_PORT" --address "$PEER_IP/24")
retry 8 ssh_vpn true 2>/dev/null \
  || die "no SSH through the VPN. Is UDP $WG_PORT allowed in your provider's firewall / security group?" 3
ok "SSH through the VPN: $USER_@$SERVER_VPN_IP"

# ---------------------------------------------------------------------------------------
if [ "$LOCKDOWN" = 1 ]; then
  step "6/7  Locking the server: only WireGuard stays public"
  ssh_vpn "$SUDO p1x-server lockdown" >/dev/null
  retry 3 ssh_vpn true || die "new SSH through the VPN fails after lockdown: rolling back within 3 minutes" 1
  ssh_vpn "$SUDO p1x-firewall confirm" >/dev/null
  ok "locked and confirmed"
  if ssh "${SSH_OPTS[@]}" -o ConnectTimeout=5 -p "$PORT" "$USER_@$HOST" true 2>/dev/null; then
    warn "public SSH still answers (another firewall in front may be forwarding it); check your provider"
  else
    ok "public SSH is closed"
  fi
else
  step "6/7  Lockdown skipped (--no-lockdown): public SSH stays open"
fi

# ---------------------------------------------------------------------------------------
step "7/7  Saving remote \"$NAME\""
mkdir -p "$P1X_HOME/remotes"; chmod 700 "$P1X_HOME"
cat > "$P1X_HOME/remotes/$NAME.toml" <<EOF
# written by install.sh
name          = "$NAME"
public_host   = "$HOST"
ssh_user      = "$USER_"
ssh_port      = $PORT
vpn_server_ip = "$SERVER_VPN_IP"
vpn_address   = "$PEER_IP/24"
wg_interface  = "$IFACE"
wg_port       = $WG_PORT
server_pubkey = "$SERVER_PUB"
locked        = $([ "$LOCKDOWN" = 1 ] && echo true || echo false)
EOF
echo "$NAME" > "$P1X_HOME/current"
ok "$P1X_HOME/remotes/$NAME.toml"

if [ "$SSH_CONFIG" = 1 ]; then
  mkdir -p "$HOME/.ssh"; touch "$HOME/.ssh/config"; chmod 600 "$HOME/.ssh/config"
  tmp=$(mktemp)
  awk -v b="# BEGIN p1x $NAME" -v e="# END p1x $NAME" '$0==b{s=1} !s{print} $0==e{s=0}' "$HOME/.ssh/config" > "$tmp"
  {
    cat "$tmp"
    echo "# BEGIN p1x $NAME"
    echo "Host p1x-$NAME"
    echo "  HostName $SERVER_VPN_IP"
    echo "  User $USER_"
    [ -n "$IDENTITY" ] && echo "  IdentityFile $IDENTITY"
    echo "# END p1x $NAME"
  } > "$HOME/.ssh/config"; rm -f "$tmp"
  ok "ssh p1x-$NAME   (mosh p1x-$NAME works too)"
fi

cat >&2 <<EOF

Done. Secure space ready:
  this computer  $PEER_IP  --WireGuard udp/$WG_PORT-->  $SERVER_VPN_IP  $HOST
  public ports on the server: UDP $WG_PORT$([ "$LOCKDOWN" = 1 ] || echo ", TCP $PORT (SSH)")
  VPN off / on:  sudo wg-quick down $IFACE   /   sudo wg-quick up $IFACE
EOF
