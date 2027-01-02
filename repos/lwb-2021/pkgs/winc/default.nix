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

  postInstall = ''
    install -Dm755 $out/bin/winc-server \
      $out/lib/winc/winc-server-Linux-${stdenv.hostPlatform.parsed.cpu.name}
    rm $out/bin/winc-server

    install -Dm644 release/linux/winc.desktop \
      $out/share/applications/winc.desktop
    install -Dm644 release/linux/winc-url-handler.desktop \ 
      $out/share/applications/winc-url-handler.desktop

    install -Dm644 release/linux/winc.xml \
      $out/share/mime/packages/winc.xml
    install -Dm644 crates/winc-app/assets/icon.svg \
      $out/share/icons/hicolor/scalable/apps/winc.svg
    install -Dm644 crates/winc-app/assets/file-icons/project.svg \
      $out/share/icons/hicolor/scalable/mimetypes/application-x-winc-project.svg
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "A desktop editor built with Rust and CPUI, our own UI toolkit. It starts in about a tenth of a second, stays light with large files open, and responds to every keystroke and scroll at once";
    homepage = "https://github.com/DEEIX-AI/Winc";
    license = lib.licenses.gpl3Only;
    mainProgram = "winc";
  };
})
