{
  # keep-sorted start
  fetchFromGitHub,
  grim,
  imagemagick,
  lib,
  libxkbcommon,
  python3Packages,
  systemd,
  wtype,
  # keep-sorted end
}: let
  inherit
    (lib)
    # keep-sorted start
    getLib
    makeBinPath
    # keep-sorted end
    ;
  inherit
    (python3Packages)
    # keep-sorted start
    buildPythonApplication
    hatchling
    pytestCheckHook
    # keep-sorted end
    ;

  # Hypruse requires the MCP 1.x SDK.
  mcp = python3Packages.mcp_1 or python3Packages.mcp;

  runtimePath = makeBinPath [
    # keep-sorted start
    grim
    imagemagick
    systemd
    wtype
    # keep-sorted end
  ];
in
  buildPythonApplication rec {
    pname = "hypruse";
    version = "0.16.1";
    pyproject = true;

    src = fetchFromGitHub {
      owner = "IlyasKhallouki";
      repo = "hypruse";
      tag = "v${version}";
      hash = "sha256-1MibWLJKheeOmVlkqXqH0+aeuRCIM1EELwzWt9cvI9w=";
    };

    build-system = [hatchling];
    dependencies = [mcp];
    nativeCheckInputs = [pytestCheckHook];
    pythonImportsCheck = ["hypruse"];

    # Test the installed wheel's skill rather than the checkout-only location.
    postPatch = ''
      substituteInPlace src/hypruse/keymap.py \
        --replace-fail 'ctypes.util.find_library("xkbcommon")' '"${getLib libxkbcommon}/lib/libxkbcommon.so.0"'
      substituteInPlace tests/test_skill.py \
        --replace-fail 'ROOT / "skills" / "hypruse"' 'Path(skill.__file__).resolve().parent / "skill"'
    '';

    # Use hyprctl from the running compositor, not a separately pinned Hyprland.
    makeWrapperArgs = ["--prefix" "PATH" ":" runtimePath];

    meta = with lib; {
      # keep-sorted start
      description = "Hyprland computer use over MCP with native Wayland input";
      homepage = "https://github.com/IlyasKhallouki/hypruse";
      license = licenses.mit;
      mainProgram = "hypruse";
      platforms = platforms.linux;
      # keep-sorted end
    };
  }
