{
  lib,
  buildFHSEnv,
  fetchFromGitHub,
  nix-update,
  python3,
  runCommand,
  writeShellApplication,
  writeShellScript,
}:

let
  pname = "resortcompiled";
  version = "0.2.3-netplay-preview";

  src = fetchFromGitHub {
    owner = "redluigi323";
    repo = "ResortCompiled";
    tag = "v${version}";
    hash = "sha256-/LDIKnHGj/CeFguRp3Q+XBtXfswFDxHu8JhOXnEWn/g=";
  };

  source = runCommand "${pname}-source-${version}" { } ''
    cp -r --no-preserve=mode ${src} "$out"
    substituteInPlace "$out/scripts/release/build.sh" \
      --replace-fail \
        $'python3 -m venv .venv-launcher\n.venv-launcher/bin/python -m pip install -r launcher/requirements.txt\n.venv-launcher/bin/python scripts/release/package.py --version "$VERSION" --archive' \
        '${python}/bin/python3 scripts/release/package.py --version "$VERSION" --stage-only'
    # Keep the Nix compiler's runtime search paths when staging the payload.
    substituteInPlace "$out/scripts/release/package.py" \
      --replace-fail "'--set-rpath', '\$ORIGIN', str(target / executable)" \
                    "'--add-rpath', '\$ORIGIN', str(target / executable)"
  '';

  python = python3.withPackages (
    ps: with ps; [
      numpy
      pyopengl
      pyside6
      pyyaml
      tomlkit
    ]
  );

  entry = writeShellScript pname ''
    set -euo pipefail

    usage() {
      cat <<'USAGE'
    Usage:
      resortcompiled build DISC NEW_BUILD_DIRECTORY
      resortcompiled launch BUILD_DIRECTORY

    Build requires a matching PAL Wii Sports Resort disc image (RZTP01).
    The first build downloads dependencies using the upstream build scripts.
    USAGE
    }

    case "''${1:-}" in
      -h|--help)
        usage
        ;;
      build)
        if [[ $# != 3 ]]; then usage >&2; exit 2; fi
        if [[ ! -f "$2" ]]; then
          printf 'Disc image does not exist: %s\n' "$2" >&2
          exit 2
        fi
        image="$(realpath -- "$2")"
        mkdir -- "$3"
        cd -- "$3"
        cp -r --no-preserve=mode ${source}/. .
        bash setup.sh --no-apt
        bash scripts/release/build.sh "$image" ${version}
        ;;
      launch)
        if [[ $# != 2 ]]; then usage >&2; exit 2; fi
        if [[ ! -f "$2/launcher/payload/release.json" ]]; then
          printf 'No staged ResortCompiled build in %s\n' "$2" >&2
          exit 2
        fi
        exec ${python}/bin/python3 "$2/launcher/app.py"
        ;;
      *)
        usage >&2
        exit 2
        ;;
    esac
  '';
in
# The proprietary DOL is needed for translation. Compile in the user's
# workspace so the game files and generated code stay outside the Nix store.
buildFHSEnv {
  inherit pname version;
  runScript = entry;
  targetPkgs =
    pkgs: with pkgs; [
      alsa-lib
      bash
      cacert
      clang
      cmake
      curl
      dbus
      dotnetCorePackages.sdk_8_0
      gcc
      git
      libdrm
      libgbm
      libglvnd
      libpng
      libpulseaudio
      libusb1
      libxkbcommon
      libxrandr
      lld
      ninja
      openssl
      patchelf
      pipewire
      pkg-config
      python
      rsync
      stdenv.cc.libc.dev
      systemd
      util-linux
      vulkan-loader
      vulkan-headers
      wayland
    ];
  meta = {
    description = "Local source build and launcher for ResortCompiled";
    homepage = "https://github.com/redluigi323/ResortCompiled";
    license = lib.licenses.gpl3Only;
    mainProgram = pname;
    platforms = [ "x86_64-linux" ];
  };
  passthru = {
    inherit src;
    updateScript = writeShellApplication {
      name = "update-resortcompiled";
      runtimeInputs = [ nix-update ];
      text = ''
        exec nix-update --flake --version-regex '^v([0-9]+\.[0-9]+\.[0-9]+-netplay-preview)$' resortcompiled "$@"
      '';
    };
  };
}
