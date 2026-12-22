{
  lib,
  buildNpmPackage,
  nodejs,
  python3,
  libuv,
  stdenv,
  makeWrapper,
  autoPatchelfHook,
}:
let
  manifest = builtins.fromJSON (builtins.readFile ./package.json);
in
buildNpmPackage {
  pname = "paseo";
  version = manifest.dependencies."@getpaseo/cli";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./package.json
      ./package-lock.json
    ];
  };

  inherit nodejs;
  npmDepsHash = "sha256-2dujMUZmnt/EskceYjrmyTyo11eukobnWY+rH4e0jxw=";
  npmInstallFlags = [ "--omit=dev" ];
  npmRebuildFlags = [ "--ignore-scripts" ];
  dontNpmBuild = true;

  nativeBuildInputs = [
    python3
    makeWrapper
    autoPatchelfHook
  ];
  buildInputs = [
    libuv
    stdenv.cc.cc.lib
  ];

  buildPhase = ''
    runHook preBuild
    # Published JS and Web UI are ready to use. Only a missing native prebuild
    # may fall back to compilation; Paseo itself is never rebuilt here.
    if [ ! -f node_modules/node-pty/prebuilds/linux-x64/pty.node ]; then
      npm --ignore-scripts=false rebuild node-pty
    fi
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/paseo $out/bin
    cp -r node_modules package.json $out/lib/paseo/

    # Prune type/debug/test artifacts and non-linux-x64 prebuilds from $out,
    # keeping @getpaseo/server's runtime builtin-plugins (.ts/.d.ts) and skills intact.
    nm="$out/lib/paseo/node_modules"
    find "$nm" -type f -name '*.map' -delete
    find "$nm" \
      -path "$nm/@getpaseo/server/dist/server/builtin-plugins" -prune -o \
      -type f \( -name '*.d.ts' -o -name '*.d.mts' -o -name '*.d.cts' \) \
      -exec rm -f {} +
    find "$nm" \
      -path "$nm/@getpaseo" -prune -o \
      -type f -name '*.ts' \
      -exec rm -f {} +
    if [ -d "$nm/node-pty/prebuilds" ]; then
      find "$nm/node-pty/prebuilds" -mindepth 1 -maxdepth 1 ! -name 'linux-x64' -exec rm -rf {} +
    fi
    rm -f "$nm/@msgpackr-extract/msgpackr-extract-linux-x64"/*.musl.node
    if [ -d "$nm/typescript/lib" ]; then
      find "$nm/typescript/lib" -mindepth 1 -maxdepth 1 ! -name 'typescript.js' -exec rm -rf {} +
    fi
    rm -rf "$nm/typescript/bin" "$nm/.bin/tsc" "$nm/.bin/tsserver"
    find "$nm" -maxdepth 3 \
      \( -path "$nm/@getpaseo" -o -path "$nm/*/dist" -o -path "$nm/@*/*/dist" \) -prune -o \
      -type d \( -name test -o -name tests -o -name __tests__ -o -name docs -o -name ai-docs -o -name example -o -name examples \) \
      -prune -exec rm -rf {} +

    patchShebangs --build $out/lib/paseo
    makeWrapper ${nodejs}/bin/node $out/bin/paseo \
      --add-flags "$out/lib/paseo/node_modules/@getpaseo/cli/bin/paseo" \
      --set NODE_PATH "$out/lib/paseo/node_modules"
    makeWrapper ${nodejs}/bin/node $out/bin/paseo-server \
      --add-flags "$out/lib/paseo/node_modules/@getpaseo/server/dist/scripts/supervisor-entrypoint.js" \
      --set PASEO_NODE_ENV production
    runHook postInstall
  '';

  meta = {
    description = "Paseo CLI and daemon from the official npm release";
    homepage = "https://paseo.sh";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "paseo";
    platforms = [ "x86_64-linux" ];
  };
}
