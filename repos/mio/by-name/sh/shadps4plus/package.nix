{
  lib,
  stdenv,
  cmake,
  fetchFromGitHub,
  zlib,
  cryptopp,
  coreutils,
  git,
  nix-update,
  writeShellApplication,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "shadps4plus";
  version = "1.1";

  src = fetchFromGitHub {
    owner = "AzaharPlus";
    repo = "shadPS4Plus";
    tag = "PKG_EXTRACTOR_${builtins.replaceStrings [ "." ] [ "_" ] finalAttrs.version}";
    fetchSubmodules = true;
    hash = "sha256-9Enm8HjUxsHs1jI0I/37DqbjDsBeFWSpbHQbziD+bjI=";
  };

  sourceRoot = "source/extractor";
  nativeBuildInputs = [ cmake ];
  buildInputs = [
    cryptopp
    zlib
  ];
  strictDeps = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 pkg_extractor "$out/bin/pkg_extractor"
    runHook postInstall
  '';

  patches = [ ./cryptopp-location.patch ];

  postPatch = ''
    substituteInPlace CMakeLists.txt \
      --replace-fail @CRYPTOPP_LIB@ ${cryptopp}/lib/libcryptopp.so
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    mkdir -p "$TMPDIR/home/.local/share"
    output=$(HOME="$TMPDIR/home" "$out/bin/pkg_extractor")
    grep -F "doesn't appear to be a valid PKG" <<< "$output"
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-shadps4plus";
    runtimeInputs = [
      coreutils
      git
      nix-update
    ];
    text = ''
      tag=$(git ls-remote --tags --refs https://github.com/AzaharPlus/shadPS4Plus.git 'PKG_EXTRACTOR_*' \
        | cut -d/ -f3 | sort -V | tail -n 1)
      if [ -z "$tag" ]; then
        echo "No PKG_EXTRACTOR tag found" >&2
        exit 1
      fi
      version=$(printf '%s' "''${tag#PKG_EXTRACTOR_}" | tr '_' '.')
      nix-update --flake --version "$version" shadps4plus "$@"
    '';
  };

  meta = {
    description = "Standalone PlayStation 4 PKG extractor";
    homepage = "https://github.com/AzaharPlus/shadPS4Plus";
    license = lib.licenses.gpl2Only;
    platforms = lib.platforms.linux;
    mainProgram = "pkg_extractor";
  };
})
