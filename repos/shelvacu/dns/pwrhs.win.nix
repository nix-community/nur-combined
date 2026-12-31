{ dnsData, ... }:
let
  inherit (dnsData) propA;
in
{
  vacu.ns.vanity = 4;
  A = propA;
  subdomains.habitat.A = propA;
}
