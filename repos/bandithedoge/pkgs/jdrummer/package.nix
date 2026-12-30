{
  fetchFromGitHub,
  lib,
  stdenv,
  nix-update-script,

  juce,
  juceCmakeHook,
  libxcb,
}:
stdenv.mkDerivation {
  pname = "jdrummer";
  version = "Windows-unstable-2026-12-28";
  src = fetchFromGitHub {
    owner = "jmantra";
    repo = "jdrummer";
    rev = "d445f57c59e6a962492f5e0068c37f6339b21d9e";
    hash = "sha256-YekR6vl+b0zkXRKwQIITlPAbwgaMYJxWbmQTqtACzsY=";
  };

  nativeBuildInputs = [
    juceCmakeHook
  ];

  buildInputs = [
    libxcb
  ];

  cmakeFlags = [
    "-DCPM_JUCE_SOURCE=${juce.src}"
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };

  meta = {
    description = "Open source drum plugin that acts as an alternative to EZDrummer3";
    homepage = "https://github.com/jmantra/jdrummer";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "jdrummer";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
}
