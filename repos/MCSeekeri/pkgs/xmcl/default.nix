{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  fetchPnpmDeps,
  fetchurl,
  pnpmConfigHook,
  nodejs_22,
  pnpm_12,
  cmake,
  pkg-config,
  darwin,
  python3,
  electron_43,
  nix-update-script,
  symlinkJoin,
  commandLineArgs ? [ ],
}:
let
  pname = "xmcl";

  common = callPackage ./common.nix { electron = electron_43; };
  inherit (common)
    version
    srcArgs
    desktopItem
    mkLauncher
    installIcons
    meta
    ;

  src = fetchFromGitHub (
    srcArgs // { hash = "sha256-+kcNxizrKF3+hvz+8lkD1qZ4aFlAwUCZ7QAWe1ug9mQ="; }
  );

  sandboxVersion = "v0.2.0";
  sandboxAsset =
    if stdenv.hostPlatform.isDarwin then
      if stdenv.hostPlatform.isAarch64 then
        {
          name = "index.darwin-arm64.node";
          hash = "sha256-7OIGN3z7+R1hIdtcuZZEs4MCsc5Vsyi0O/bO51/B/KI=";
        }
      else
        {
          name = "index.darwin-x64.node";
          hash = "sha256-e8ZxucnUsiu4Q/4AHxLmw4NK62lp5rkv3o/SYaHrS6E=";
        }
    else if stdenv.hostPlatform.isAarch64 then
      {
        name = "index.linux-arm64-gnu.node";
        hash = "sha256-8QLeZEhFcQDMcoNUmxi2C5I1v6vLXWqV+GN/2VxrUvQ=";
      }
    else
      {
        name = "index.linux-x64-gnu.node";
        hash = "sha256-+bnneTXh6thFWzTSJaJ/sM/8f/uX7pDv2mi2pk9az6c=";
      };

  sandboxBinary = fetchurl {
    url = "https://github.com/Voxelum/xmcl-sandbox-napi/releases/download/${sandboxVersion}/${sandboxAsset.name}";
    inherit (sandboxAsset) hash;
  };

  sandboxCacheKey = "${sandboxVersion}-${stdenv.hostPlatform.node.platform}-${stdenv.hostPlatform.node.arch}";

  pnpmDeps = fetchPnpmDeps {
    inherit pname version src;
    pnpm = pnpm_12;
    fetcherVersion = 5;
    hash = "sha256-kUkf6yqWYrMwrNuloxlQ+4wgrvI+EbkSWJ0YSzJhUqc=";
  };

  patches = [
    ./patches/0001-build-use-nix-electron.patch
    ./patches/0002-esbuild-node-plugin-stub.patch
  ];

  resources = stdenv.mkDerivation {
    pname = "xmcl-resources";
    inherit
      version
      src
      pnpmDeps
      patches
      ;

    nativeBuildInputs = [
      cmake
      nodejs_22
      pkg-config
      pnpm_12
      pnpmConfigHook
      python3
    ]
    ++ lib.optionals stdenv.hostPlatform.isDarwin [ darwin.autoSignDarwinBinariesHook ];

    buildInputs =
      electron_43.buildInputs ++ lib.optionals stdenv.hostPlatform.isLinux common.runtimeLibs;

    dontUseCmakeConfigure = true;

    env = {
      ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
      PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "1";
      COREPACK_ENABLE_STRICT = "0";
      CURSEFORGE_API_KEY = ""; # 回头再修好这个
      npm_config_build_from_source = "true";
      npm_config_nodedir = "${electron_43.headers}";
      NODE_ENV = "production";
    };

    postPatch = ''
      substituteInPlace xmcl-electron-app/main/pluginAutoUpdate.ts \
        --replace-fail "  if (process.env.XMCL_E2E) {" \
                       "  if (process.env.XMCL_E2E || process.env.XMCL_DISABLE_AUTO_UPDATE) {"
    '';

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      export PATH="$PWD/node_modules/.bin:$PATH"

      printf 'CURSEFORGE_API_KEY=\n' > xmcl-electron-app/.env

      sandbox_cache="xmcl-electron-app/node_modules/.cache/sandbox-napi/${sandboxCacheKey}"
      mkdir -p "$sandbox_cache"
      cp ${sandboxBinary} "$sandbox_cache/sandbox.node"

      pnpm build:renderer

      electronDist="${electron_43.dist}"
      ${lib.optionalString stdenv.hostPlatform.isDarwin ''
        electronDist="$TMPDIR/electron-dist"
        cp -R "${electron_43.dist}" "$electronDist"
        chmod -R u+w "$electronDist"
      ''}

      ELECTRON_DIST="$electronDist" \
      ELECTRON_VERSION="${electron_43.version}" \
        pnpm build

      runHook postBuild
    '';

    postBuild = ''
      mkdir -p "$out/share/xmcl"

      asar=$(find xmcl-electron-app/build/output -name 'app.asar' | head -1)
      cp "$asar" "$out/share/xmcl/app.asar"

      ${installIcons "${src}/xmcl-electron-app/icons"}
    '';
  };

  launcher = mkLauncher { inherit resources commandLineArgs; };
in
symlinkJoin {
  inherit pname version;
  paths = [
    resources
    launcher
    desktopItem
  ];

  # symlinkJoin 走 runCommand，默认 preferLocalBuild，会导致 CI 永远不构建它
  preferLocalBuild = false;

  passthru = {
    updateScript = nix-update-script { };
    inherit src pnpmDeps;
  };

  meta = meta // {
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
  };
}
