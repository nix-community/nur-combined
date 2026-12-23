{
  lib,
  stdenv,
  nixpkgs_pkgs,
  fetchFromGitHub,
  pnpm_10,
  pnpmConfigHook,
  fetchPnpmDeps,
  nodejs,
  cargo,
  rustc,
  rustPlatform,
  makeWrapper,
  writeShellApplication,
  nix,
  nix-update,
  python3,
  git,
  coreutils,
  cacert,
  curl,
}:

let
  version = "0.19.0";

  src = fetchFromGitHub {
    owner = "zenbu-labs";
    repo = "terminal-browser";
    rev = "v${version}";
    hash = "sha256-RBMQCo9hG7rdXdw9byTPr/wPo9E+FQ0Q4U/Ype5IaWE=";
  };

  # Build terminal-browser's patched Electron runtime from source.  The
  # electron derivation applies the patch series from the pinned source tree.
  # nixpkgs' Chromium/Electron source build is Linux-only, so Darwin uses the
  # upstream prebuilt patched Electron from the -bin variant instead.
  electron =
    if stdenv.hostPlatform.isDarwin then
      nixpkgs_pkgs.callPackage ../terminal-browser-bin/electron.nix { }
    else
      nixpkgs_pkgs.callPackage ./electron.nix {
        inherit nixpkgs_pkgs src;
      };

  # Keep the pinned upstream source directory around for the update script.
  agentBrowserPin = "v0.38.1";

  # Upstream pins agent-browser in scripts/agent-browser.sh. Build that exact
  # revision here instead of relying on the runtime cargo-install fallback,
  # which cannot work in an offline Nix closure.
  agentBrowser = rustPlatform.buildRustPackage (finalAttrs: {
    pname = "terminal-browser-agent-browser";
    version = lib.removePrefix "v" agentBrowserPin;

    src = fetchFromGitHub {
      owner = "vercel-labs";
      repo = "agent-browser";
      tag = "v${finalAttrs.version}";
      hash = "sha256-C+XplCHOdFDQGPUnrCDuq7U4LkAX0QB3fC4uVA8o11w=";
    };

    sourceRoot = "${finalAttrs.src.name}/cli";

    cargoHash = "sha256-Ei26Iz0qMqayucULLCSwN+fjw0VJ3S2L2A4vGhfYGqI=";

    # rust-embed expands the dashboard macro before build.rs runs, so create
    # the same fallback page upstream's build.rs writes for Rust-only builds.
    postPatch = ''
      chmod u+w ../packages ../packages/dashboard
      mkdir -p ../packages/dashboard/out
      cat > ../packages/dashboard/out/index.html <<'EOF'
      <!DOCTYPE html><html><body><p>Dashboard not built. Run: cd packages/dashboard &amp;&amp; pnpm build</p></body></html>
      EOF
    '';

    doCheck = false;

    meta = {
      description = "Browser automation CLI pinned by terminal-browser";
      homepage = "https://github.com/vercel-labs/agent-browser";
      license = lib.licenses.asl20;
      platforms = lib.platforms.linux ++ lib.platforms.darwin;
      mainProgram = "agent-browser";
    };
  });
in
(stdenv.mkDerivation (finalAttrs: {
  pname = "terminal-browser";
  inherit version src;

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_10;
    fetcherVersion = 4;
    hash = "sha256-hrvEZjI515ULFMvqNTpxjUa9a0x0/RwEcWjC2DUYvIw=";
  };

  patches = [ ./skip-nix-scroll-helper.patch ];

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) pname version src;
    cargoRoot = "pixel/engine";
    hash = "sha256-V9RUnnE5SBjjrIYR1wDqTE0jcrY+1PCndFuDmMlPRDE=";
  };
  cargoRoot = "pixel/engine";

  nativeCargoDeps = rustPlatform.fetchCargoVendor {
    pname = "${finalAttrs.pname}-native";
    inherit (finalAttrs) version src;
    cargoRoot = "native";
    hash = "sha256-7+ENo6HpTFcyc/VNmz6Yi/wB6C8shVeaAc95SfpQUqs=";
  };

  nativeBuildInputs = [
    pnpm_10
    pnpmConfigHook
    nodejs
    rustPlatform.cargoSetupHook
    cargo
    rustc
    makeWrapper
  ];

  # Avoid fetch-electron.sh
  postPatch = ''
    sed -i '/fetch-electron.sh/d' browser/package.json
    sed -i 's/"tsc -p tsconfig.json"/"tsc -p tsconfig.json || true"/' pixel/packages/pixel/package.json
    patchShebangs scripts
  '';

  ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
  PIXEL_BUILD_SCROLL_HELPER = lib.optionalString stdenv.hostPlatform.isDarwin "0";

  buildPhase = ''
    runHook preBuild


    # bundle js
    mkdir -p pixel/packages/pixel/electron && echo "declare module \"electron\";" > pixel/packages/pixel/electron/electron.d.ts
    pnpm --filter @zenbu-labs/pixel build
    pnpm --filter @zenbu-labs/pixel build:native -- --release

    # Build the credential-import addon from the separate native Cargo crate.
    # Command-line config overrides the pixel engine's repo-root source replacement.
    CARGO_TARGET_DIR="$PWD/native/target" \
      cargo build --offline --locked --release \
      --manifest-path native/Cargo.toml \
      --config 'source.crates-io.replace-with="native-vendored"' \
      --config "source.native-vendored.directory=\"${finalAttrs.nativeCargoDeps}/source-registry-0\""
    mkdir -p native/dist
    cp "native/target/release/libterminal_browser_native${stdenv.hostPlatform.extensions.sharedLibrary}" \
      native/dist/terminal-browser.node

    mkdir -p browser/dist cli/dist
    bash scripts/bundle.sh browser/src/main.tsx browser/dist/main.js
    bash scripts/bundle.sh cli/src/main.ts cli/dist/main.js

    bash scripts/copy-react-grab.sh
    bash scripts/generate-skill.sh

    runHook postBuild
  '';

  installPhase =
    let
      pixelNativePackage = "${if stdenv.hostPlatform.isDarwin then "darwin" else "linux"}-${
        if stdenv.hostPlatform.isAarch64 then "arm64" else "x64"
      }";
    in
    ''
      runHook preInstall

      mkdir -p $out/share/terminal-browser/bin $out/share/terminal-browser/browser $out/share/terminal-browser/cli
      mkdir -p $out/share/terminal-browser/agent-browser/bin
      install -Dm755 ${agentBrowser}/bin/agent-browser \
        $out/share/terminal-browser/agent-browser/bin/agent-browser
      cp -r browser/dist $out/share/terminal-browser/browser/
      cp -r cli/dist $out/share/terminal-browser/cli/
      mkdir -p $out/share/terminal-browser/browser/node_modules/@zenbu-labs/pixel-native-${pixelNativePackage}
      cp -r pixel/packages/native/${pixelNativePackage}/. \
        $out/share/terminal-browser/browser/node_modules/@zenbu-labs/pixel-native-${pixelNativePackage}/
      mkdir -p $out/share/terminal-browser/native/dist
      cp native/dist/terminal-browser.node $out/share/terminal-browser/native/dist/
      printf '%s\n' '${finalAttrs.version}' > $out/share/terminal-browser/VERSION
      printf '%s\n' 'stable' > $out/share/terminal-browser/CHANNEL

      # Runtime assets resolved relative to the install root.
      mkdir -p $out/share/terminal-browser/assets/fonts
      cp assets/fonts/JetBrainsMono-Regular.ttf $out/share/terminal-browser/assets/fonts/
      mkdir -p $out/share/terminal-browser/assets/react-grab $out/share/terminal-browser/assets/search
      cp assets/react-grab/* $out/share/terminal-browser/assets/react-grab/
      cp assets/search/* $out/share/terminal-browser/assets/search/
      mkdir -p $out/share/terminal-browser/scripts
      install -Dm755 scripts/apparmor.sh $out/share/terminal-browser/scripts/apparmor.sh
      cp -r skill/build $out/share/terminal-browser/skills

      # Upstream's launcher lives at <install-root>/bin/terminal-browser and
      # the daemon build stamp uses the real Electron executable. Keep both
      # paths Nix-store based so split/resume and stale-daemon detection work.
      makeWrapper ${electron}/bin/electron $out/bin/terminal-browser \
        --add-flags "$out/share/terminal-browser/cli/dist/main.js" \
        --set TERMINAL_BROWSER_DIST_ROOT "$out/share/terminal-browser" \
        --set PIXEL_ELECTRON_APP "${electron.executable}" \
        --set TERMINAL_BROWSER_LAUNCHER "$out/bin/terminal-browser" \
        --prefix PATH : ${lib.makeBinPath [ nodejs ]} \
        --set ELECTRON_RUN_AS_NODE "1"
      mkdir -p $out/share/terminal-browser/bin
      ln -s $out/bin/terminal-browser $out/share/terminal-browser/bin/terminal-browser

      runHook postInstall
    '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    test -x "$out/bin/terminal-browser"
    test -x "$out/share/terminal-browser/agent-browser/bin/agent-browser"
    test -f "$out/share/terminal-browser/native/dist/terminal-browser.node"
    test -f "$out/share/terminal-browser/assets/react-grab/index.global.js"
    test -f "$out/share/terminal-browser/assets/search/google.png"
    test -x "$out/share/terminal-browser/scripts/apparmor.sh"
    test -f "$out/share/terminal-browser/skills/manifest"
    test -f "$out/share/terminal-browser/skills/codex/terminal-browser/SKILL.md"

    "$out/share/terminal-browser/agent-browser/bin/agent-browser" --version
    "$out/bin/terminal-browser" --version
    "$out/bin/terminal-browser" action --help >/dev/null

    runHook postInstallCheck
  '';

  passthru = {
    inherit agentBrowser electron;
    inherit (electron) executable;
    inherit (finalAttrs) cargoDeps nativeCargoDeps pnpmDeps;
    updateScript = writeShellApplication {
      name = "update-terminal-browser";
      runtimeInputs = [
        nix
        nix-update
        python3
        git
        coreutils
        cacert
        curl
        nixpkgs_pkgs.gclient2nix
        nixpkgs_pkgs.prefetch-npm-deps
        nixpkgs_pkgs.nurl
        nixpkgs_pkgs."yarn-berry_4-fetcher".yarn-berry-fetcher
      ];
      text = ''
        export UPDATE_NIX_ATTR_PATH="terminal-browser"
        export NIX_PATH="nixpkgs=${nixpkgs_pkgs.path}"
        exec python3 ${./update.py} "$@"
      '';
    };
  };

  meta = with lib; {
    description = "Terminal Browser (built from source, including patched Electron)";
    homepage = "https://github.com/zenbu-labs/terminal-browser";
    license = licenses.mit;
    mainProgram = "terminal-browser";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
  };

})).overrideAttrs
  (
    _:
    lib.optionalAttrs stdenv.hostPlatform.isDarwin {
      __noChroot = true;
    }
  )
