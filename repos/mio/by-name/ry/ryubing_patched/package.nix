{
  lib,
  ryubing,
  stdenv,
  desktopToDarwinBundle,
}:

# nixpkgs' ryubing already covers the build. Only the darwin packaging differs:
# add desktopToDarwinBundle and install the desktop file and icon there too.
ryubing.overrideAttrs (old: {
  nativeBuildInputs =
    (old.nativeBuildInputs or [ ])
    ++ lib.optionals stdenv.hostPlatform.isDarwin [ desktopToDarwinBundle ];

  preFixup =
    (old.preFixup or "")
    + lib.optionalString stdenv.hostPlatform.isDarwin ''
      install -D ${old.src}/distribution/linux/app.ryujinx.Ryujinx.desktop \
        $out/share/applications/app.ryujinx.Ryujinx.desktop
      substituteInPlace $out/share/applications/app.ryujinx.Ryujinx.desktop \
        --replace-warn "Exec=Ryujinx.sh %f" "Exec=Ryujinx"
      install -D ${old.src}/distribution/misc/Logo.png \
        $out/share/icons/hicolor/256x256/apps/app.ryujinx.Ryujinx.png
    '';
})
