{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  fetchpatch,
  makeWrapper,
  python3,
}:
let
  python = python3.withPackages (ps: with ps; [
    aiofiles
    curl-cffi
    pillow
    requests
    tqdm
  ]);
in
stdenvNoCC.mkDerivation {
  pname = "matterport-dl";
  version = "0-unstable-2026-02-14";

  src = fetchFromGitHub {
    owner = "rebane2001";
    repo = "matterport-dl";
    rev = "4ec8c4bffbf0864c0879f81fec4d1f1fd3ec38c9";
    sha256 = "1cnpp05ji25lmqc254y6s55mf9caj3hhcp59kms47ky3b6lfacgm";
  };

  # Backport https://github.com/rebane2001/matterport-dl/pull/215
  patches = [
    (fetchpatch {
      name = "matterport-dl-showcase-26.patch";
      url = "https://github.com/rebane2001/matterport-dl/compare/4ec8c4bffbf0864c0879f81fec4d1f1fd3ec38c9...de5970e4d3cd30de4a4379d1778352e30b431920.diff";
      includes = [ "matterport-dl.py" ];
      hash = "sha256-aH+FkOG/J0X5tDpaBfVGkkpcc2wPPHrFWYEpInjeAac=";
    })
  ];

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    install -Dm644 -t "$out/share/matterport-dl" \
      matterport-dl.py _matterport_interactive.py JSNetProxy.js
    makeWrapper ${python}/bin/python "$out/bin/matterport-dl" \
      --add-flags "$out/share/matterport-dl/matterport-dl.py"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    # Upstream exits with status 1 after printing help.
    "$out/bin/matterport-dl" --help > help.txt || test $? -eq 1
    grep -q 'Serving options:' help.txt
    runHook postInstallCheck
  '';

  meta = {
    description = "Download and serve Matterport tours offline";
    homepage = "https://github.com/rebane2001/matterport-dl";
    license = lib.licenses.unlicense;
    mainProgram = "matterport-dl";
    platforms = lib.platforms.unix;
  };
}
