#!/usr/bin/env bash
# Set qBittorrent Session\InterfaceAddress to the dhcpcd-generated stable
# IPv6 address (scope global dynamic mngtmpaddr noprefixroute, RFC 7217
# slaac private) before launching qbittorrent. Falls back to "::" so the
# kernel picks the source address, immune to any address rotation.
set -u

conf="${XDG_CONFIG_HOME:-$HOME/.config}/qBittorrent/qBittorrent.conf"

dev=$(ip -4 route show default | awk 'NR == 1 { print $5 }')
addr=""
if [ -n "$dev" ]; then
  ipv6_out=$(ip -6 addr show dev "$dev" scope global)
  addr=$(printf '%s\n' "$ipv6_out" | awk '/inet6/ && /dynamic/ && /mngtmpaddr/ && /noprefixroute/ { split($2, a, "/"); print a[1]; exit }')
  [ -z "$addr" ] && addr="::"
fi

if [ -n "$addr" ] && [ -f "$conf" ] && grep -q '^Session\\InterfaceAddress=' "$conf"; then
  sed -i "s|^Session\\\\InterfaceAddress=.*|Session\\\\InterfaceAddress=$addr|" "$conf"
fi

exec qbittorrent "$@"
