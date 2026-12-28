{
  # keep-sorted start
  adwaita-icon-theme,
  alsa-lib,
  autoPatchelfHook,
  curl,
  dbus-glib,
  fetchurl,
  gtk3,
  lib,
  libva,
  libxtst,
  patchelfUnstable,
  pciutils,
  pipewire,
  stdenv,
  unzip,
  wrapGAppsHook3,
  # keep-sorted end
}: let
  # Release assets per platform, keyed by Nix system.
  sources = {
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-S1fLpa6IOIwkQCANryJXviQM8erCwrOt/x4uzaGQDBY=";
    };
    x86_64-linux = {
      arch = "x86_64";
      hash = "sha256-kxX/M3tzC2l6FymLN1dZRQNqJge4iHWekAvDH3+RDLI=";
    };
  };

  source = sources.${stdenv.hostPlatform.system};
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "camoucat";
    # Matches CAMOUFOX_VERSION in the goandbypasscloudflare Dockerfile.
    version = "159.0-beta.43";

    src = fetchurl {
      # Releases before the rename still ship camoufox-named assets and binaries.
      url = "https://github.com/daijro/camoucat/releases/download/v${finalAttrs.version}/camoufox-${finalAttrs.version}-lin.${source.arch}.zip";
      inherit (source) hash;
    };

    sourceRoot = ".";

    nativeBuildInputs = [
      # keep-sorted start
      autoPatchelfHook
      patchelfUnstable
      unzip
      wrapGAppsHook3
      # keep-sorted end
    ];

    buildInputs = [
      # keep-sorted start
      adwaita-icon-theme
      alsa-lib
      dbus-glib
      gtk3
      libxtst
      # keep-sorted end
    ];

    runtimeDependencies = [
      # keep-sorted start
      curl
      libva.out
      pciutils
      # keep-sorted end
    ];

    appendRunpaths = ["${pipewire}/lib"];

    # Firefox processes relocations from a fixed offset (relrhack).
    patchelfFlags = ["--no-clobber-old-sections"];

    # Linux reads only these font groups; upstream's image drops the rest too.
    postPatch = ''
      rm -r fonts/M fonts/MW fonts/W
      find fonts -type f -iname '*iosevka*' -delete
    '';

    installPhase = ''
      runHook preInstall

      mkdir -p $out/lib/camoucat $out/bin
      cp -r . $out/lib/camoucat
      ln -s $out/lib/camoucat/camoufox $out/bin/camoufox

      runHook postInstall
    '';

    passthru.updateScript = null;

    meta = with lib; {
      # keep-sorted start
      description = "Anti-detect Firefox build for web automation, formerly Camoufox (binary package)";
      homepage = "https://github.com/daijro/camoucat";
      license = licenses.mpl20;
      mainProgram = "camoufox";
      platforms = attrNames sources;
      sourceProvenance = with sourceTypes; [binaryNativeCode];
      # keep-sorted end
    };
  })
