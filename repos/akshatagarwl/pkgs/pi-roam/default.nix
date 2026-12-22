/**
  Pi Roam (https://pi.dev/roam, MIT): Earendil's agentic workspace, a server on
  this machine (127.0.0.1 only) that people and agents use from a browser.

  Built from the earendil-works/pi monorepo as its own release script builds one
  (apps/roam/scripts/release-local.ts, mirrored offline in ./release.ts): the
  workspace packages from source, packed, then installed with `npm ci` from a
  lock made of the repository's. Its native parts are built here too, not taken
  from npm: this machine's pi-env daemon (Rust) and esbuild (Go). Roam deploys
  the daemons of other systems to SSH hosts; only this machine's is built.
  It has no telemetry exporter and no self-update.
*/
{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  fetchNpmDeps,
  npmHooks,
  nodejs_26,
  nodejs-slim_26,
  rustPlatform,
  aws-lc,
  esbuild,
  buildGoModule,
  makeWrapper,
  runCommand,
  git,
}: let
  version = "1.11.0";

  src = fetchFromGitHub {
    owner = "earendil-works";
    repo = "pi";
    tag = "v${version}";
    hash = "sha256-mpYCgSricM4sIPjjlb88CszuQAwZXpFoWERLAKnA3MI=";
  };

  # Roam refuses Node before 26.15.1, the fix for CVE-2026-143945 (a use-after-free in
  # V8's JSON.parse). Until nixpkgs-unstable has it, build that release of Node.
  # nodejs_26 links nodejs-slim_26 (the build) with npm, so the newer source goes on the slim one.
  nodejs =
    if lib.versionAtLeast nodejs-slim_26.version "26.15.1"
    then nodejs_26
    else
      nodejs_26.override {
        nodejs-slim = nodejs-slim_26.overrideAttrs (finalAttrs: old: {
          version = "26.15.1";
          src = fetchurl {
            url = "https://nodejs.org/dist/v${finalAttrs.version}/node-v${finalAttrs.version}.tar.xz";
            hash = "sha256-2MVkA//vtlQDNVQesDJho7sQetpvT1eYs5iQ81VW4fc=";
          };
          # 26.15.1 has nodejs/node@9f57d91e (histogram support); nixpkgs master drops it too.
          patches = lib.filter (p: !lib.hasInfix "9f57d91e42c7400cf0a5d22ea2aface1e9077531" (toString p)) old.patches;
        });
      };

  # The esbuild Roam's lock pins; nixpkgs has an older one.
  esbuild' = esbuild.override {
    buildGoModule = args:
      buildGoModule (args
        // {
          version = "0.28.2";
          src = fetchFromGitHub {
            owner = "evanw";
            repo = "esbuild";
            tag = "v0.28.2";
            hash = "sha256-I1u+9U5Oj/KzxSjCxwyitwSuDKimatkbC3R2OtaUsfM=";
          };
          vendorHash = "sha256-+BfxCyg0KkDQpHt/wycy/8CTG6YBA/VJvJFhhzUnSiQ=";
        });
  };

  # This machine's pi-env daemon: build.rs reads ../package.json, so it builds inside the monorepo.
  daemon = rustPlatform.buildRustPackage {
    pname = "pi-env-daemon";
    inherit version src;
    buildAndTestSubdir = "packages/env/daemon";
    cargoRoot = "packages/env/daemon";
    cargoHash = "sha256-Z/+OJCYr+u+qTHkauM3nm3FCvi8gWaLkRVem+0uyNeg=";
    # rustls's aws-lc-sys links nixpkgs' AWS-LC rather than building its vendored copy.
    # It wants headers and libraries in one directory; nixpkgs splits them into dev and out.
    # (its headers under include/aws-lc), so lay them out as the crate looks for them.
    env.AWS_LC_SYS_SYSTEM_DIR = runCommand "aws-lc-${aws-lc.version}-system-dir" {} ''
      mkdir $out
      ln -s ${lib.getDev aws-lc}/include/aws-lc $out/include
      ln -s ${lib.getLib aws-lc}/lib $out/lib
      ln -s ${lib.getDev aws-lc}/share $out/share
    '';
    buildInputs = [aws-lc];
    # Its tests start processes and terminals the sandbox does not allow.
    doCheck = false;
  };

  daemonSystem = "${
    if stdenv.hostPlatform.isDarwin
    then "darwin"
    else "linux"
  }-${
    if stdenv.hostPlatform.isAarch64
    then "arm64"
    else "x64"
  }";

  # The model catalog the repository pins (nix/model-catalog.json), as its own Nix package fetches it.
  modelCatalog = fetchurl {
    name = "pi-model-catalog.json";
    url = "https://pi.dev/api/models/revisions/sha256-109c544c66d7ceeec93957d423b614d61b72d4973edd8f45ca67ebeb7c090fb3?types=chat,image,classifier";
    hash = "sha256-EJxUTGbXzu7JOVfUI7YU1hty1Jc+3Y9Fymfr63wJD7M=";
  };
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "pi-roam";
    inherit version src;

    npmDeps = fetchNpmDeps {
      name = "pi-roam-${version}-npm-deps";
      inherit src;
      hash = "sha256-ehyKZrAkc15DEhNZhLSx3PkvmBmXBFTxPlAeWEX9iX8=";
    };
    npmFlags = ["--ignore-scripts"];
    npmRebuildFlags = ["--ignore-scripts"];

    nativeBuildInputs = [nodejs npmHooks.npmConfigHook makeWrapper];

    env.ESBUILD_BINARY_PATH = lib.getExe esbuild';
    # JavaScript, and Nix-built binaries already stripped.
    dontStrip = true;

    buildPhase = ''
      runHook preBuild
      node packages/ai/scripts/hydrate-model-catalog.ts ${modelCatalog}
      # `npm pack` and the release's `npm ci` write to the cache; the fetched one is read-only.
      export npm_config_cache=$TMPDIR/npm-cache
      cp -R $npmDeps $npm_config_cache
      chmod -R u+w $npm_config_cache
      node ${./release.ts} "$PWD/release"
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out/lib/pi-roam $out/bin
      cp -R release/node_modules release/package.json release/package-lock.json $out/lib/pi-roam/
      rm -rf $out/lib/pi-roam/node_modules/.bin $out/lib/pi-roam/node_modules/@esbuild

      env=$out/lib/pi-roam/node_modules/@earendil-works/pi-env
      install -Dm755 ${lib.getExe' daemon "pi-env"} $env/bin/pi-env-${daemonSystem}/pi-env

      # Node runs every process of Roam's (process.execPath); npm and git fetch plugin sources.
      makeWrapper ${lib.getExe nodejs} $out/bin/pi-roam \
        --add-flags $out/lib/pi-roam/node_modules/@earendil-works/pi-roam/dist/pi-roam.js \
        --set ESBUILD_BINARY_PATH ${lib.getExe esbuild'} \
        --suffix PATH : ${lib.makeBinPath [nodejs git]}
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      HOME=$TMPDIR $out/bin/pi-roam --version | grep -F ${version}
      runHook postInstallCheck
    '';

    passthru = {
      inherit nodejs daemon;
      esbuild = esbuild';
    };

    meta = {
      description = "Agentic workspace by Earendil: a local Pi server that people and agents use from a browser";
      homepage = "https://pi.dev/roam";
      changelog = "https://github.com/earendil-works/pi/releases/tag/v${version}";
      license = lib.licenses.mit;
      maintainers = with lib.maintainers; [akshatagarwl];
      mainProgram = "pi-roam";
      platforms = ["aarch64-darwin" "x86_64-darwin" "aarch64-linux" "x86_64-linux"];
    };
  })
