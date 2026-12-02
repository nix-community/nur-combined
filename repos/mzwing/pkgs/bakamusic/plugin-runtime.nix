# Build BakaMusic's Rust plugin runtime from the committed crate2nix graph.
{
  lib,
  pkgs,
  source,
}: let
  # Local crates below plugin-runtime, the patched rquickjs-sys included.
  crateDirs = {
    baka-plugin-runtime = ".";
    baka-core = "rust/crates/baka-core";
    baka-logging = "rust/crates/baka-logging";
    baka-plugin-host = "rust/crates/baka-plugin-host";
    rquickjs-sys = "rust/vendor/rquickjs-sys";
  };

  cargoNix = import ./Cargo.nix {
    inherit pkgs;
    # Upstream pins Rust 1.100, newer than nixpkgs' default.
    buildRustCrateForPkgs = pkgs: pkgs.buildRustCrate.override {inherit (pkgs.rustPackages_1_100) rustc cargo;};
    defaultCrateOverrides =
      pkgs.defaultCrateOverrides
      // lib.mapAttrs (name: dir: attrs: {
        src = source.src + "/plugin-runtime";
        workspace_member = dir;
      })
      crateDirs;
  };
in
  # crate2nix emits no rootCrate for a workspace with several members
  cargoNix.workspaceMembers.baka-plugin-runtime.build
