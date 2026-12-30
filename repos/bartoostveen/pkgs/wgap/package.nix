{
  lib,
  python3Packages,
  fetchFromForgejo,
  nix-update-script,
  yq,
  moreutils,
}:

python3Packages.buildPythonApplication {
  pname = "wgap_daemon";
  version = "0-unstable-2026-12-13";

  pyproject = true;

  src = fetchFromForgejo {
    domain = "forge.koenoostveen.nl";
    owner = "koen";
    repo = "wg-lan-autodiscovery";
    rev = "15d642a8e3ea9425446e7f3d26ef9e7f619105e3";
    hash = "sha256-AGxguJwwb5348XN4XlLLlIPmKBJynzIdbjep64mf+Qg=";
    leaveDotGit = true;
  };

  postPatch = ''
    ${lib.getExe' yq "tomlq"} -t \
      '."build-system".requires = ["uv_build==${python3Packages.uv-build.version}"]' \
      pyproject.toml | ${lib.getExe' moreutils "sponge"} pyproject.toml
  '';

  build-system = [
    python3Packages.uv-build
  ];

  dependencies = [
    python3Packages.ifaddr
    python3Packages.pynacl
  ];

  pythonImportsCheck = [
    "wgap_daemon"
  ];

  pythonRelaxDeps = [
    "uv_build"
  ];

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch=main" ]; };

  meta = {
    description = "Small daemon to automatically peer with preconfigured Wireguard peers";
    homepage = "https://forge.koenoostveen.nl/koen/wg-lan-autodiscovery.git";
    license = [ ];
    maintainers = with lib.maintainers; [ bartoostveen ];
    mainProgram = "daemon";
  };
}
