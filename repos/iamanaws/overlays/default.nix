{ lib, nur }:

let
  modifications =
    final: prev:
    let
      byName = prev.path + "/pkgs/by-name";

      aseprite = prev.applyPatches {
        name = "aseprite-packages";
        src = lib.fileset.toSource {
          root = byName;
          fileset = lib.fileset.unions [
            (byName + "/as/aseprite")
            (byName + "/sk/skia-aseprite")
          ];
        };
        patchFlags = [ "-p3" ];
        patches = [
          (prev.fetchpatch2 {
            url = "https://github.com/NixOS/nixpkgs/pull/604357.diff?full_index=1";
            hash = "sha256-EvQg/DHsFccUI3AQfNWobacpgc9Dx7/w2u+g/DJ43d0=";
          })
        ];
      };

      t3code = prev.applyPatches {
        src = byName + "/t3/t3code";
        patchFlags = [ "-p5" ];
        patches = [
          (prev.fetchpatch2 {
            url = "https://github.com/NixOS/nixpkgs/pull/555921.diff?full_index=1";
            hash = "sha256-6jqwHXXkKwJ9UfvuQWRoiK6xkZDUgPhbV+4V3ZACxYM=";
          })
          (prev.fetchpatch2 {
            url = "https://github.com/NixOS/nixpkgs/pull/607480.diff?full_index=1";
            hash = "sha256-pY8COTNKu/KXgf7s6E7qdefC+KjvS0ReCnh3cDmIpCo=";
          })
        ];
      };
    in
    {
      aseprite = final.callPackage "${aseprite}/as/aseprite/package.nix" { };
      skia-aseprite = final.callPackage "${aseprite}/sk/skia-aseprite/package.nix" { };
      t3code = final.callPackage "${t3code}/package.nix" { };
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
