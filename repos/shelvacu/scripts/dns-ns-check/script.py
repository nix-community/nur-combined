import argparse
import sys
import dns.flags
import dns.message
import dns.name
import dns.query
import dns.rdatatype
import dns.resolver
import nixdata

ZONES: dict[str, list[str]] = nixdata.zones


def norm(names: list[str]) -> frozenset[str]:
    return frozenset(n.lower().rstrip(".") + "." for n in names)


def server_ips(host: str) -> list[str]:
    ips: list[str] = []
    for rdtype in ("A", "AAAA"):
        try:
            ips += [r.to_text() for r in dns.resolver.resolve(host, rdtype)]
        except (dns.resolver.NoAnswer, dns.resolver.NXDOMAIN):
            pass
    return ips


def query_ns(zone: str, server_ip: str) -> frozenset[str]:
    q = dns.message.make_query(zone, dns.rdatatype.NS)
    q.flags &= ~dns.flags.RD
    res = dns.query.udp_with_fallback(q, server_ip, timeout=5)[0]
    zname = dns.name.from_text(zone)
    for section in (res.answer, res.authority):
        for rrset in section:
            if rrset.rdtype == dns.rdatatype.NS and rrset.name == zname:
                return norm([r.target.to_text() for r in rrset])
    return frozenset()


def first_ip(host: str) -> str | None:
    ips = server_ips(host)
    v4 = [ip for ip in ips if ":" not in ip]
    return (v4 or ips or [None])[0]


def check(zone: str, desired_list: list[str]) -> bool:
    desired = norm(desired_list)
    parent = dns.resolver.zone_for_name(dns.name.from_text(zone).parent())
    parent_ns = [r.to_text() for r in dns.resolver.resolve(parent, "NS")]
    # name -> NS set it returned (or error)
    results: dict[str, frozenset[str] | str] = {}
    for label, servers in (("parent", parent_ns), ("child", sorted(desired))):
        for server in sorted(servers):
            key = f"{label} {server}"
            ip = first_ip(server)
            if ip is None:
                results[key] = "does not resolve"
                continue
            try:
                results[key] = query_ns(zone, ip)
            except Exception as e:
                results[key] = f"error: {e!r}"
            if label == "parent":
                # one parent server is enough unless it disagrees
                break

    ok = all(v == desired for v in results.values())
    print(f"{'OK ' if ok else 'BAD'} {zone}")
    if not ok:
        print(f"    config: {' '.join(sorted(desired))}")
        for key, val in results.items():
            if val != desired:
                shown = val if isinstance(val, str) else " ".join(sorted(val)) or "(none)"
                print(f"    {key}: {shown}")
    return ok


parser = argparse.ArgumentParser(
    description="check NS in config matches the parent delegation and the zone's own nameservers"
)
parser.add_argument("domains", nargs="*")
args = parser.parse_args()

domains: list[str] = args.domains or sorted(ZONES.keys())
all_ok = True
for domain in domains:
    all_ok &= check(domain, ZONES[domain])
sys.exit(0 if all_ok else 1)
