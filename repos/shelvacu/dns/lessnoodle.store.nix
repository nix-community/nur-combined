{ dnsData, ... }:
let
  inherit (dnsData) savmA savmAAAA;
in
{
  vacu.liamMail = true;
  vacu.ns.vanity = 4;
  A = savmA;
  AAAA = savmAAAA;
  subdomains.www = {
    A = savmA;
    AAAA = savmAAAA;
  };
}
