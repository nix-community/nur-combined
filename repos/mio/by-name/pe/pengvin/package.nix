{
  lib,
  fetchgit,
  rustPlatform,
  rustc,
  cargo,
  writeShellApplication,
  git,
  nix,
  python3,
  nixfmt-rfc-style,
  pkgs,
}:

let
  version = "0.3.4-unstable-2027-01-02";
  commit = "149cd17dafac8f2fd6c04a66b6559f3195464c99";

  src = fetchgit {
    url = "https://oak.radicle.garden/rad:z2K8fticzSEZb5PF9YDFk2GHY3V3b.git";
    rev = commit;
    hash = "sha256-dfKYiPJMku8CciKtWj360CIMrG7BUVJ5wSTb6tOUlhA=";
  };

  cargoDeps = rustPlatform.importCargoLock {
    lockFile = "${src}/Cargo.lock";
  };

  # The runtime builds `pengvin setup` starts read `/etc/pengvin/cargo.toml`
  # from the toolchain root to use the vendored crates offline.
  experimentRust = pkgs.symlinkJoin {
    name = "pengvin-rust";
    paths = [
      rustc
      cargo
    ];
    postBuild = ''
      mkdir -p $out/etc/pengvin
      substitute ${cargoDeps}/.cargo/config.toml $out/etc/pengvin/cargo.toml \
        --replace-fail '"cargo-vendor-dir"' '"${cargoDeps}"'
    '';
  };

  # What `pengvin setup` builds patched RADV against (apps/pengvin/src/setup/mesa.rs).
  # libxrender is here for its header: Xrandr.h includes it and xrandr.pc does not name it.
  mesaLibs = with pkgs; [
    expat
    libdrm
    libx11
    libxau
    libxcb
    libxdmcp
    libxext
    libxrandr
    libxrender
    libxshmfence
    systemd
    wayland
    wayland-protocols
    wayland-scanner
    xorgproto
    zlib
    zstd
  ];

  # What `pengvin setup` builds AMD Ray Regeneration's denoiser against (apps/pengvin/src/setup/rr.rs).
  rrLibs = with pkgs; [
    vulkan-headers
    vulkan-loader
  ];

  # Also covers what `pengvin setup dlssnr` needs: NumPy for the models, and the
  # Python modules the Mesa build imports when `pengvin setup` runs it.
  pythonWithNumpy = pkgs.python3.withPackages (
    ps: with ps; [
      numpy
      meson
      mako
      pyyaml
      packaging
    ]
  );

  # What `pengvin setup` and `pengvin run` start by name.
  runtimeTools = with pkgs; [
    experimentRust
    _7zz
    bash
    binutils
    bison
    bubblewrap
    cmake
    coreutils
    curl
    flex
    gcc
    git
    glslang
    gnumake
    gnutar
    gzip
    ninja
    patch
    pkg-config
    systemd
    unzip
    wayland-scanner
  ];

  # What is opened by name at run time: the Vulkan loader, the window system and the audio sinks.
  runLibs = with pkgs; [
    alsa-lib
    dbus
    fontconfig
    libglvnd
    libpulseaudio
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    pipewire
    vulkan-loader
    wayland
  ];

  # A RADV built by `pengvin setup` gets this runpath, so it loads without LD_LIBRARY_PATH.
  mesaRunpath = "-Wl,-rpath,${lib.makeLibraryPath mesaLibs}";

  pkgConfigPath =
    lib.concatMapStringsSep ":" (dir: lib.makeSearchPathOutput "dev" dir (mesaLibs ++ rrLibs))
      [
        "lib/pkgconfig"
        "share/pkgconfig"
      ];
in
rustPlatform.buildRustPackage {
  pname = "pengvin";
  inherit version src cargoDeps;

  cargoBuildFlags = [
    "-p"
    "pengvin"
    "--no-default-features"
    "--features"
    "launcher"
  ];
  doCheck = false;

  # nixpkgs' cargo setup hook asks aws-lc-sys to use a system AWS-LC, which
  # this package does not provide; build the bundled copy instead.
  dontCargoUseSystemLibs = true;

  # .cargo/config.toml asks for target-cpu=native, which would tie the package to the
  # machine that built it. The released package uses x86-64-v3.
  postPatch = ''
    substituteInPlace .cargo/config.toml \
      --replace-fail 'target-cpu=native' 'target-cpu=x86-64-v3'
  '';
  env.RUSTFLAGS = "-C target-cpu=x86-64-v3";

  buildInputs = with pkgs; [
    sqlite
    zstd
  ];

  nativeBuildInputs = with pkgs; [
    git
    glslang
    makeWrapper
    pkg-config
  ];

  postInstall = ''
    wrapProgram $out/bin/pengvin \
      --prefix PATH : ${pythonWithNumpy}/bin \
      --suffix PATH : ${lib.makeBinPath runtimeTools} \
      --suffix PKG_CONFIG_PATH : ${pkgConfigPath} \
      --suffix CPATH : ${lib.makeSearchPathOutput "dev" "include" (mesaLibs ++ rrLibs)} \
      --suffix LIBRARY_PATH : ${lib.makeLibraryPath (mesaLibs ++ rrLibs)} \
      --suffix CMAKE_PREFIX_PATH : ${lib.concatMapStringsSep ":" toString rrLibs} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runLibs} \
      --prefix LDFLAGS " " "${mesaRunpath}"
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-pengvin";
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

  meta = {
    description = "PengVIn: run the title on Linux over patched RADV";
    homepage = "https://radicle.network/nodes/oak.radicle.garden/rad%3Az2K8fticzSEZb5PF9YDFk2GHY3V3b";
    license = lib.licenses.gpl3Plus;
    mainProgram = "pengvin";
    platforms = [ "x86_64-linux" ];
  };
}
