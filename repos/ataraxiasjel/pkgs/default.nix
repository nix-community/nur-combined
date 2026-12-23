{
  pkgs ? import <nixpkgs> { },
  lib ? pkgs.lib,
  system ? pkgs.stdenv.hostPlatform.system,
}:
let
  pkgsWithNur = import pkgs.path {
    inherit system;
    config = pkgs.config // {
      allowUnfree = true;
    };
    overlays = pkgs.overlays ++ [ nurOverlay ];
  };
  finalOverlay = nurOverlay pkgsWithNur pkgs;

  nurOverlay =
    final: prev:
    {
      a2ln = final.python3Packages.callPackage ./a2ln { };
      arkenfox-userjs = final.callPackage ./arkenfox-userjs { };
      bibata-cursors-tokyonight = final.callPackage ./bibata-cursors-tokyonight { };
      cargo-doc-mcp = final.callPackage ./cargo-doc-mcp { };
      ceserver = final.callPackage ./ceserver { };
      curl-impersonate-bin = final.callPackage ./curl-impersonate-bin { };
      dwproton-bin = final.callPackage ./dwproton-bin { };
      endfield-daily = final.callPackage ./endfield-daily { };
      engram = final.callPackage ./engram { };
      flibrary = final.callPackage ./flibrary { };
      hoyolab-claim-bot = final.callPackage ./hoyolab-claim-bot { };
      json-liquid-rs = final.callPackage ./json-liquid-rs { };
      libfuse2 = final.callPackage ./libfuse2 { };
      lanotifica = final.callPackage ./lanotifica { };
      mcp-server-searxng = final.callPackage ./mcp-server-searxng { };
      memogram = final.callPackage ./memogram { };
      memos = final.callPackage ./memos { };
      mpris-ctl = final.callPackage ./mpris-ctl { };
      nix-update = final.callPackage ./nix-update { };
      nix-update-docker-image = final.python3Packages.callPackage ./nix-update-docker-image { };
      prometheus-podman-exporter = final.callPackage ./prometheus/podman-exporter.nix { };
      proton-ge-bin = final.callPackage ./proton-ge-bin { };
      protonhax = final.callPackage ./protonhax { };
      prts-cursor = final.callPackage ./prts-cursor { };
      realrtcw = final.callPackage ./realrtcw { };
      reshade-shaders = final.callPackage ./reshade-shaders { };
      rimstack = final.callPackage ./rimstack {
        # gpui-fast 0.1.22 uses std::mem::DropGuard, stable only since Rust 1.100;
        # nixos-26.11's default rust is still 1.99.
        rustPlatform = final.rustPackages_1_100.rustPlatform;
      };
      rustingstrata = final.callPackage ./rustingstrata { };
      seadrive-fuse = final.callPackage ./seadrive-fuse { };
      sing-box-beta = final.callPackage ./sing-box/beta.nix { };
      sing-box-beta-full = final.callPackage ./sing-box/beta.nix { withCGO = true; };
      sing-box-extended = final.callPackage ./sing-box/extended.nix { };
      sing-box-extended-full = final.callPackage ./sing-box/extended.nix { withCGO = true; };
      sing-box-lx = final.callPackage ./sing-box/lx.nix { };
      sing-box-lx-full = final.callPackage ./sing-box/lx.nix { withCGO = true; };
      sing-box-stable = final.callPackage ./sing-box/stable.nix { };
      sing-box-stable-full = final.callPackage ./sing-box/stable.nix { withCGO = true; };
      stalker-gamma-cli = (final.callPackage ./stalker-gamma-cli { }).cli;
      stalker-gamma-server = (final.callPackage ./stalker-gamma-cli { }).server;
      strudel = final.callPackage ./strudel { };
      strudel-with-server = final.strudel.override { withServer = true; };
      suwayomi-server = final.callPackage ./suwayomi-server { };
      suwayomi-webui = final.callPackage ./suwayomi-webui { };
      syncyomi = final.callPackage ./syncyomi { };
      telemt = final.callPackage ./telemt { };
      voidrun = final.callPackage ./voidrun { };
      waydroid-script = final.python3Packages.callPackage ./waydroid-script { };
      whoogle-search = final.python3Packages.callPackage ./whoogle-search { };
      wopiserver = final.python3Packages.callPackage ./wopiserver { };

      inherit (final.callPackage ./rosepine-gtk { }) rosepine-gtk-theme rosepine-gtk-icons;
      inherit (final.callPackage ./tokyonight-gtk { }) tokyonight-gtk-theme tokyonight-gtk-icons;

      pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
        # paste is marked broken in nixpkgs with setuptools>=82 (pkg_resources gone),
        # but the WSGI core used by cygrpc doesn't need it — only its test suite does.
        (_pyFinal: pyPrev: {
          paste = pyPrev.paste.overridePythonAttrs (oa: {
            meta = oa.meta // {
              broken = false;
            };
            doCheck = false;
          });
        })
        (
          pyFinal: _pyPrev:
          import ./python3Packages {
            inherit (pyFinal) callPackage;
            inherit lib;
          }
        )
      ];
      # From PR: https://github.com/ValveSoftware/gamescope/pull/1908
      gamescope = prev.gamescope.overrideAttrs (oa: {
        patches = oa.patches or [ ] ++ [
          (prev.fetchpatch2 {
            name = "kill_then_wait_for_child_in_reverse.patch";
            url = "https://github.com/zlice/gamescope/commit/fa900b0694ffc8b835b91ef47a96ed90ac94823b.patch?full_index=1";
            hash = "sha256-Nagl95FbJgVSRbX/tW/+bsbyFHTLmU8KfF2WHylFuuY=";
          })
        ];
        passthru = oa.passthru or { } // {
          skipBulkUpdate = true;
        };
      });
      gamescope-wsi = prev.gamescope-wsi.overrideAttrs (oa: {
        patches = oa.patches or [ ] ++ [
          (prev.fetchpatch2 {
            name = "kill_then_wait_for_child_in_reverse.patch";
            url = "https://github.com/zlice/gamescope/commit/fa900b0694ffc8b835b91ef47a96ed90ac94823b.patch?full_index=1";
            hash = "sha256-Nagl95FbJgVSRbX/tW/+bsbyFHTLmU8KfF2WHylFuuY=";
          })
        ];
        passthru = oa.passthru or { } // {
          skipBulkUpdate = true;
        };
      });
    }
    // lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
      proton-cachyos-bin = final.callPackage ./proton-cachyos-bin { };
    }
    // lib.optionalAttrs (prev.stdenv.hostPlatform.system == "x86_64-linux") {
      flclashx = final.callPackage ./flclashx { };
      proton-cachyos-bin-v3 = final.callPackage ./proton-cachyos-bin { variant = "x86_64_v3"; };
    };
in
finalOverlay
// {
  lib = lib.extend (_: _: (pkgs.callPackage ../lib { }));
  modules = import ../modules;
  overlays = import ../overlays;
}
