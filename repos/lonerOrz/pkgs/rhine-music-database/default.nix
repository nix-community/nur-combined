{
  lib,
  stdenv,
  fetchurl,
  dwarfs,
  appimageTools,
  tree,
  imagemagick,
  callPackage,
  ...
}:

let
  current = lib.trivial.importJSON ./version.json;
  pname = "rhine-music-database";
  version = current.version;

  # Upstream ships a Linux AppImage for x86_64 only.
  assetArch = {
    x86_64-linux = "x86_64";
  };

  releaseBase = "https://github.com/Rhine-Music-Database/Rhine-Music-Database/releases/download";

  urlFor =
    v: system:
    let
      arch = assetArch.${system} or (throw "${pname}: unsupported system: ${system}");
    in
    "${releaseBase}/v${v}/RhineMusicDatabase-v${v}-Linux-${arch}.AppImage";

  sourceMap = lib.mapAttrs (
    system: _:
    fetchurl {
      url = urlFor version system;
      hash = current.${system + "-hash"};
    }
  ) assetArch;

  system = stdenv.hostPlatform.system;

  src = sourceMap.${system} or (throw "${pname}: unsupported system: ${system}");

  # DwarFS payload: appimageTools.extract only handles SquashFS.
  contents = stdenv.mkDerivation {
    pname = "${pname}-contents";
    inherit version;

    # dwarfs 0.15.8's archive-format tests abort in the sandbox. Keep doCheck
    # so gtest stays in the build env, but skip running them.
    nativeBuildInputs = [ (dwarfs.overrideAttrs { checkPhase = ":"; }) ];

    # No source tree: the AppImage is passed to dwarfsextract directly.
    dontUnpack = true;

    installPhase = ''
      mkdir -p "$out"
      dwarfsextract -i ${src} -o "$out" -O auto --skip-devices --skip-specials
      chmod +x "$out/AppRun"

      rm -rf "$out/usr/share/utf8cpp"
      rm -f "$out/usr/bin/taglib-config"
    '';
  };
in
appimageTools.wrapAppImage (finalAttrs: {
  inherit pname version contents;

  # The bundle omits zstd; the FHS env only provides zlib.
  extraPkgs = pkgs: [ pkgs.zstd ];

  nativeBuildInputs = [
    tree
    imagemagick
  ];

  extraInstallCommands = ''
    tree ${finalAttrs.contents}

    install -Dm644 ${finalAttrs.contents}/rhine-music-database.desktop \
      $out/share/applications/rhine-music-database.desktop
    install -Dm644 ${finalAttrs.contents}/usr/share/mime/packages/rhine-plugin.xml \
      $out/share/mime/packages/rhine-plugin.xml
    install -Dm644 ${finalAttrs.contents}/usr/share/rhine/licenses/FidelityFX-SDK-LICENSE.txt \
      $out/share/licenses/${finalAttrs.pname}/FidelityFX-SDK-LICENSE.txt

    # Upstream ships a single 256x256 icon.
    for size in 16 24 32 48 64 128 256 512; do
      mkdir -p "$out/share/icons/hicolor/''${size}x''${size}/apps"
      magick ${finalAttrs.contents}/rhine-music-database.png \
        -background none -resize "''${size}x''${size}" \
        "$out/share/icons/hicolor/''${size}x''${size}/apps/rhine-music-database.png"
    done

    substituteInPlace $out/share/applications/rhine-music-database.desktop \
      --replace-fail 'Exec=RhineMusicDatabase' 'Exec=rhine-music-database'
    sed -i '/^X-AppImage-Name=/d' $out/share/applications/rhine-music-database.desktop
  '';

  passthru.updateScript = callPackage ../../utils/update.nix {
    pname = "rhine-music-database";
    versionFile = "pkgs/rhine-music-database/version.json";
    fetchMetaCommand = "${(callPackage ../../utils/fetcher.nix { }).githubRelease {
      owner = "Rhine-Music-Database";
      repo = "Rhine-Music-Database";
    }}";
  };

  meta = {
    description = "Rhine Lab inspired desktop music player";
    homepage = "https://github.com/Rhine-Music-Database/Rhine-Music-Database";
    changelog = "https://github.com/Rhine-Music-Database/Rhine-Music-Database/releases/tag/v${finalAttrs.version}";
    license = [
      lib.licenses.mit
      lib.licenses.mpl11
      lib.licenses.mpl20
      lib.licenses.boost
      lib.licenses.ofl
      lib.licenses.unfree
    ];
    platforms = builtins.attrNames assetArch;
    mainProgram = "rhine-music-database";
    maintainers = with lib.maintainers; [ lonerOrz ];
  };
})
