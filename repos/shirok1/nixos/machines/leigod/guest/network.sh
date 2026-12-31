#!/bin/sh
set -eu

export PATH=@path@
case "$1" in
  cleanup)
    nft delete table inet tproxy_table 2>/dev/null || true
    while ip rule del fwmark 0x99 lookup 100 2>/dev/null; do :; done
    ip route del local default dev lo table 100 2>/dev/null || true
    exit 0
    ;;
  dns-on) nft -f @rules@ ;;
  dns-off) printf 'table ip leigod_dns_fallback\ndelete table ip leigod_dns_fallback\n' | nft -f - ;;
  *) exit 2 ;;
esac

# NAT survives rule removal in conntrack. Clear only this appliance's DNS
# connections when switching ownership, including TCP and reused UDP tuples.
for protocol in udp tcp; do
  if ! message=$(conntrack -D -f ipv4 -p "$protocol" --orig-dst @address@ --dport 53 2>&1 >/dev/null); then
    case "$message" in
      *"0 flow entries have been deleted"*) : ;;
      *) printf '%s\n' "$message" >&2; exit 1 ;;
    esac
  fi
done
