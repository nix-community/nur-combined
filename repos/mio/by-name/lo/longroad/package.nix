{
  lib,
  stdenv,
  pkgs,
  fetchFromGitHub,
  nix,
  nix-update,
  pkgsCross,
  proton-ge-bin,
  python3,
  wineWow64Packages,
  writeShellApplication,
}:

let
  mingw = pkgsCross.mingw-msvcrt-x86_64;
  isLinux = stdenv.hostPlatform.isLinux;
  myLib = import ../../../lib { inherit pkgs; };
  inherit (myLib) mkWindowsAppNoCC;
  wine = wineWow64Packages.full;

  # Proton's Direct3D translation DLLs (vkd3d-proton for D3D12, DXVK for DXGI and
  # D3D11), from one release of it so the pair is the one Proton ships together.
  # Staged here because copying straight from the Proton tarball would make ~400 MB
  # of it a runtime dependency for ~12 MB of DLLs. They are PE DLLs, which a prefix
  # loads; nixpkgs' vkd3d-proton is an ELF build for Wine's modular loader and
  # cannot be used this way.
  protonD3d = pkgs.runCommand "proton-d3d-dlls-${proton-ge-bin.version}" { } ''
    mkdir -p $out/lib/wine
    cp -r ${proton-ge-bin.src}/files/lib/wine/vkd3d-proton $out/lib/wine/
    cp -r ${proton-ge-bin.src}/files/lib/wine/dxvk $out/lib/wine/
    chmod -R u+w $out
  '';

  longroadWindows = mingw.rustPlatform.buildRustPackage {
    pname = "longroad";
    version = "0.1.0-unstable-2026-12-05";

    src = fetchFromGitHub {
      owner = "Lesloo";
      repo = "longroad";
      rev = "f1b255c090e9671365033f7b421c43868ba6a446";
      hash = "sha256-NN3LIWjkR8UlvUmEOLGqhAQPvhkAIgFweAzV7x5raKA=";
    };

    cargoHash = "sha256-n/GdUjzjmg2EzljrlkZdPes/z3WlY5IvfTZ7jXjQNJk=";
    cargoBuildFlags = [
      "-p"
      "longroad"
    ];
    buildFeatures = [ "mimalloc" ];

    # Mimalloc uses GCC's emulated thread-local storage. Rust links with
    # -nodefaultlibs, so supply the MinGW threading runtime explicitly.
    RUSTFLAGS = lib.concatMapStringsSep " " (arg: "-C link-arg=${arg}") [
      "${mingw.windows.mcfgthreads}/lib/libmcfgthread.a"
      "-l:libssp.a"
      "-lntdll"
      "-lkernel32"
      "-ladvapi32"
      "-lmsvcrt"
    ];

    doCheck = false; # Cargo's test executables target Windows.

    passthru.updateScript = writeShellApplication {
      name = "update-longroad";
      runtimeInputs = [
        nix
        nix-update
        python3
      ];
      text = ''
        nix-update --flake --version=branch=main longroad.windowsBuild "$@"
        source_path=$(nix build .#longroad.windowsBuild.src --no-link --print-out-paths)
        python3 - "$source_path/Cargo.toml" <<'PY'
        import pathlib
        import re
        import sys
        import tomllib

        with open(sys.argv[1], "rb") as manifest:
            base = tomllib.load(manifest)["workspace"]["package"]["version"]

        package = pathlib.Path("by-name/lo/longroad/package.nix")
        original = package.read_text()
        updated = re.sub(
            r'(?m)^    version = "[^"]*-unstable-(\d{4}-\d{2}-\d{2})";$',
            lambda match: f'    version = "{base}-unstable-{match[1]}";',
            original,
        )
        if updated != original:
            package.write_text(updated)
        PY
      '';
    };

    meta = {
      description = "Direct3D 12 compatibility runtime for Xbox Series titles";
      longDescription = ''
        Cross-compiles Longroad for 64-bit Windows with MinGW. This build uses
        the system Direct3D 12 runtime; upstream's side-by-side Agility SDK
        loading requires its MSVC build.
      '';
      homepage = "https://github.com/Lesloo/longroad";
      license = lib.licenses.gpl3Plus;
      mainProgram = "longroad.exe";
      platforms = [ "x86_64-windows" ];
    };
  };

  # Linux launcher. Its launch environment is not our own work: it is taken from
  # two projects that already run a Windows Direct3D 12 console title under Wine
  # on Linux, and both are credited in the comments where their pieces are used.
  #
  #   https://github.com/Slaktarn700/SlaktarnVI (Valhalla, by Slaktarn), GPL-3.0:
  #     linux/run-victory.sh and linux/run-xmem.sh. From them: the Wine and vkd3d
  #     DLL overrides, WINEFSYNC, GLIBC_TUNABLES=glibc.pthread.rseq=0, the Mesa
  #     and vkd3d shader cache paths, no core dumps, the realtime-limit-0 warning,
  #     and the Proton/Wine notes in the description below.
  #
  #   https://github.com/lobomfz/VIctory-xmem (lobomfz), GPL-3.0: env.sh and the
  #     memory guidance in its README. From it: the same Wine and shader-cache
  #     variables, the GTT (card-addressable system RAM) warning below 10240 MiB
  #     with its amdgpu.gttsize/ttm.pages_limit kernel command line, and the idle
  #     lock held while the title runs.
  #
  # The Direct3D stack both of them rely on is wired in for real rather than just
  # assumed: vkd3d-proton's d3d12.dll/d3d12core.dll and DXVK's dxgi/d3d11/d3d10core
  # are taken from one Proton release (proton-ge-bin) and installed into the
  # prefix, with the DLL overrides that make Wine use them. Only Proton's DLLs are
  # used, not its launcher or Wine build, because this prefix belongs to nixpkgs'
  # Wine.
  #
  # Both projects in turn credit VIctory by Marvisak.
  #
  # Two things here are deliberately NOT taken from them, so that this launcher
  # stays vendor-neutral and does not need a custom driver:
  #   - their "xmem" mode, the patched Mesa/RADV that maps the title's memory
  #     straight into the card and is selected with VK_DRIVER_FILES. That mapping
  #     needs the runtime to call RADV's private xmem API, so it is a change
  #     inside longroad, not in a wrapper, and it is AMD-only anyway.
  #   - anything that assumes an AMD card. Everything kept below goes through
  #     Wine with vkd3d-proton and DXVK, so AMD (RADV), NVIDIA and Intel work
  #     alike; the Mesa cache variable is simply ignored by non-Mesa drivers, and
  #     the GTT warning only fires where amdgpu exposes it.
  linux = mkWindowsAppNoCC {
    pname = "longroad";
    inherit wine;
    version = longroadWindows.version;
    wineArch = "win64";
    enableMonoBootPrompt = false;
    src = longroadWindows;
    dontUnpack = true;
    passthru = {
      windowsBuild = longroadWindows;
      updateScript = longroadWindows.passthru.updateScript;
    };
    meta = {
      description = "Direct3D 12 compatibility runtime for Xbox Series titles, run through Wine";
      longDescription = ''
        Runs the Windows Longroad build through Wine's Direct3D 12 to Vulkan
        translation layer, so any Vulkan driver will do (AMD, NVIDIA, Intel).
        None of the launch setup is AMD-specific: the Wine/vkd3d DLL overrides,
        WINEFSYNC, the rseq workaround and the shader cache paths are taken from
        Slaktarn700/SlaktarnVI and lobomfz/VIctory-xmem, which run a title of the
        same kind under Wine; see the comments in this package for what comes
        from which. Their custom AMD driver and AMD unified-memory mode ("xmem")
        are not used, because mapping the title's memory straight into the card
        requires Longroad-side integration with RADV's private xmem API.
      '';
      homepage = "https://github.com/Lesloo/longroad";
      license = lib.licenses.gpl3Plus;
      mainProgram = "longroad";
      platforms = [ "x86_64-linux" ];
    };
    winAppInstall = ''
      mkdir -p "$WINEPREFIX/drive_c/Program Files/Longroad"
      cp ${longroadWindows}/bin/longroad.exe "$WINEPREFIX/drive_c/Program Files/Longroad/longroad.exe"

      # Proton's Direct3D stack into system32, where the DLL override in
      # winAppRun makes the prefix use it: vkd3d-proton's d3d12/d3d12core
      # (installed the way upstream's setup_vkd3d_proton.sh does it) and DXVK's
      # dxgi/d3d11/d3d10core. Only Proton's DLLs are used; its launcher and Wine
      # build are not, because this prefix belongs to nixpkgs' Wine.
      sys32="$WINEPREFIX/drive_c/windows/system32"
      for dll in d3d12 d3d12core; do
        install -m644 "${protonD3d}/lib/wine/vkd3d-proton/x86_64-windows/$dll.dll" "$sys32/$dll.dll"
      done
      for dll in dxgi d3d11 d3d10core; do
        install -m644 "${protonD3d}/lib/wine/dxvk/x86_64-windows/$dll.dll" "$sys32/$dll.dll"
      done
    '';
    winAppRun = ''
      # Everything below is taken from two upstream projects, not written here:
      # Slaktarn700/SlaktarnVI (linux/run-victory.sh, linux/run-xmem.sh) and
      # lobomfz/VIctory-xmem (env.sh, README). Each piece names the one it is from.

      # A crash of a title this size leaves about 20 GB of core dump, and writing
      # one has frozen the machine (SlaktarnVI, after PR 36 by Timmybread22).
      ulimit -c 0

      # Electron programs such as VS Code leave a realtime limit of 0 in their
      # children; the kernel then kills the title without a word the first time a
      # thread asks for a realtime turn (SlaktarnVI, run-victory.sh).
      if sed -n 's/^Max realtime timeout *[^ ]* *\(.*\)/\1/p' /proc/self/limits 2>/dev/null | grep -q '^0'; then
        echo "longroad: started with a realtime limit of 0 (from VS Code or another Electron program?): the kernel may end the title without a word. Start it from a terminal of its own or the desktop's menu." >&2
      fi

      # GTT is the system RAM the card can address. Below 10240 MiB the title swaps
      # and stutters (VIctory-xmem's launcher warns the same way; the kernel
      # command line is its advice). amdgpu only: no other driver exposes
      # mem_info_gtt_total, so nothing is said there.
      gtt_mib=0
      for info in /sys/class/drm/card*/device/mem_info_gtt_total; do
        [ -r "$info" ] || continue
        card_mib=$(( $(cat "$info") / 1048576 ))
        [ "$card_mib" -gt "$gtt_mib" ] && gtt_mib=$card_mib
      done
      if [ "$gtt_mib" -gt 0 ] && [ "$gtt_mib" -lt 10240 ]; then
        echo "longroad: the card can address only ''${gtt_mib} MiB of system RAM (GTT); 10240 MiB or more is wanted. Raise it with 'amdgpu.gttsize=11264 ttm.pages_limit=3145728' on the kernel command line." >&2
      fi

      # The vkd3d-proton Direct3D 12 and DXGI DLLs, not any the title ships
      # (SlaktarnVI, run-victory.sh). AMD, NVIDIA and Intel all go through them.
      export WINEDLLOVERRIDES="d3d12,d3d12core,dxgi,d3d11,d3d10core=n,b;''${WINEDLLOVERRIDES:-}"
      export WINEDEBUG="''${WINEDEBUG:--all}"
      export WINEFSYNC="''${WINEFSYNC:-1}"
      # glibc's rseq was seen to upset the runtime's threads under Wine; both
      # projects set this (SlaktarnVI and VIctory-xmem, env.sh).
      export GLIBC_TUNABLES="''${GLIBC_TUNABLES:-glibc.pthread.rseq=0}"
      # Keep the driver's and vkd3d's caches outside the prefix and the working
      # directory, as both projects do. The Mesa one is ignored by NVIDIA's and
      # Intel's drivers; vkd3d's applies to all of them.
      export MESA_SHADER_CACHE_DIR="''${MESA_SHADER_CACHE_DIR:-$HOME/.cache/longroad/mesa-cache}"
      export VKD3D_SHADER_CACHE_PATH="''${VKD3D_SHADER_CACHE_PATH:-$HOME/.cache/longroad/vkd3d-cache}"
      export DXVK_STATE_CACHE_PATH="''${DXVK_STATE_CACHE_PATH:-$HOME/.cache/longroad/dxvk-cache}"
      mkdir -p "$MESA_SHADER_CACHE_DIR" "$VKD3D_SHADER_CACHE_PATH" "$DXVK_STATE_CACHE_PATH"

      # Without these the override above falls back to Wine's builtin d3d12, which
      # lacks what the title asks of it: say so instead of drawing nothing.
      for dll in d3d12.dll d3d12core.dll dxgi.dll d3d11.dll; do
        if [ ! -e "$WINEPREFIX/drive_c/windows/system32/$dll" ]; then
          echo "longroad: $dll is missing from the prefix, so no vkd3d-proton/DXVK. Rebuild it with WA_CLEAN_APP=1 longroad." >&2
          exit 1
        fi
      done

      cd "$WINEPREFIX/drive_c/Program Files/Longroad"
      run=( "$WINE" "$WINEPREFIX/drive_c/Program Files/Longroad/longroad.exe" "''${ARGS[@]}" )
      # An idle/sleep lock while the title runs, as VIctory-xmem holds one. Probe it
      # first: where logind refuses the lock systemd-inhibit runs nothing at all,
      # and then the title would never start.
      if command -v systemd-inhibit >/dev/null 2>&1 \
        && systemd-inhibit --no-ask-password --what=sleep:idle --who=longroad --why=probe --mode=block true >/dev/null 2>&1; then
        exec systemd-inhibit --no-ask-password --what=sleep:idle --who=longroad --why="The title is running" --mode=block "''${run[@]}"
      fi
      exec "''${run[@]}"
    '';
    installPhase = ''
      runHook preInstall
      mv "$out/bin/.launcher" "$out/bin/longroad"
      runHook postInstall
    '';
  };
in
if isLinux then linux else longroadWindows
