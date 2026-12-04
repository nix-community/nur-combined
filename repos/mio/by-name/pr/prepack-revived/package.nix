{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchYarnDeps,
  nodejs,
  yarn,
  yarnConfigHook,
  fixup-yarn-lock,
  makeWrapper,
  writableTmpDirAsHomeHook,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "prepack-revived";
  version = "0.2.55-alpha.0-unstable-2026-12-04";

  src = fetchFromGitHub {
    owner = "jlongster";
    repo = "prepack-revived";
    rev = "81b06dbfcf17f4c8229b9b00c321ae2eb94ae875";
    hash = "sha256-HsNDhGGx7rqo0KCp8l+BIVpcDA3AerGhh0TXEvc+wrc=";
  };

  offlineCache = fetchYarnDeps {
    yarnLock = builtins.toFile "prepack-revived-yarn.lock" (
      builtins.replaceStrings
        [
          "http://registry.npmjs.org/"
          "https://codeload.github.com/bocoup/test262-stream/tar.gz/5435de672d20cd66789a5f57e5bb8bd60d001b44#1377e9a56faa1e70aaa6341e96daa8078f2244e3"
        ]
        [
          "https://registry.npmjs.org/"
          "https://codeload.github.com/bocoup/test262-stream/tar.gz/5435de672d20cd66789a5f57e5bb8bd60d001b44"
        ]
        (builtins.readFile "${finalAttrs.src}/yarn.lock")
    );
    hash = "sha256-m1LeTq3ELfHXMqziQB6ZGO/6VKAgUjMKQCbWzWe9Rfg=";
  };

  postPatch = ''
    # Normalize legacy registry URLs for offline dependency fetching.
    substituteInPlace yarn.lock \
      --replace-fail "http://registry.npmjs.org/" "https://registry.npmjs.org/" \
      --replace-fail \
        "https://codeload.github.com/bocoup/test262-stream/tar.gz/5435de672d20cd66789a5f57e5bb8bd60d001b44#1377e9a56faa1e70aaa6341e96daa8078f2244e3" \
        "https://codeload.github.com/bocoup/test262-stream/tar.gz/5435de672d20cd66789a5f57e5bb8bd60d001b44"

    # These Node-only paths are unused by Prepack's browser bundle.
    substituteInPlace webpack.config.js \
        --replace-fail '  parallelism: 1,' '  node: { fs: "empty", child_process: "empty" },
    parallelism: 1,'
  '';

  nativeBuildInputs = [
    nodejs
    yarn
    yarnConfigHook
    fixup-yarn-lock
    makeWrapper
    writableTmpDirAsHomeHook
  ];
  yarnOfflineCache = finalAttrs.offlineCache;
  dontYarnInstallDeps = true;

  env.NODE_OPTIONS = "--openssl-legacy-provider";

  buildPhase = ''
    runHook preBuild
    cp -R "${finalAttrs.offlineCache}" "$TMPDIR/yarn-offline-cache"
    chmod -R u+w "$TMPDIR/yarn-offline-cache"
    fixup-yarn-lock yarn.lock
    yarn config --offline set yarn-offline-mirror "$TMPDIR/yarn-offline-cache"
    yarn --offline --frozen-lockfile --ignore-engines install
    patchShebangs node_modules
    yarn --offline build-prepack
    NODE_OPTIONS=--openssl-legacy-provider yarn --offline webpack-cli
    yarn --offline build-scripts
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/libexec/prepack-revived" "$out/bin"
    cp -R bin lib node_modules package.json "$out/libexec/prepack-revived/"
    makeWrapper ${nodejs}/bin/node "$out/bin/prepack" \
      --add-flags "$out/libexec/prepack-revived/bin/prepack.js"
    makeWrapper ${nodejs}/bin/node "$out/bin/prepack-repl" \
      --add-flags "$out/libexec/prepack-revived/bin/prepack-repl.js"
    runHook postInstall
  '';

  # Darwin's generic fixup hook calls patchelf, which is unavailable here.
  # Build scripts and generated wrappers already use Nix store interpreters.
  dontFixup = stdenv.hostPlatform.isDarwin;

  doCheck = false;

  meta = {
    description = "Execute JavaScript bundles and serialize their state for fast restoration";
    homepage = "https://github.com/jlongster/prepack-revived";
    license = lib.licenses.bsd3;
    mainProgram = "prepack";
    platforms = lib.platforms.unix;
  };
})
