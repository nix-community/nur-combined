{
  lib,
  stdenvNoCC,
  python3,
}:

stdenvNoCC.mkDerivation {
  name = "leigod-host";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./console.py
      ./pin-vcpus.py
    ];
  };
  strictDeps = true;
  buildInputs = [ python3 ];

  installPhase = ''
    runHook preInstall
    install -Dm755 console.py "$out/bin/leigod-console"
    install -Dm755 pin-vcpus.py "$out/libexec/leigod-pin-vcpus"
    runHook postInstall
  '';

  meta = {
    description = "Serial console and QEMU vCPU affinity tools for the Leigod microVM";
    mainProgram = "leigod-console";
    platforms = lib.platforms.linux;
  };
}
