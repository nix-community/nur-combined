{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  nix-update-script,
}:
let
  pname = "fluent-kvantum-theme";
  owner = "vinceliuice";
  repo = "Fluent-kde";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  inherit pname;
  version = "2021-11-04";

  src = fetchFromGitHub {
    inherit owner repo;
    rev = finalAttrs.version;
    sha256 = "sha256-7frKNgaX3xSr8bapzWlusNss463RTmPbAfg+N66o44A=";
  };

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/Kvantum"
    cp -r "$src/Kvantum"/Fluent* "$out/share/Kvantum"

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Fluent design theme for kvantum";
    changelog = "https://github.com/${owner}/${repo}/releases/tag/${finalAttrs.version}";
    homepage = "https://github.com/${owner}/${repo}";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.unix;
  };
})
