{
  lib,
  dnsEval,
  makeVacuPythonScript,
}:
makeVacuPythonScript {
  name = "dns-ns-check";
  src = ./script.py;
  libraries = [ "dnspython" ];
  data.zones = builtins.mapAttrs (_: zone: map (r: r.nsdname) zone.NS) dnsEval.config.vacu.dns;
  typeCheckingMode = "standard";
}
