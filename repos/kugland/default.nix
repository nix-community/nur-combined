{
  pkgs ? import <nixpkgs> { },
  ...
}:
rec {
  abnt2ext = pkgs.callPackage ./pkgs/abnt2ext { };
  abnt2ext-keymap = pkgs.callPackage ./pkgs/abnt2ext/keymap.nix { inherit abnt2ext; };
  adobe-font-folio = pkgs.callPackage ./pkgs/adobe-font-folio { };
  alpine-recovery = pkgs.callPackage ./pkgs/alpine-recovery { };
  apple-fonts = pkgs.callPackage ./pkgs/apple-fonts { };
  aptos-fonts = pkgs.callPackage ./pkgs/aptos-fonts { };
  auditok = pkgs.callPackage ./pkgs/auditok { };
  bip39 = pkgs.callPackage ./pkgs/bip39 { };
  bop = pkgs.callPackage ./pkgs/bop { };
  cursor = pkgs.callPackage ./pkgs/cursor { };
  ffsubsync = pkgs.callPackage ./pkgs/ffsubsync { inherit auditok pysubs2; };
  locale-en-xx = pkgs.callPackage ./pkgs/locale-en-xx { };
  musescore = pkgs.callPackage ./pkgs/musescore { };
  my-bookmarks-pl = pkgs.callPackage ./pkgs/my-bookmarks-pl { };
  neocities-deploy = pkgs.callPackage ./pkgs/neocities-deploy { };
  pd-midifile = pkgs.callPackage ./pkgs/pd-midifile { };
  pd-vstplugin = pkgs.callPackage ./pkgs/pd-vstplugin { };
  psfnova = pkgs.callPackage ./pkgs/psfnova { };
  pysubs2 = pkgs.callPackage ./pkgs/pysubs2 { };
  rpl = pkgs.callPackage ./pkgs/rpl { };
}
