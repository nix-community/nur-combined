{
  lib,
  stdenvNoCC,
  bun,
  fetchFromGitHub,
  gcc,
  git,
  nix,
  python3,
  writeShellApplication,
}:

let
  version = "0.3.26-unstable-2026-12-11";
  upstreamVersion = "0.3.26";
  src = fetchFromGitHub {
    owner = "magnitudedev";
    repo = "magnitude";
    rev = "4df9fb680431bff13e954a5ccfa5dddc2f5b8a7c";
    hash = "sha256-ROUmR2Ap8isc6lQGokMImKsxTtVHFsfg8oU6jOkdueE=";
  };

  deps = stdenvNoCC.mkDerivation {
    pname = "magnitude-bun-deps";
    inherit version src;
    nativeBuildInputs = [ bun ];
    outputHashMode = "recursive";
    outputHashAlgo = "sha256";
    outputHash = "sha256-inc41lO4V+iAML22gTDEp8FTohpBseVAQ3/VuVLTdeY=";
    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;
    installPhase = ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME" "$out"
      bun install --frozen-lockfile --ignore-scripts --os='*' --cpu='*'
      cp -a node_modules/. "$out/"
    '';
  };
in
stdenvNoCC.mkDerivation {
  pname = "magnitude";
  inherit version src;
  nativeBuildInputs = [
    bun
    gcc
  ];
  dontConfigure = true;
  buildPhase = ''
    runHook preBuild
    cp -a ${deps} node_modules
    export MAGNITUDE_NODE_HEADERS="$PWD/node_modules/node-api-headers/include"
    bun run packages/version/scripts/generate-version.ts
    bun run packages/daemon-management/scripts/build-native.ts
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/magnitude" "$out/bin"
    cp -a . "$out/share/magnitude/"
    cat > "$out/bin/magnitude" <<'EOF'
    #!/bin/sh
    exec ${bun}/bin/bun run "${placeholder "out"}/share/magnitude/cli/src/index.ts" "$@"
    EOF
    chmod +x "$out/bin/magnitude"
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    "$out/bin/magnitude" --version | grep -Fx "0.3.26"
  '';
  passthru = {
    inherit deps src upstreamVersion;
    updateScript = writeShellApplication {
      name = "update-magnitude";
      runtimeInputs = [
        git
        nix
        python3
      ];
      text = ''
        exec python ${./update.py} "$@"
      '';
    };
  };
  meta = {
    description = "Open source AI coding agent CLI";
    homepage = "https://github.com/magnitudedev/magnitude";
    license = lib.licenses.asl20;
    mainProgram = "magnitude";
    platforms = [ "x86_64-linux" ];
  };
}
