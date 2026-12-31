{
  dns,
  dnsData,
  lib,
  ...
}:
let
  inherit (dnsData) propA cloudns;
  letterToInfo = {
    a = cloudns.pns51;
    b = cloudns.pns52;
    c = cloudns.pns53;
    d = cloudns.pns54;
    e = cloudns.pns51;
    f = cloudns.pns52;
    g = cloudns.pns53;
    h = cloudns.pns54;
  };
  ns2_afraid_org = {
    A = [ "69.65.50.223" ];
    AAAA = [ "2001:1850:1:5:800::6b" ];
  };
in
{
  vacu.liamMail = false;
  A = propA;
  subdomains = {
    www.A = propA;
    dyn.NS = dnsData.cloudnsNS;
    # this allows settings the nameservers for (example) foo.com to:
    # foocom.a.ns.74358228.xyz.
    # foocom.b.ns.74358228.xyz.
    # ...
    ns.subdomains = lib.mapAttrs' (
      letter: info: lib.nameValuePair "*.${letter}" (dns.lib.combinators.host info.ipv4 info.ipv6)
    ) letterToInfo;
    "jean-lucorg.d.ns" = ns2_afraid_org;
  };
}
