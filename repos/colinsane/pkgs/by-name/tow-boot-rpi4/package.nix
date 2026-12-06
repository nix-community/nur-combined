{
  nix-update-script,
  fetchurl,
  lib,
  stdenv,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "tow-boot-rpi4";
  version = "2021.10-004";

  src = fetchurl {
    url = "https://github.com/Tow-Boot/Tow-Boot/releases/download/release-${finalAttrs.version}/raspberryPi-aarch64-${finalAttrs.version}.tar.xz";
    sha256 = "sha256-dO8dFRF8BpJbmWYHAdeLEHZFwcaYcsqgUnA3gLYb2po=";
  };

  unpackPhase = ''
    mkdir -p src
    tar -xf $src -C src
  '';

  installPhase = ''
    mkdir -p "$out"
    cp -R src/raspberryPi-aarch64-$version/*.img "$out"/
    cp -R src/raspberryPi-aarch64-$version/binaries/* "$out"/
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version-regex=release-([0-9.]+-[0-9]+)$" ];
  };

  meta = {
    description = "An opinionated distribution of U-Boot";
    homepage = "https://tow-boot.org/";
    platforms = [ "aarch64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
