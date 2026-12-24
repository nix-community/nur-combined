{
  fetchFromGitHub,
  lib,
  makeWrapper,
  python-libzim_3,
  python3,
  stdenv,
  unstableGitUpdater,
}:
stdenv.mkDerivation {
  pname = "kiwix-mcp";
  version = "0-unstable-2026-12-14";

  src = fetchFromGitHub {
    owner = "roanpy";
    repo = "kiwix-mcp";
    rev = "f4bbc2212f961f13e089800dae0237991ed7daf9";
    hash = "sha256-zxvGPjeNyE222NqjLAdxYo6/O+3T0svYV0heP1YuDRo=";
  };

  nativeBuildInputs = [
    makeWrapper
    python3.pkgs.setuptools
    python3.pkgs.pypaBuildHook
    python3.pkgs.pypaInstallHook
    python3.pkgs.wrapPython
  ];

  propagatedBuildInputs = [
    python3.pkgs.beautifulsoup4
    python3.pkgs.mcp
    # kiwix-mcp specifies `libzim>=3.12,<4`.
    # the 4.x libzim renamed everything from camelCase to snake case, so we can't trivially relax that version requirement.
    python-libzim_3
  ];

  postPatch = ''
    cp -a ${./main.py} kiwix-mcp
  '';

  postInstall = ''
    mkdir -p $out/bin
    cp -a kiwix-mcp $out/bin
  '';

  postFixup = ''
    wrapPythonPrograms
  '';

  strictDeps = true;
  __structuredAttrs = true;

  passthru = {
    pythonModule = python3;
    updateScript = unstableGitUpdater { };
  };

  meta = {
    description = "MCP server for local Kiwix ZIM archives";
    homepage = "https://github.com/roanpy/kiwix-mcp";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ colinsane ];
    mainProgram = "kiwix-mcp";
    platforms = lib.platforms.linux;
  };
}
