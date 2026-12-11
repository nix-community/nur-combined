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
  version = "0.3.25-unstable-2026-12-10";
  src = fetchFromGitHub {
    owner = "magnitudedev";
    repo = "magnitude";
    rev = "d732395002ec400fcaace34d5ada23d726f6d81a";
    hash = "sha256-ly21nYvwkEAKHJRWzfZc1usiV/wErGqZpAT/WvVAkU4=";
  };

  deps = stdenvNoCC.mkDerivation {
    pname = "magnitude-bun-deps";
    inherit version src;
    nativeBuildInputs = [ bun ];
    outputHashMode = "recursive";
    outputHashAlgo = "sha256";
    outputHash = "sha256-rmue5USQuPSQY8NpkL5H9etkX8+4dmLAvhH6WjyEqVw=";
    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;
    installPhase = ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME" "$out"
      bun install --frozen-lockfile --ignore-scripts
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
    "$out/bin/magnitude" --version | grep -Fx "0.3.25"
  '';
  passthru = {
    inherit deps;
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
