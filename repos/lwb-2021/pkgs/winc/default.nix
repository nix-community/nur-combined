{
  lib,
  rustPlatform,
  fetchFromGitHub,

  pkg-config,
  fontconfig,
  libxkbcommon,
  stdenv,
  wayland,

  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "winc";
  version = "0.4.408";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "DEEIX-AI";
    repo = "Winc";
    tag = "v${finalAttrs.version}";
    hash = "sha256-hjwnzUd7W+3BEI+TH2mfymfttI2m/eD+6zZKjN/ECbg=";
  };

  cargoHash = "sha256-QdjK+43dMwcCvx/BBgHlYa9xdMlm0obG6s4Tgae84wY=";

  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [
  ];

  runtimeInputs = lib.optionals stdenv.hostPlatform.isLinux [
    wayland
    fontconfig
    libxkbcommon
  ];

  postFixup = lib.optional (finalAttrs.runtimeInputs != [ ]) ''
    for executable in $(find $out/bin -type f -executable); do
        patchelf --add-rpath ${lib.makeLibraryPath finalAttrs.runtimeInputs} $executable
    done
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "A desktop editor built with Rust and CPUI, our own UI toolkit. It starts in about a tenth of a second, stays light with large files open, and responds to every keystroke and scroll at once";
    homepage = "https://github.com/DEEIX-AI/Winc";
    license = lib.licenses.gpl3Only;
    mainProgram = "winc";
  };
})
