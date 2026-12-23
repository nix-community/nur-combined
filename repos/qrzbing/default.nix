# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `nixosModules` and `overlays`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{
  pkgs ? import <nixpkgs> { },
}:

let
  sources = pkgs.callPackage ./_sources/generated.nix { };
in
{
  # The `lib`, `nixosModules`, and `overlays` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  nixosModules = import ./nixos-modules; # NixOS modules
  overlays = import ./overlays; # nixpkgs overlays

  # AI skills, MCP servers, and agent tooling
  qrzAi = pkgs.lib.recurseIntoAttrs {
    ast-grep-skills = pkgs.callPackage ./pkgs/qrz-ai/ast-grep-skills { };
    burpsuite-mcp-proxy = pkgs.callPackage ./pkgs/qrz-ai/burpsuite-mcp-proxy { };
    ida-no-mcp = pkgs.callPackage ./pkgs/qrz-ai/ida-no-mcp { };
    mattpocock-skills = pkgs.callPackage ./pkgs/qrz-ai/mattpocock-skills { };
    ponytail-skills = pkgs.callPackage ./pkgs/qrz-ai/ponytail-skills { };
    reverse-skills = pkgs.callPackage ./pkgs/qrz-ai/reverse-skills { };
    vmware-mcp = pkgs.callPackage ./pkgs/qrz-ai/vmware-mcp { };
  };

  # Customized overrides of packages that already exist in nixpkgs
  qrzCustomized = pkgs.lib.recurseIntoAttrs {
    fex = pkgs.callPackage ./pkgs/qrz-customized/fex { };
    musescore = pkgs.callPackage ./pkgs/qrz-customized/musescore { };
    paseo = pkgs.callPackage ./pkgs/qrz-customized/paseo { };
  };

  # Uncategorized packages (exposed flat at top-level)
  audiveris = pkgs.callPackage ./pkgs/uncategorized/audiveris { };
  ignis = pkgs.callPackage ./pkgs/uncategorized/ignis { };
  lanxin = pkgs.callPackage ./pkgs/uncategorized/lanxin { };
  opentrace = pkgs.callPackage ./pkgs/uncategorized/opentrace {
    source = sources.opentrace;
  };
  quartz = pkgs.callPackage ./pkgs/uncategorized/quartz { };
  qylock = pkgs.callPackage ./pkgs/uncategorized/qylock { };
  sam-toki-mouse-cursors = pkgs.callPackage ./pkgs/uncategorized/sam-toki-mouse-cursors {
    source = sources.sam-toki-mouse-cursors;
  };
  star-rail-grub-theme-firefly-cn =
    pkgs.callPackage ./pkgs/uncategorized/star-rail-grub-theme-firefly-cn
      {
        source = sources.star-rail-grub-theme-firefly-cn;
      };
  tiny-dlna = pkgs.callPackage ./pkgs/uncategorized/tiny-dlna { };
  winc = pkgs.callPackage ./pkgs/uncategorized/winc {
    sources = {
      x86_64-linux = sources.winc-x86_64-linux;
      aarch64-linux = sources.winc-aarch64-linux;
    };
  };
  wpsoffice-365 = pkgs.callPackage ./pkgs/uncategorized/wpsoffice-365 { };
}
