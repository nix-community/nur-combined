{ lib, nur }:

let
  # This one contains whatever you want to overlay
  # You can change versions, add patches, set compilation flags, anything really.
  # https://nixos.wiki/wiki/Overlays
  modifications = final: prev: {
    # example = prev.example.overrideAttrs (oldAttrs: rec {
    # ...
    # });
    t3code = final.callPackage "${
      final.applyPatches {
        name = "t3code-0.1.13-source";
        src = "${prev.path}/pkgs/by-name/t3/t3code";
        patches = [
          (final.fetchpatch2 {
            url = "https://github.com/NixOS/nixpkgs/pull/589125.patch?full_index=1";
            hash = "sha256-VXEmZcLnU+8czv85fchZma+KqrIamWaTkHHfqbiwXQk=";
          })
        ];
        patchFlags = [ "-p5" ];
      }
    }/package.nix" { };
  };

  # This one brings our custom packages from the 'pkgs' directory and makes
  # them available through both NUR repository paths.
  additions =
    final: prev:
    let
      repoOverrides.iamanaws = import ../pkgs { pkgs = final; };
    in
    repoOverrides.iamanaws
    // {
      nur =
        import nur {
          pkgs = final;
          nurpkgs = prev;
          inherit repoOverrides;
        }
        // repoOverrides;
    };
in
{
  inherit additions modifications;
  nur = final: prev: { inherit (additions final prev) nur; };
  default = lib.composeManyExtensions [
    additions
    modifications
  ];
}
