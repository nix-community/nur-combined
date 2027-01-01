{
  pkgs,
  inputs,
  ...
}: let
  whph = inputs.whph.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
    # TODO(ahmet-cetinkaya): drop this override once whph's packaging/nix ships
    # DBusActivatable=false itself.
    postFixup =
      (old.postFixup or "")
      + ''
        # KDE launcher expects a matching D-Bus service when DBusActivatable=true.
        # whph does not ship one, so force normal Exec launching.
        sed -i 's/^DBusActivatable=true$/DBusActivatable=false/' \
          "$out/share/applications/me.ahmetcetinkaya.whph.desktop"
      '';
  });
  # TODO(ahmet-cetinkaya): use pkgs.affine again once NixOS/nixpkgs#610168 reaches
  # nixos-unstable. Node.js 26 breaks its packaging, so this is the last revision that builds.
  affinePinned =
    (builtins.getFlake "github:nixos/nixpkgs/23bf3288d87fd6d46b0f2ef6e7050b770839f5d6")
    .legacyPackages.${pkgs.stdenv.hostPlatform.system}.affine;
in {
  # Flatpak
  services.flatpak.packages = [
    # Note-taking
    "io.anytype.anytype"
    # Office
    "org.libreoffice.LibreOffice"
  ];

  # System packages
  environment.systemPackages = with pkgs; [
    whph
    obsidian
    affinePinned
    pdfcraft-bin # PDF editor; replaces Okular, which plasma.nix excludes
  ];
}
