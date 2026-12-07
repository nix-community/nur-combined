{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  oniguruma,
  makeWrapper,
  addDriverRunpath,
  vulkan-loader,
  xdg-utils,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rustingstrata";
  version = "1.7.0";

  src = fetchFromGitHub {
    owner = "RustingStudio";
    repo = "RustingStrata";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7aYiFskAfsK+x22YL7czr8badoPls84YUOb96McGiig=";
  };

  cargoHash = "sha256-Dwf3QCVOVqCeHcvdtB5J+1qB3YLiqFrZH8RxMTxPWm8=";

  # .cargo/config.toml sets `target-cpu=native`, which would make the cached
  # binary depend on the CPU it was built on. Target x86-64-v3 like upstream's
  # release binaries instead; an empty RUSTFLAGS keeps the default elsewhere.
  env.RUSTFLAGS = if stdenv.hostPlatform.isx86_64 then "-C target-cpu=x86-64-v3" else "";

  postPatch = ''
    substituteInPlace src/update.rs \
      --replace-fail 'p.starts_with("/usr/") || p.starts_with("/opt/")' \
        'p.starts_with("/usr/") || p.starts_with("/opt/") || p.starts_with("/nix/store/")'
  '';

  nativeBuildInputs = [
    pkg-config
    makeWrapper
    addDriverRunpath
  ];

  buildInputs = [
    oniguruma
    vulkan-loader
  ];

  postInstall = ''
    wrapProgram $out/bin/rustingstrata \
      --prefix PATH : ${lib.makeBinPath [ xdg-utils ]} \
      --suffix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [ vulkan-loader ]
      }:${addDriverRunpath.driverLink}/lib
  '';

  # Upstream CI only builds; the test suite includes GPU tests that need a
  # model and a working backend.
  doCheck = false;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Pure-Rust GGUF inference engine for MoE models that do not fit in VRAM";
    longDescription = ''
      RustingStrata is a pure-Rust inference engine for GGUF models built for
      MoE models that do not fit in VRAM. Experts that do not fit in VRAM run
      on the CPU at the same time as the GPU work. It runs on CUDA and Vulkan
      with no C++ build step and no ggml, and it has a chat page and an
      OpenAI-compatible server.
    '';
    homepage = "https://github.com/RustingStudio/RustingStrata";
    changelog = "https://github.com/RustingStudio/RustingStrata/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.unfree;
    mainProgram = "rustingstrata";
    maintainers = with lib.maintainers; [ ataraxiasjel ];
    platforms = lib.platforms.linux;
  };
})
