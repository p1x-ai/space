#!/usr/bin/env bash
# firewall-netns-test.sh - applies p1x-firewall for real inside a throw-away network
# namespace and checks profiles, atomic apply, confirm and automatic rollback.
# Needs root (or a user namespace: unshare -r) and iptables. Touches nothing on the host.
set -euo pipefail
SRC=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
printf 'PUB_IF=eth0\n' > "$T/network.env"

unshare -n bash -s "$SRC/server/p1x-firewall" "$T" <<'EOF'
set -euo pipefail
F=$1; T=$2
export P1X_CONF=$T/network.env P1X_STATE_DIR=$T/state P1X_FW_ROLLBACK_SECONDS=2
fail() { echo "FAIL: $*"; iptables-save; exit 1; }
pub_ssh() { iptables -S P1X-IN-PUBLIC 2>/dev/null | grep -c -- '--dport 22' || true; }

iptables -A INPUT -p tcp --dport 9999 -j ACCEPT                  # a foreign rule
"$F" apply bootstrap >/dev/null
[ "$(pub_ssh)" = 3 ]                                 || fail "bootstrap: public SSH rules"
iptables -S INPUT | grep -q -- '-P INPUT DROP'       || fail "INPUT policy is not DROP"
iptables -S FORWARD | grep -q -- '-P FORWARD DROP'   || fail "FORWARD policy is not DROP"
"$F" confirm >/dev/null

"$F" apply locked >/dev/null
[ "$(pub_ssh)" = 0 ]                                 || fail "locked: public SSH still open"
iptables -S P1X-IN-PUBLIC | grep -q -- '--dport 51820' || fail "locked: WireGuard closed"
iptables -S P1X-IN-VPN | grep -q -- '--dport 22'     || fail "locked: SSH over VPN closed"
sleep 4                                              # not confirmed -> rollback
[ "$(pub_ssh)" = 3 ]                                 || fail "no automatic rollback to bootstrap"

"$F" apply locked >/dev/null; "$F" apply locked >/dev/null   # twice in a row
sleep 4
[ "$(pub_ssh)" = 3 ]                                 || fail "double apply did not roll back to last confirmed"

"$F" apply locked >/dev/null; "$F" confirm >/dev/null; sleep 3
[ "$(pub_ssh)" = 0 ]                                 || fail "confirmed locked profile was rolled back"
iptables -S INPUT | grep -q 9999 && fail "foreign rule survived (p1x must own the table)"
ip6tables -S INPUT | grep -q -- '-P INPUT DROP'      || fail "IPv6 INPUT policy is not DROP"
ip6tables -S INPUT | grep -q ipv6-icmp               || fail "IPv6 ICMP (neighbour discovery) blocked"
iptables -t nat -S POSTROUTING | grep -q 'MASQUERADE' || fail "no NAT for microVMs"
iptables -S P1X-FWD | grep -q 'dports 22,80,443'     || fail "microVM egress not limited"
echo "PASS: firewall profiles, atomic apply, confirm, automatic rollback"
EOF
