{
  buildNpmPackage,
  fetchNpmDeps,
  lib,
  nix-update-script,

  cargo,
  emscripten,
  pkg-config,
  rustPlatform,
  tree-sitter,
}:
let
  bindingRoot = "lib/binding_web";
in
buildNpmPackage (finalAttrs: {
  pname = "web-tree-sitter";
  inherit (tree-sitter) version src;

  nativeBuildInputs = [
    cargo
    emscripten
    pkg-config
    rustPlatform.cargoSetupHook
  ];

  npmDeps = fetchNpmDeps {
    inherit (finalAttrs) src;
    sourceRoot = "source/${bindingRoot}";
    hash = "sha256-j14CATNXIzmUYZL9HbgHGRKqRyuwQM3CdvwUWMyLaNY=";
  };

  npmPackFlags = [ "--ignore-scripts" ];

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) src;
    hash = "sha256-GbW/qFq8X0UNi9LIepTIAKSAqCXM/gdy6XV6s5YO8r0=";
  };

  postPatch = ''
    ln -s ${bindingRoot}/{package,package-lock}.json .
  '';

  buildPhase = ''
    runHook preBuild

    cd ${bindingRoot}
    npm run build

    runHook postBuild
  '';

  preInstall = ''
    mv ../../node_modules .
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--no-src"
      "--version=skip"
    ];
  };

  meta = {
    inherit (tree-sitter.meta) homepage license platforms;
    description = "WebAssembly bindings to the Tree-sitter parsing library";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
