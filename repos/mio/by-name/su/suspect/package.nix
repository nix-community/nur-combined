{
  lib,
  stdenv,
  fetchgit,
  pkgsCross,
  rustPlatform,
  directx-shader-compiler,
  makeWrapper,
  makeDesktopItem,
  symlinkJoin,
  bash,
  cabextract,
  coreutils,
  git,
  gtk3,
  libsoup_3,
  nix,
  nixfmt-rfc-style,
  pkg-config,
  procps,
  proton-ge-bin,
  python3,
  systemd,
  umu-launcher,
  vulkan-tools,
  webkitgtk_4_1,
  writeShellApplication,
  xdg-utils,
  xrandr,
  ...
}:

let
  version = "3.2.2";
  rev = "cfba49ed4f2f1e39b4eab6e33a3faa0f6873e364";

  src = fetchgit {
    url = "https://github.com/DKSus17/Suspect.git";
    tag = "v${version}";
    hash = "sha256-BHxtmBiZ6gRL0jdCNRh4nbzcqEqssJYJ00JDpbF9eO0=";
  };

  mingw = pkgsCross.mingw-msvcrt-x86_64;

  # The engine: `suspect-classic.exe`. Windows only: it is the console's
  # Direct3D 12 work on the PC's Direct3D 12.
  windowsEngine = mingw.rustPlatform.buildRustPackage {
    pname = "suspect-windows";
    inherit version src;

    cargoRoot = "engine";
    buildAndTestSubdir = "engine";
    cargoLock.lockFile = "${src}/engine/Cargo.lock";

    patches = [ ./mingw.patch ];

    cargoBuildFlags = [
      "-p"
      "suspect"
    ];

    nativeBuildInputs = [ directx-shader-compiler ];

    # D3D12MemAlloc.cpp uses C++17 (std::mutex over GCC's mcfgthread) and the
    # MinGW driver needs the C++ runtime and the threading runtime linked
    # statically, so the program depends on Windows' own DLLs only.
    CXXSTDLIB_STATIC = "1";
    RUSTFLAGS = lib.concatMapStringsSep " " (arg: "-C link-arg=${arg}") [
      "${mingw.windows.mcfgthreads}/lib/libmcfgthread.a"
      "-l:libssp.a"
      "-luuid"
      "-lntdll"
      "-lkernel32"
      "-ladvapi32"
      "-lmsvcrt"
    ];

    env = {
      DXC = "${directx-shader-compiler}/bin/dxc";
      # Which source revision the program reports (`build.rs`).
      SUSPECT_SOURCE_COMMIT = rev;
    };

    doCheck = false;

    postInstall = ''
      # Upstream's package keeps the compiled replacement shaders beside the
      # program, where the layer looks for a replacement of a title's shader.
      # The build script writes them into the engine workspace's `target/`.
      if [ -d engine/target/shader-replace ]; then
        mkdir -p "$out/bin/shader-replace"
        cp -r engine/target/shader-replace/. "$out/bin/shader-replace/"
      fi
      mv "$out/bin/victory-suspect.exe" "$out/bin/suspect-classic.exe"
    '';

    meta = {
      description = "Suspect Classic engine, built from source for Windows";
      homepage = "https://github.com/DKSus17/Suspect";
      license = lib.licenses.gpl3Plus;
      mainProgram = "suspect-classic.exe";
      platforms = [ "x86_64-windows" ];
    };
  };

  # The Linux client (`launcher-linux/`), a Tauri window. It is the program
  # upstream ships for Linux: it installs the engine from the project's
  # releases and starts it through Proton with umu-launcher.
  launcher = rustPlatform.buildRustPackage {
    pname = "suspect";
    inherit version src;

    cargoRoot = "launcher-linux/src-tauri";
    buildAndTestSubdir = "launcher-linux/src-tauri";
    cargoLock.lockFile = "${src}/launcher-linux/src-tauri/Cargo.lock";

    # The client's build script writes the icon it derives from
    # `branding/victory-suspect.ico` into `icons/`, and the unpacked source is
    # read-only.
    postPatch = ''
      chmod -R u+w .
    '';

    nativeBuildInputs = [
      pkg-config
      makeWrapper
    ];

    buildInputs = [
      gtk3
      libsoup_3
      webkitgtk_4_1
    ];

    doCheck = false;

    postInstall = ''
      mv "$out/bin/victory-suspect-launcher" "$out/bin/suspect"
    '';

    # What the client starts by name: umu-run for the engine, cabextract for
    # Microsoft's shader compiler, vulkaninfo and xrandr for the PC checks,
    # systemd-run for the run's own scope.
    postFixup = ''
      wrapProgram "$out/bin/suspect" \
        --prefix PATH : ${
          lib.makeBinPath [
            bash
            cabextract
            coreutils
            procps
            systemd
            umu-launcher
            vulkan-tools
            xdg-utils
            xrandr
          ]
        } \
        --prefix LD_LIBRARY_PATH : ${
          lib.makeLibraryPath [
            gtk3
            libsoup_3
            webkitgtk_4_1
          ]
        } \
        --prefix XDG_DATA_DIRS : "${gtk3}/share/gsettings-schemas/${gtk3.name}" \
        --set-default PROTONPATH "${proton-ge-bin.steamcompattool}"
    '';

    meta = {
      description = "Suspect launcher, the Linux client built from source";
      longDescription = ''
        The launcher of Suspect, built from source: it installs the Suspect
        Classic engine from the project's releases and starts it through
        Proton with umu-launcher. Linux support is experimental upstream.
      '';
      homepage = "https://github.com/DKSus17/Suspect";
      license = lib.licenses.gpl3Plus;
      mainProgram = "suspect";
      platforms = [ "x86_64-linux" ];
    };
  };

  desktopItem = makeDesktopItem {
    name = "suspect";
    desktopName = "Suspect";
    exec = "suspect";
    icon = "applications-games";
    categories = [
      "Game"
      "Emulator"
    ];
  };

  updateScript = writeShellApplication {
    name = "update-suspect";
    runtimeInputs = [
      git
      nix
      python3
      nixfmt-rfc-style
    ];
    text = ''
      exec ${./update.sh} "$@"
    '';
  };

  linux = symlinkJoin {
    pname = "suspect";
    inherit version;
    paths = [
      launcher
      desktopItem
    ];
    passthru = {
      inherit windowsEngine updateScript src;
      windowsBuild = windowsEngine;
    };
    meta = launcher.meta;
  };
in
if stdenv.hostPlatform.system == "x86_64-linux" then linux else windowsEngine
