{
  lib,
  clangStdenv,
  fetchFromGitHub,
  bashInteractive,
  cmake,
  coreutils,
  ninja,
  python3,
  runtimeShell,
  SDL2,
  libGL,
  libx11,
  vulkan-loader,
  wgpu-native,
  writeShellApplication,
  nix-update-script,
  gt4,
  gt4recomp-host,
  image ? gt4,
}:

clangStdenv.mkDerivation (
  finalAttrs:
  let
    wgpuLib = "${lib.getLib wgpu-native}/lib/libwgpu_native${clangStdenv.hostPlatform.extensions.sharedLibrary}";

    runtimeLibs = [
      vulkan-loader
      libGL
    ];

    tools = clangStdenv.mkDerivation {
      pname = "ps2-web-recomp-tools";
      inherit (finalAttrs) version src;

      strictDeps = true;

      nativeBuildInputs = [
        cmake
        ninja
      ];

      ninjaFlags = [
        "eerecomp"
        "vurecomp"
      ];

      installPhase = ''
        runHook preInstall

        install -Dm755 eerecomp vurecomp -t "$out/bin"

        runHook postInstall
      '';
    };
  in
  {
    pname = "gt4recomp";
    version = "0-unstable-2026-11-12";

    src = fetchFromGitHub {
      owner = "snuri00";
      repo = "ps2-web-recomp";
      rev = "d8a0a452274447b8e1da984bba1a82f7716e3e8f";
      hash = "sha256-chIi5zDpRGNBoEFR7RAGB/hNd4VXDKql+7urH0do/38=";
    };

    strictDeps = true;

    nativeBuildInputs = [
      cmake
      ninja
      python3
    ];

    buildInputs = [
      SDL2
      libx11
      wgpu-native
    ];

    dontConfigure = true;

    postPatch = ''
      patchShebangs --build scripts
      substituteInPlace CMakeLists.txt \
        --replace-fail 'EXISTS "''${PS2_WGPU_DIR}/lib/libwgpu_native.a"' 'EXISTS "${wgpuLib}"' \
        --replace-fail '"''${PS2_WGPU_DIR}/include"' '"${lib.getDev wgpu-native}/include"' \
        --replace-fail '"''${PS2_WGPU_DIR}/lib/libwgpu_native.a"' '"${wgpuLib}"'
    '';

    preBuild = ''
      mkdir -p build/tools
      ln -s ${lib.getExe' tools "eerecomp"} ${lib.getExe' tools "vurecomp"} build/tools/
    '';

    buildPhase = ''
      runHook preBuild

      # scripts/port.sh and scripts/cxx.sh use `compgen`, which requires bashInteractive.
      ${lib.getExe bashInteractive} ./scripts/port.sh gt4 ${lib.escapeShellArg (toString image)} --native-only

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      install -Dm755 build/native-gt4/ps2run "$out/libexec/gt4recomp/ps2run"
      install -Dm644 games/gt4/core.elf "$out/share/gt4recomp/core.elf"
      ln -s ${lib.escapeShellArg (toString image)} "$out/share/gt4recomp/disc.iso"

      mkdir -p "$out/bin"
      cat > "$out/bin/gt4recomp" <<'EOF'
      #!@shell@
      set -eu

      export LD_LIBRARY_PATH="@runtimeLibs@''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      data_home="''${XDG_DATA_HOME:-''${HOME:?HOME or XDG_DATA_HOME must be set}/.local/share}/gt4recomp"
      @mkdir@ -p "$data_home"

      exec "@out@/libexec/gt4recomp/ps2run" "@out@/share/gt4recomp/core.elf" \
        --disc "@out@/share/gt4recomp/disc.iso" \
        --memcard "$data_home/gt4.ps2" \
        --window \
        "$@"
      EOF
      substituteInPlace "$out/bin/gt4recomp" \
        --replace-fail "@shell@" "${runtimeShell}" \
        --replace-fail "@runtimeLibs@" "${lib.makeLibraryPath runtimeLibs}" \
        --replace-fail "@mkdir@" "${lib.getExe' coreutils "mkdir"}" \
        --replace-fail "@out@" "$out"
      chmod 755 "$out/bin/gt4recomp"

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck

      ${runtimeShell} -n "$out/bin/gt4recomp"

      test_home="$(mktemp -d)"
      (
        unset XDG_DATA_HOME
        HOME="$test_home" \
          SDL_VIDEODRIVER=dummy \
          SDL_AUDIODRIVER=dummy \
          PS2_SDL_RENDERER=1 \
          "$out/bin/gt4recomp" --frames 1
      )
      test -d "$test_home/.local/share/gt4recomp"

      runHook postInstallCheck
    '';

    passthru = {
      inherit image tools;
      hostTests = gt4recomp-host;
      updateScript = writeShellApplication {
        name = "update-gt4recomp";
        text = ''
          export UPDATE_NIX_ATTR_PATH="gt4recomp"
          exec ${
            lib.escapeShellArgs (nix-update-script {
              extraArgs = [ "--version=branch" ];
            })
          } "$@"
        '';
      };
    };

    meta = {
      description = "Statically recompiled native Linux build of Gran Turismo 4";
      longDescription = ''
        Builds Gran Turismo 4 from the selected PS2 disc image during the Nix
        build using ps2-web-recomp's native Linux runner. The default image is
        supplied by the gt4 package; use the image argument to select another
        ISO. The package contains game-derived code and data and is unfree.
      '';
      homepage = "https://github.com/snuri00/ps2-web-recomp";
      license = with lib.licenses; [
        mit
        unfree
      ];
      sourceProvenance = [ lib.sourceTypes.fromSource ];
      mainProgram = "gt4recomp";
      platforms = lib.platforms.linux;
    };
  }
)
