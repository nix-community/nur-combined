{
  lib,
  stdenv,
  fetchurl,
  appimageTools,
  makeWrapper,
  tree,
  callPackage,
}:

let
  current = lib.trivial.importJSON ./version.json;

  pname = "fluxer";
  version = current.version;

  versionFile = "pkgs/fluxer/version.json";

  # Endpoint used to retrieve the shared desktop version.
  versionUrl = "https://api.fluxer.app/dl/desktop/stable/linux/x64/latest/appimage";

  # Derive the shared desktop version from the release that the stable
  # `latest` endpoint actually serves. The X-Fluxer-Version header can be
  # bumped before its GitHub release assets are published, so trusting it
  # directly would produce URLs that 404.
  templateCommands = {
    VERSION = ''
      curl -fsSIL "${versionUrl}" |
        awk '
          tolower($1) == "location:" && $2 ~ /fluxer-desktop-stable%40/ {
            sub(/\r$/, "", $2)
            match($2, /fluxer-desktop-stable%40[^/]+/)
            version = substr($2, RSTART + 24, RLENGTH - 24)
          }
          END {
            if (version == "") {
              print "Failed to find stable release in redirect chain" > "/dev/stderr"
              exit 1
            }
            print version
          }
        '
    '';
  };

  # Pin download URLs to the version from templateCommands so build sources
  # and update-time hashes always resolve to the same release.
  releaseBase = "https://github.com/fluxerapp/fluxer/releases/download";
  assetArch = {
    x86_64-linux = "x86_64";
    aarch64-linux = "arm64";
  };

  urlFor =
    version: system:
    "${releaseBase}/fluxer-desktop-stable@${version}/Fluxer-${version}-linux-${builtins.getAttr system assetArch}.AppImage";

  hashUrls = lib.mapAttrs (system: _: urlFor "@VERSION@" system) assetArch;

  # Fetch sources for each supported architecture.
  sourceMap = lib.mapAttrs (
    system: _:
    fetchurl {
      url = urlFor version system;
      hash = current.${system + "-hash"};
    }
  ) assetArch;

  system = stdenv.hostPlatform.system;
in
appimageTools.wrapType2 (finalAttrs: {
  inherit pname version;

  src = sourceMap.${system} or (throw "fluxer: unsupported system: ${system}");

  nativeBuildInputs = [
    tree
    makeWrapper
  ];

  extraInstallCommands = ''
    # Locate and install the upstream desktop file.
    desktopFile=$(find ${finalAttrs.contents} -maxdepth 2 -name '*.desktop' | head -n1)

    install -Dm644 \
      "$desktopFile" \
      $out/share/applications/fluxer.desktop

    # Locate and install the Fluxer application icon.
    iconFile=$(find ${finalAttrs.contents} -name 'fluxer.png' | head -n1)

    install -Dm644 \
      "$iconFile" \
      $out/share/icons/hicolor/1024x1024/apps/fluxer.png

    # Normalize desktop entry fields for the Nix package.
    sed -i \
      -e 's|^Exec=.*$|Exec=fluxer %U|' \
      -e 's|^Icon=.*$|Icon=fluxer|' \
      -e 's|^StartupWMClass=.*$|StartupWMClass=fluxer|' \
      $out/share/applications/fluxer.desktop

    # Configure the application launch environment.
    wrapProgram $out/bin/fluxer \
      --add-flags "--enable-features=UseOzonePlatform" \
      --add-flags "--ozone-platform=x11" \
      --add-flags "--enable-wayland-ime" \
      --add-flags "--disable-gpu"
  '';

  passthru.updateScript = callPackage ../../utils/update.nix {
    inherit pname versionFile;

    updateMethod = "none";

    fetchMetaCommand = lib.getExe (
      callPackage ../../utils/fetch-urls.nix {
        inherit versionFile templateCommands hashUrls;
      }
    );
  };

  meta = {
    description = "Fluxer Desktop Application";
    homepage = "https://fluxer.app";
    license = lib.licenses.agpl3Only;
    platforms = builtins.attrNames assetArch;
    mainProgram = finalAttrs.pname;
    maintainers = with lib.maintainers; [ lonerOrz ];
  };
})
