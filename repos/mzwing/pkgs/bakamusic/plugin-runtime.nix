# Build BakaMusic's Rust plugin runtime from the committed crate2nix graph.
{
  lib,
  pkgs,
  source,
}: let
  cargoNix = import ./Cargo.nix {
    inherit pkgs;
    buildRustCrateForPkgs = pkgs: let
      # Upstream pins Rust 1.100, newer than nixpkgs' default.
      buildRustCrate = pkgs.buildRustCrate.override {inherit (pkgs.rustPackages_1_100) rustc cargo;};
    in
      # crate2nix points local crates at ./plugin-runtime, which exists only in the upstream source
      crate:
        buildRustCrate (crate
          // {
            # crate2nix 0.15 turns reqwest's `dep:rustls` into its `rustls` feature, enabling aws-lc-rs without the crate
            features = lib.subtractLists ["aws-lc-rs" "aws_lc_rs" "__rustls-aws-lc-rs"] (crate.features or []);
          }
          // lib.optionalAttrs (crate ? src.origSrc) {
            src = source.src + "/plugin-runtime";
            workspace_member = lib.path.removePrefix ./plugin-runtime crate.src.origSrc;
          });
  };
in
  # crate2nix emits no rootCrate for a workspace with several members
  cargoNix.workspaceMembers.baka-plugin-runtime.build
