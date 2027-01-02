{
  lib,
  stdenv,
  clangStdenv,
  buildEnv,
  fetchFromGitHub,
  makeWrapper,
  SDL2,
  freetype,
  fontconfig,
  dejavu_fonts,
  noto-fonts,
  noto-fonts-cjk-sans,
  liberation_ttf,
  llvmPackages,
  python3,
  bash,
  curl,
  git,
  gnutar,
  gzip,
  xz,
  zstd,
  unzip,
  which,
  gnused,
  coreutils,
  findutils,
  cmake,
  ninja,
  pkg-config,
  xcodegen,
  nix-update,
  writeText,
  writeShellApplication,
}:

let
  # Upstream's Makefile and Python build driver use a single prefix for the
  # host bridge libraries. Keep that layout while sourcing every component
  # from Nix instead of Homebrew.
  hostLibraries = buildEnv {
    name = "source-recomp-host-libraries";
    paths = [
      SDL2
      (lib.getDev SDL2)
      freetype
      (lib.getDev freetype)
      fontconfig
      (lib.getDev fontconfig)
    ];
  };

  runtimeTools = [
    bash
    python3
    clangStdenv.cc
    llvmPackages.bintools
    curl
    git
    gnutar
    gzip
    xz
    zstd
    unzip
    which
    gnused
    coreutils
    findutils
    cmake
    ninja
    pkg-config
    xcodegen
  ];

  fontsConf = writeText "source-recomp-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <include>${fontconfig.out}/etc/fonts/fonts.conf</include>
      <include ignore_missing="yes">${fontconfig.out}/etc/fonts/conf.d</include>
      <dir>${dejavu_fonts}/share/fonts/truetype</dir>
      <dir>${noto-fonts}/share/fonts/noto</dir>
      <dir>${noto-fonts-cjk-sans}/share/fonts/opentype/noto-cjk</dir>
      <dir>${liberation_ttf}/share/fonts/truetype</dir>
      <dir>/System/Library/Fonts</dir>
      <dir>/System/Library/Fonts/Supplemental</dir>
      <dir>/Library/Fonts</dir>
    </fontconfig>
  '';
in
clangStdenv.mkDerivation (
  finalAttrs:
  {
    pname = "source-recomp";
    version = "0.6.0";

    src = fetchFromGitHub {
      owner = "kanapitsas";
      repo = "source-recomp";
      tag = "v${finalAttrs.version}";
      hash = "sha256-vpuAGTOqAbfT4mGohktRwZWia2sb49g4DtP5DJ8kq9g=";
    };

    patches = [
      ./pe-fixture-clang.patch
      ./native-plugin-fixture-unused.patch
      ./test-installer-no-sandbox.patch
    ];

    nativeBuildInputs = [
      makeWrapper
      python3
      llvmPackages.bintools
    ];

    buildInputs = [
      SDL2
      freetype
      fontconfig
      dejavu_fonts
      noto-fonts
      noto-fonts-cjk-sans
      liberation_ttf
    ];

    dontConfigure = true;

    preBuild = ''
      export PATH="$PATH:/usr/bin:/bin:/usr/sbin:/sbin"
      export XDG_CACHE_HOME="$TMPDIR/fontconfig-cache"
      mkdir -p "$XDG_CACHE_HOME"
    '';

    env = {
      FONTCONFIG_FILE = fontsConf;
      P2_HOST_PREFIX = hostLibraries;
      PE_FIXTURE_CLANG = "${llvmPackages.clang-unwrapped}/bin/clang";
      PYTHON = "${python3}/bin/python3";
    };

    buildPhase = ''
      runHook preBuild
      make -j''${NIX_BUILD_CORES:-1} build/abi-smoke \
        CC=${clangStdenv.cc}/bin/clang
      runHook postBuild
    '';

    doCheck = true;
    checkPhase = ''
      runHook preCheck
      # The system swiftc needs the host Xcode SDK, not Nix's apple-sdk.
      unset SDKROOT DEVELOPER_DIR
      make check CC=${clangStdenv.cc}/bin/clang
      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall

      mkdir -p "$out/share/source-recomp" "$out/libexec"
      cp -R ${finalAttrs.src}/. "$out/share/source-recomp/"

      cat > "$out/libexec/source-recomp-setup" <<'EOF'
      #!/usr/bin/env bash
      set -euo pipefail

      state="''${SOURCE_RECOMP_STATE:-''${XDG_DATA_HOME:-$HOME/.local/share}/source-recomp/src}"
      mkdir -p "$state"
      cp -Rf "@source@/." "$state"/
      chmod -R u+w "$state"
      cd "$state"
      exec ./setup.sh "$@"
      EOF
      substituteInPlace "$out/libexec/source-recomp-setup" \
        --replace-fail '@source@' "$out/share/source-recomp"
      chmod +x "$out/libexec/source-recomp-setup"

      makeWrapper ${bash}/bin/bash "$out/bin/source-recomp" \
        --add-flags "$out/libexec/source-recomp-setup" \
        --set-default P2_HOST_DEPS bundle \
        --prefix PATH : ${lib.makeBinPath runtimeTools}

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      SOURCE_RECOMP_STATE="$TMPDIR/source-recomp-state" \
        "$out/bin/source-recomp" --help | grep -F 'usage: ./setup.sh'
      runHook postInstallCheck
    '';

    passthru.updateScript = writeShellApplication {
      name = "update-source-recomp";
      runtimeInputs = [
        git
        nix-update
      ];
      text = ''
        version=$(git ls-remote --tags --refs https://github.com/kanapitsas/source-recomp.git \
          'refs/tags/v[0-9]*' | awk -F/ '{print $3}' | \
          grep -E '^v[0-9]+(\.[0-9]+){2}(-[0-9A-Za-z.-]+)?$' | sort -V | tail -n1)
        if [[ -z "$version" ]]; then
          echo "No matching source-recomp release tag found" >&2
          exit 1
        fi
        nix-update --version "''${version#v}" source-recomp
      '';
    };

    meta = {
      description = "Portal 2, Half-Life 2 and Portal static recompiler for Apple silicon";
      longDescription = ''
        Source-recomp translates the x86 Linux binaries from the user's own
        Steam copies of Portal 2, Half-Life 2 and Portal into C, then compiles
        them into native Apple silicon applications. The game code is generated
        locally and is not included in this package.

        Run `source-recomp --detect` to locate complete Steam installations and
        Linux depots, or pass the game and depot directories explicitly. Builds
        and local configuration are stored in
        `$XDG_DATA_HOME/source-recomp/src` by default; override that location with
        `SOURCE_RECOMP_STATE`.
      '';
      homepage = "https://github.com/kanapitsas/source-recomp";
      changelog = "https://github.com/kanapitsas/source-recomp/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.gpl3Only;
      mainProgram = "source-recomp";
      platforms = [ "aarch64-darwin" ];
      sourceProvenance = [ lib.sourceTypes.fromSource ];
      hydraPlatforms = [ ];
    };
  }
  // lib.optionalAttrs stdenv.hostPlatform.isDarwin {
    # Upstream's macOS tests invoke system tools (`/bin/cp`, `xcode-select`, and
    # the SDK) which are not visible inside Nix's Darwin sandbox.
    __noChroot = true;
  }
)
