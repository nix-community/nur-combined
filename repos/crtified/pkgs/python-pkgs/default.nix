{ callPackage }: rec {
  nassl = callPackage ./nassl { };
  sslyze = callPackage ./sslyze { inherit nassl; };
}
