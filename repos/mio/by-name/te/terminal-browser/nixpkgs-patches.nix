# Upstream nixpkgs Chromium/Electron packaging patches. They are read from
# the pinned nixpkgs input instead of being copied into this repo, and are
# verified with SRI hashes against the vendored packaging snapshot
# (chromium/common.nix and electron-common.nix).
{ nixpkgsSrc }:
let
  rev = "6c59ec34264d197018d9025e28ee7dbfca99c74b";
  flakeLock = builtins.fromJSON (builtins.readFile ../../../flake.lock);
  lockedRev = flakeLock.nodes.nixpkgs.locked.rev;
  chromiumBase = "${nixpkgsSrc}/pkgs/applications/networking/browsers/chromium/patches";
  electronBase = "${nixpkgsSrc}/pkgs/development/tools/electron";
  chromiumHashes = {
    "angle-wayland-include-protocol.patch" = "sha256-9okxt4h1GI/2RlYbPbc1K/pRLds4BXZl2NT8gvAtEKw=";
    "chromium-136-nodejs-assert-minimal-version-instead-of-exact-match.patch" =
      "sha256-4Gs94suxDXCxH4o9nPYubUQn9+JUXGH07jsXEHHOGDU=";
    "chromium-141-rust.patch" = "sha256-7zDpmDIJMoMuHYqt3IPVdrab/F74UTSXXA9ADdG7ynM=";
    "chromium-142-bytemuck-rust-1.95.patch" = "sha256-igwSxpM+raVvt05Z7QhuUj6AXxhEX5+Ruvxr9SDm/NU=";
    "chromium-147-llvm-22.patch" = "sha256-6OQtqEohDGbzGuGzGtUZ0BH7DhUfbk4BkJDfcYVonp0=";
    "chromium-149-llvm-22.patch" = "sha256-xuBqqstxZroIiROgvBkeavrLCb9ZFl6z/tDXFlGn41o=";
    "chromium-149-use-of-undeclared-identifier-ERROR.patch" =
      "sha256-eLujNZjDv2LLzK1euSwCCU2IPU5p7cK6U/9beeI6k8c=";
    "chromium-150-rust.patch" = "sha256-2iAmsJmQfr6GCMnM5bIPzffBmvl0x/Tv/RIaHlg7Xg4=";
    "chromium-150-widevine-disable-auto-download-allow-bundle.patch" =
      "sha256-aPfGEeLrIQ+LLyLl0VZ3kT6f/LKj5/cbWUWBQq4XWow=";
    "chromium-151-dawn-use-Go-from-PATH.patch" = "sha256-RACZFK6ffb4PWL1FU4CY0ICf2NMG8mjf++3637mbHRk=";
    "chromium-152-dawn-llvm-22.patch" = "sha256-IuaUrZb8IB49N0GfSgQwmo/+uXMDkIhha4Jq+xvb/Rc=";
    "chromium-153-llvm-22.patch" = "sha256-lsogZy7A6di4AqBEUfjnglfZQvmMmhrbZ3MqdGG2ua4=";
    "chromium-155-llvm-22.patch" = "sha256-pteLWRgN71zasup6shrPGJVxt07sV1BbA/RchVs73vA=";
    "chromium-initial-prefs.patch" = "sha256-x52QqXRfUaoT1P9Tfe84Ns0sLulfos62jIGUxHbJwgg=";
    "cross-compile.patch" = "sha256-Fk+6YA9ExsosBkqeBHhs1gtki3V8oyBgkzhYX60os+0=";
    "no-build-timestamps.patch" = "sha256-nNs856BVE8B3LAm6K5IH+BN4c5Gh4p+b7EgBhMeatng=";
    "ungoogled-chromium-152-crubit.patch" = "sha256-/hXWE5fwlIt3hB4C0INsmI7Gy/792ZgjMBdX3jyQOz4=";
    "widevine-disable-auto-download-allow-bundle.patch" =
      "sha256-UtdWYmey+xLWSdgw4wonkWLFQci4Oxd7WNuoVg6krIg=";
  };
  electronHashes = {
    "0001-Revert-build-stop-shipping-dummy-ANGLE-libs-in-Linux.patch" =
      "sha256-E2blykxzquJmHWI2Cntoi3xWRQOu3tBc8KtvLI5Z1l0=";
    "0002-electron-45-Revert-build-stop-shipping-dummy-ANGLE-libs-in-Linux.patch" =
      "sha256-WPTxEb0RZIXS/jQq7GHh6i04pONrgiCoZCIbpYqG/MQ=";
  };
  upstreamPath =
    base: name: hash:
    builtins.path {
      path = "${base}/${name}";
      inherit name;
      sha256 = hash;
    };
in
if lockedRev != rev then
  throw "nixpkgs-patches.nix pins nixpkgs ${rev}, but flake.lock has ${lockedRev}; refresh the vendored Chromium packaging and this pin"
else
  {
    inherit rev;
    chromiumPatch = name: upstreamPath chromiumBase name chromiumHashes.${name};
    electronPatch = name: upstreamPath electronBase name electronHashes.${name};
  }
