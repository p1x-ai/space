#!/usr/bin/env bash
# mock-install-test.sh - runs install.sh end to end against fake ssh/scp/wg/wg-quick.
# Checks the order of steps, the confirmations, the lockdown and the files written locally.
# No server, no network, no root needed.
set -euo pipefail
SRC=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
mkdir -p "$T/bin" "$T/home" "$T/state" "$T/scripts/local"

cat > "$T/bin/ssh" <<'EOF'
#!/usr/bin/env bash
S=$FAKE_STATE; args=("$@"); i=0; target=""
while [ $i -lt ${#args[@]} ]; do a=${args[$i]}
  case "$a" in -o|-p|-i) i=$((i+2)); continue ;; esac
  target=$a; i=$((i+1)); break; done
cmd="${args[*]:$i}"
echo "ssh $target :: $cmd" >> "$S/log"
host=${target#*@}
if [ "$host" = 10.8.0.1 ] && [ ! -f "$S/vpn_up" ]; then exit 255; fi   # VPN not up yet
if [ "$host" != 10.8.0.1 ] && [ -f "$S/locked" ]; then exit 255; fi   # public SSH closed
case "$cmd" in
  *mktemp*) echo /tmp/p1x-setup.abc ;;
  *"p1x-server install"*)
     echo "P1X_SERVER_PUBKEY=SRVKEYxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx="
     echo "P1X_WG_PORT=51820"; echo "P1X_SERVER_VPN_IP=10.8.0.1"; echo "P1X_PEER_IP=10.8.0.2" ;;
  *"p1x-server lockdown"*) touch "$S/locked" ;;
esac
EOF
cat > "$T/bin/scp" <<'EOF'
#!/usr/bin/env bash
echo "scp $*" >> "$FAKE_STATE/log"
EOF
cat > "$T/bin/wg" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  genkey) echo "PRIVxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx=" ;;
  pubkey) cat >/dev/null; echo "LAPTOPPUBxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx=" ;;
esac
EOF
cat > "$T/bin/wg-quick" <<'EOF'
#!/usr/bin/env bash
echo "wg-quick $*" >> "$FAKE_STATE/log"; [ "$1" = up ] && touch "$FAKE_STATE/vpn_up"; exit 0
EOF
printf '#!/bin/sh\nexit 0\n' > "$T/bin/mosh"
printf '#!/bin/sh\nexit 0\n' > "$T/bin/ssh-keygen"
printf '#!/bin/sh\nshift; "$@"\n' > "$T/bin/sudo"          # "sudo -n cmd" -> cmd
chmod +x "$T/bin/"*

cp "$SRC/install.sh" "$T/scripts/"; cp -r "$SRC/server" "$T/scripts/"
sed "s#echo /etc/wireguard#echo $T/etc-wireguard#" "$SRC/local/wg-local.sh" > "$T/scripts/local/wg-local.sh"

fail() { echo "FAIL: $*"; echo "--- log:"; cat "$T/state/log"; exit 1; }

( cd "$T/scripts" && HOME="$T/home" FAKE_STATE="$T/state" PATH="$T/bin:$PATH" \
    bash install.sh --ssh debian@203.0.113.10 --identity "$T/home/id" --yes ) > "$T/out" 2>&1 \
  || { cat "$T/out"; fail "install.sh exited non-zero"; }

L="$T/state/log"
grep -q "p1x-server install --peer-pubkey 'LAPTOPPUB" "$L"     || fail "server install not called with laptop key"
n_confirm=$(grep -c "p1x-firewall confirm" "$L");  [ "$n_confirm" -eq 2 ] || fail "expected 2 confirms, got $n_confirm"
awk '/p1x-server install/{a=NR} /p1x-firewall confirm/{if(!b)b=NR} END{exit !(a<b)}' "$L" || fail "confirm before install"
grep -q "ssh debian@10.8.0.1 :: sudo -n p1x-server lockdown" "$L" || fail "lockdown not done over the VPN"
awk '/wg-quick up/{u=NR} /p1x-server lockdown/{l=NR} END{exit !(u<l)}' "$L"  || fail "lockdown before VPN up"
grep -q 'PublicKey = SRVKEY' "$T/etc-wireguard/p1x0.conf"     || fail "local WireGuard config missing server key"
grep -q 'AllowedIPs = 10.8.0.0/24,10.9.0.0/16' "$T/etc-wireguard/p1x0.conf" || fail "not a split tunnel"
[ "$(stat -c %a "$T/etc-wireguard/p1x0.conf")" = 600 ]        || fail "WireGuard config not 0600"
[ "$(stat -c %a "$T/home/.config/p1x/wg/203-0-113-10.key")" = 600 ] || fail "private key not 0600"
grep -q 'locked        = true' "$T/home/.config/p1x/remotes/203-0-113-10.toml" || fail "profile not saved"
grep -q 'Host p1x-203-0-113-10' "$T/home/.ssh/config"         || fail "ssh config entry missing"
grep -q 'public SSH is closed' "$T/out"                       || fail "did not verify public SSH is closed"

# idempotent ssh config: run again, still one block
( cd "$T/scripts" && HOME="$T/home" FAKE_STATE="$T/state" PATH="$T/bin:$PATH" \
    bash install.sh --ssh debian@203.0.113.10 --yes --no-lockdown ) > /dev/null 2>&1 || true
[ "$(grep -c 'BEGIN p1x 203-0-113-10' "$T/home/.ssh/config")" = 1 ] || fail "duplicate ssh config block"

echo "PASS: install.sh mock end-to-end ($(wc -l < "$L") calls checked)"
