{ python3, stdenvNoCC }:

stdenvNoCC.mkDerivation {
  name = "leigod-supervise";
  src = ./supervise.py;
  dontUnpack = true;
  strictDeps = true;
  buildInputs = [ python3 ];

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/leigod-supervise"
    runHook postInstall
  '';
}
