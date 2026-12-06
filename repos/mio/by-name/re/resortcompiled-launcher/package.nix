{ callPackage, ... }:
(callPackage ../resortcompiled/package.nix { }).passthru.upstreamLauncher
