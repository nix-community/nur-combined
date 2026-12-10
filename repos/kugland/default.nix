{
  pkgs ? import <nixpkgs> { },
  # Sources of packages that live in their own repos, keyed by flake input name.
  # The flake passes its inputs here. Without them (NUR, nix-build), they are
  # fetched from the revisions pinned in flake.lock, so both use the same version.
  srcs ? { },
  ...
}:
let
  lock = builtins.fromJSON (builtins.readFile ./flake.lock);
  srcFromLock =
    name:
    let
      locked = lock.nodes.${lock.nodes.root.inputs.${name}}.locked;
    in
    pkgs.fetchFromGitHub {
      inherit (locked) owner repo rev;
      hash = locked.narHash;
    };
  src = name: srcs.${name} or (srcFromLock name);
in
rec {
  auditok = pkgs.callPackage ./pkgs/auditok { };
  bip39 = pkgs.callPackage ./pkgs/bip39 { };
  bop = pkgs.callPackage ./pkgs/bop { };
  cursor = pkgs.callPackage ./pkgs/cursor { };
  ffsubsync = pkgs.callPackage ./pkgs/ffsubsync { inherit auditok pysubs2; };
  musescore = pkgs.callPackage ./pkgs/musescore { };
  my-bookmarks-pl = pkgs.callPackage ./pkgs/my-bookmarks-pl { };
  neocities-deploy = pkgs.callPackage "${src "neocities-deploy"}/nix/package.nix" { };
  pd-midifile = pkgs.callPackage ./pkgs/pd-midifile { };
  pd-vstplugin = pkgs.callPackage ./pkgs/pd-vstplugin { };
  pysubs2 = pkgs.callPackage ./pkgs/pysubs2 { };
  rpl = pkgs.callPackage "${src "rpl"}/package.nix" { };
}
