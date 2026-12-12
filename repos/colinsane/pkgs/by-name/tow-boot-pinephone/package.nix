{
  nix-update-script,
  fetchurl,
  lib,
  stdenv,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "tow-boot-pinephone";
  version = "2023.07-007";

  src = fetchurl {
    url = "https://github.com/Tow-Boot/Tow-Boot/releases/download/release-${finalAttrs.version}/pine64-pinephoneA64-${finalAttrs.version}.tar.xz";
    sha256 = "sha256-Pv6LJiIpJ3eRVVg9vkPGpoBq08AWQ4gJi/ygGxElgeE=";
  };

  unpackPhase = ''
    mkdir -p src
    tar -xf $src -C src
  '';

  installPhase = ''
    mkdir -p "$out"
    cp -R src/pine64-pinephoneA64-$version/*.img "$out"/
    cp -R src/pine64-pinephoneA64-$version/binaries/* "$out"/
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
