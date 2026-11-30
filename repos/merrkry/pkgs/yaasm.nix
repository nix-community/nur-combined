{
  fetchFromGitHub,
  git,
  lib,
  makeWrapper,
  rustPlatform,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  __structuredAttrs = true;

  pname = "yaasm";
  version = "0-unstable-2026-11-30";

  src = fetchFromGitHub {
    owner = "merrkry";
    repo = "yaasm";
    rev = "596230ab0fdf8fa79ad13e8f6f2b820fec7fe741";
    hash = "sha256-/HB6GZj9mdvBMm/MSpjzI5bNTC/CDfgHq1JwL0WbgKU=";
  };

  cargoHash = "sha256-v9wqVVxdGGIueS5yzdsQPH0HrFkC+iUdFQKGiuh1iII=";

  strictDeps = true;
  nativeBuildInputs = [ makeWrapper ];
  nativeCheckInputs = [ git ];

  postInstall = ''
    wrapProgram $out/bin/yaasm --prefix PATH : ${lib.makeBinPath [ git ]}
  '';

  meta = {
    description = "Yet another agent skills manager";
    homepage = "https://github.com/merrkry/yaasm";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ merrkry ];
    mainProgram = "yaasm";
  };
})
