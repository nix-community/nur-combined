{
  stdenvNoCC,
  lib,
  fetchurl,
  xz,
}:

### Packaged from the upstream prebuilt Linux release: building from source
### needs bun + kcursorgen and nixpkgs has no offline bun lockfile support
### yet (no fetchNpmDeps/bun configHook), unlike npm/pnpm/yarn.
stdenvNoCC.mkDerivation rec {
  pname = "aosp-cursors";
  version = "1.3.1";

  src = fetchurl {
    url = "https://github.com/Tech-Tac/aosp-cursors/releases/download/${version}/aosp-cursors-linux-${version}.tar.xz";
    hash = "sha256-0nHSviCm16wTdH5NkiSijdv34sH6sugFzfA73gWgo64=";
  };

  ### Archive extracts to a single aosp-cursors/ directory
  sourceRoot = ".";

  nativeBuildInputs = [ xz ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/icons
    cp -r aosp-cursors $out/share/icons/

    runHook postInstall
  '';

  meta = {
    description = "Android (AOSP) cursor theme for Linux";
    homepage = "https://github.com/Tech-Tac/aosp-cursors";
    ### Build code is GPLv3, the Android cursor assets shipped in the theme
    ### are Apache-2.0 with modifications (see NOTICE inside the archive)
    license = with lib.licenses; [
      gpl3Only
      asl20
    ];
    platforms = lib.platforms.linux;
  };
}
