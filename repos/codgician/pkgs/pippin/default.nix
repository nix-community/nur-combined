{
  lib,
  rustPlatform,
  fetchFromGitHub,
  alsa-lib,
  clang,
  ffmpeg,
  libGL,
  libclang,
  libxkbcommon,
  makeWrapper,
  nix-update-script,
  pkg-config,
  runCommand,
  vulkan-loader,
  wayland,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "pippin";
  version = "0.2.0";

  src = fetchFromGitHub {
    owner = "jonesy827";
    repo = "pippin";
    tag = "v${finalAttrs.version}";
    hash = "sha256-rCueVvz6dCLghTMD5Ij8UyNzIiLieFrl7yf6ijpj5BA=";
  };

  cargoHash = "sha256-uvRiojH7njoLbUQA6wGWOypdMWQwB72xxnALjrMx72E=";

  strictDeps = true;

  nativeBuildInputs = [
    clang
    makeWrapper
    pkg-config
  ];

  buildInputs = [
    alsa-lib
    ffmpeg
    libxkbcommon
  ];

  LIBCLANG_PATH = "${libclang.lib}/lib";

  postInstall = ''
    install -Dm644 assets/pippin.desktop -t $out/share/applications
    install -Dm644 assets/pippin.svg -t $out/share/icons/hicolor/scalable/apps

    wrapProgram $out/bin/pippin \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          vulkan-loader
          libGL
          wayland
          libxkbcommon
        ]
      }
  '';

  doCheck = true;

  passthru = {
    updateScript = nix-update-script { };

    tests.cli-version = runCommand "pippin-cli-version" { } ''
      ${lib.getExe finalAttrs.finalPackage} --version | grep -Fx "pippin ${finalAttrs.version}"
      touch "$out"
    '';
  };

  meta = {
    description = "Native Linux client for macOS high-performance Screen Sharing";
    homepage = "https://getpippin.dev";
    changelog = "https://github.com/jonesy827/pippin/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Plus;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    maintainers = with lib.maintainers; [ codgician ];
    mainProgram = "pippin";
  };
})
