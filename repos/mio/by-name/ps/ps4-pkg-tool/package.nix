{
  lib,
  stdenv,
  cmake,
  fetchFromGitHub,
  nix-update-script,
  zlib,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "ps4-pkg-tool";
  version = "20260801-153821-45baedaa";

  src = fetchFromGitHub {
    owner = "xXJSONDeruloXx";
    repo = "ps4-pkg-tools";
    tag = "v${finalAttrs.version}";
    fetchSubmodules = true;
    hash = "sha256-r7t4UR1S+gIM7xFtdyc+YXKe2KCufXdDMNKVmA2ld1s=";
  };

  nativeBuildInputs = [ cmake ];
  buildInputs = [ zlib ];
  strictDeps = true;

  cmakeFlags = [ "-DBUILD_PKG_QT_GUI=OFF" ];

  doInstallCheck = true;
  installCheckPhase = ''
    "$out/bin/ps4-pkg-tool" --help 2>&1 | grep -F 'Usage: ps4-pkg-tool'
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Standalone PlayStation 4 PKG extractor and decryptor";
    homepage = "https://github.com/xXJSONDeruloXx/ps4-pkg-tools";
    license = lib.licenses.gpl2Only;
    platforms = lib.platforms.linux;
    mainProgram = "ps4-pkg-tool";
  };
})
