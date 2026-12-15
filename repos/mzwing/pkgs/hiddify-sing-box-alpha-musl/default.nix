{pkgs}: let
  staticPkgs = pkgs.pkgsStatic.extend (
    import ((import ../../internal/gomod2nix.nix) + "/overlay.nix")
  );
in
  staticPkgs.callPackage ../hiddify-sing-box/package.nix {
    pname = "hiddify-sing-box-alpha-musl";
    source = staticPkgs.callPackage ../hiddify-sing-box-alpha/source.nix {};
    modules = ../hiddify-sing-box-alpha/gomod2nix.toml;
  }
