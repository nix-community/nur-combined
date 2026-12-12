{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "9763458e465ef68820e0f4d316ad43ee7397f807";
  sha256 = "sha256-2u3WdcB5zzb4Yr19LuawO5JsoVY3Ic/WQtfOB2oQAx4=";
  version = "unstable-2026-12-10";
  branch = "staging-next";
}
