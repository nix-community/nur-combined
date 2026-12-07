{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  gettext,
  fcitx5,
  qt6,
  systemdLibs,
  curl,
  libarchive,
  libpulseaudio,
  openssl,
  libevdev,
  python3,
  libopus,
  versionCheckHook,
}:

stdenv.mkDerivation (finalAttrs: {
  __structuredAttrs = true;

  pname = "fcitx5-vinput-lite";
  version = "2.5.0";

  src = fetchFromGitHub {
    owner = "fcitx5-vinput";
    repo = "fcitx5-vinput";
    tag = "v${finalAttrs.version}";
    hash = "sha256-T1DI9WXTWJ8pNbCa1JHbLyvbpt4oqaGtDb48cBsq89U=";
  };

  strictDeps = true;
  nativeBuildInputs = [
    cmake
    pkg-config
    gettext
    fcitx5
    qt6.qttools
    qt6.wrapQtAppsHook
  ];
  buildInputs = [
    fcitx5
    systemdLibs
    curl
    libarchive
    libpulseaudio
    qt6.qtbase
  ];

  cmakeFlags = [
    # Keep sherpa-onnx and ONNX Runtime out of the build dependencies.
    "-DVINPUT_ENABLE_LOCAL_ASR=OFF"
    "-DVINPUT_RUNTIME_MODE=system"
    "-DBUILD_TESTING=ON"
    "-DCMAKE_BUILD_TYPE=Release"
  ];

  doCheck = true;
  nativeCheckInputs = [ python3 ];

  qtWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [ python3 ])
    "--prefix"
    "LD_LIBRARY_PATH"
    ":"
    (lib.makeLibraryPath [
      libevdev
      libopus
      openssl
      systemdLibs
    ])
    "--set-default"
    "VINPUT_ASR_LIBOPUS_PATH"
    "${lib.getLib libopus}/lib/libopus.so.0"
    "--set-default"
    "VINPUT_TRIGGER_LIBUDEV_PATH"
    "${lib.getLib systemdLibs}/lib/libudev.so.1"
    "--set-default"
    "VINPUT_TRIGGER_LIBEVDEV_PATH"
    "${lib.getLib libevdev}/lib/libevdev.so.2"
  ];

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  meta = {
    description = "Voice input for Fcitx5 with cloud ASR and LLM rewriting";
    homepage = "https://github.com/fcitx5-vinput/fcitx5-vinput";
    changelog = "https://github.com/fcitx5-vinput/fcitx5-vinput/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ merrkry ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "vinput";
  };
})
