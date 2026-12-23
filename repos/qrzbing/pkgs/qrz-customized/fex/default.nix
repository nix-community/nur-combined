{
  lib,
  stdenv,
  buildPackages,
  fetchFromGitHub,
  patchelf,
  fex,
  alsa-lib,
  libdrm,
  libGL,
  libx11,
  libxcb,
  libxext,
  libxrandr,
  libxrender,
  libxshmfence,
  vulkan-loader,
  wayland,
}:

let
  droiddeckPatches = fetchFromGitHub {
    owner = "Droid-Deck";
    repo = "DroidDeck";
    rev = "3be8293dccaa8e859248d0e60221f652133fabc4";
    sparseCheckout = [ "tools/fex/patches" ];
    hash = "sha256-xXCnFTIEOkgYBKXjdEGqjsZzFL0yGV+T95CUhOMP7M4=";
  };

  # Curated Linux FEX subset for Android / 39-bit VA / Wayland + Vulkan Thunks
  # (skips DroidDeck LD_PRELOAD libc-wrapper patches redundant under Oronix lkernel,
  # ARM64EC/WoW64 Windows DLL patches, and heavy anticheat/47-bit MAP_FIXED patches).
  patchNames = [
    # Android / lkernel compatibility
    "0001-openat2-enosys-fallback.patch"
    "0014-guest-preload-drops-host-libraries.patch"
    "0017-fd-exec-keeps-argv0-and-path.patch"
    "0028-guest-cmdline-without-checkpoint-restore.patch"
    # Small (39-bit) host VA space
    "0003-allocator32-map32bit-exhaustion.patch"
    "0020-guest-stack-clear-of-host-stack-reserve.patch"
    "0048-fex-memory-clear-of-guest-libraries-on-small-address-spaces.patch"
    # Signals, SMC, auxv, and concurrency fixes
    "0004-auxv-at-platform.patch"
    "0006-smc-alias-of-code-created-after-translation.patch"
    "0008-signal-return-restores-syscall-state.patch"
    "0009-signal-handler-escape-frees-host-stack.patch"
    "0011-thunk-calls-mark-spilled-state.patch"
    "0012-signal-return-applies-guest-registers.patch"
    "0063-LookupCache-Unmark-the-overcommit-range-before-freeing-it.patch"
    # Graphics Thunks (libOpenGL overlay, 64-bit Wayland+EGL, 32-bit Vulkan)
    "0015-gl-thunk-overlays-libopengl.patch"
    "0019-wayland-and-egl-thunks-for-64-bit-guests.patch"
    "0030-vulkan-thunk-for-32-bit-guests.patch"
  ];

  canExecuteHost = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  hostEmulator = stdenv.hostPlatform.emulator buildPackages;

  # Host libraries dlopen()'d by HostThunks; /run/opengl-driver/lib stays first
  # so Turnip/Zink (Oronix) or system GL/Vulkan drivers (NixOS) win without LD_LIBRARY_PATH.
  hostThunkRuntimePath =
    "/run/opengl-driver/lib:"
    + lib.makeLibraryPath [
      vulkan-loader
      libGL
      wayland
      libdrm
      alsa-lib
      libx11
      libxcb
      libxext
      libxrandr
      libxrender
      libxshmfence
    ];

  baseFex = fex.override (
    {
      withQt = false;
    }
    // lib.optionalAttrs (!canExecuteHost) {
      # Upstream nixpkgs passes host `python3` in nativeBuildInputs; override to
      # buildPackages.python3 only when cross-compiling so native aarch64 drv is untouched.
      python3 = buildPackages.python3;
    }
  );
in
baseFex.overrideAttrs (old: {
  patches =
    (old.patches or [ ])
    ++ map (name: "${droiddeckPatches}/tools/fex/patches/${name}") patchNames;

  nativeBuildInputs =
    (old.nativeBuildInputs or [ ])
    ++ [ patchelf ]
    ++ lib.optionals (!canExecuteHost) [ buildPackages.lld ];

  cmakeFlags = (old.cmakeFlags or [ ]) ++ [
    # Keep binary portable across ARMv8-A phones instead of tuning to builder /proc/cpuinfo.
    (lib.cmakeFeature "TUNE_CPU" "none")
    (lib.cmakeFeature "TUNE_ARCH" "armv8-a")
  ];

  preConfigure =
    (old.preConfigure or "")
    + lib.optionalString (!canExecuteHost && stdenv.buildPlatform.isx86_64) ''
      # Upstream nixpkgs hardcodes x86_64-unknown-linux-gnu-clang in toolchain_nix_x86_64.txt,
      # but on an x86_64 build host pkgsCross.gnu64's clang wrapper installs unprefixed clang/clang++.
      for flag in $cmakeFlags; do
        case "$flag" in
          -DX86_64_TOOLCHAIN_FILE*=*)
            tc="''${flag#*=}"
            sed 's|/bin/x86_64-unknown-linux-gnu-clang|/bin/clang|g' "$tc" > "$NIX_BUILD_TOP/toolchain_x86_64.txt"
            cmakeFlagsArray+=("-DX86_64_TOOLCHAIN_FILE:STRING=$NIX_BUILD_TOP/toolchain_x86_64.txt")
            ;;
        esac
      done
    '';

  postPatch =
    (old.postPatch or "")
    + ''
      # Keep Clang stack protector out of 64-bit GuestThunks so r11 (host fn ptr)
      # is never clobbered by stack canary prologue instructions.
      substituteInPlace ThunkLibs/GuestLibs/CMakeLists.txt \
        --replace-fail \
          'target_compile_options(''${NAME}-guest PRIVATE -fwrapv)' \
          'target_compile_options(''${NAME}-guest PRIVATE -fwrapv -fno-stack-protector)'
    ''
    + lib.optionalString (!canExecuteHost) ''
      substituteInPlace CMakeLists.txt \
        --replace-fail \
          'if (NOT CMAKE_CROSSCOMPILING AND NOT BUILD_STEAM_SUPPORT)' \
          'if (NOT BUILD_STEAM_SUPPORT)'
      substituteInPlace ThunkLibs/HostLibs/CMakeLists.txt \
        --replace-fail \
          'COMMAND thunkgen' \
          'COMMAND "${hostEmulator}" $<TARGET_FILE:thunkgen>'
      substituteInPlace ThunkLibs/GuestLibs/CMakeLists.txt \
        --replace-fail \
          'set(GENERATOR_EXE thunkgen)' \
          'set(GENERATOR_EXE $<TARGET_FILE:thunkgen>)' \
        --replace-fail \
          'COMMAND "''${GENERATOR_EXE}"' \
          'COMMAND "${hostEmulator}" "''${GENERATOR_EXE}"'
    '';

  doCheck = false;

  postFixup = (old.postFixup or "") + ''
    for f in "$out"/bin/FEX "$out"/lib/fex-emu/HostThunks/*.so "$out"/lib/fex-emu/HostThunks_32/*.so; do
      [ -f "$f" ] || continue
      cur_rpath="$(patchelf --print-rpath "$f")"
      patchelf --set-rpath "${hostThunkRuntimePath}''${cur_rpath:+:$cur_rpath}" "$f"
    done
  '';

  passthru = (old.passthru or { }) // {
    # Patch set is pinned to FEX 2612.1; update deliberately alongside patches.
    skipUpdate = true;
  };

  meta = (old.meta or { }) // {
    description = "FEX x86/x86-64 emulator for ARM64 Linux with DroidDeck Android/39-bit/thunk patches";
    # Upstream FEX is MIT; DroidDeck patch series is GPL-3.0.
    license = lib.licenses.gpl3Only;
  };
})
