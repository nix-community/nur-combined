# FIXME dont install optionalDependencies
# trying https://npm.pkg.github.com/download/@tagspacespro/extensions/2.0.24/5e203fd931ddc7f1f1cc29538865e7bd81b9aed3
# curl: (22) The requested URL returned error: 401
# error: cannot download 5e203fd931ddc7f1f1cc29538865e7bd81b9aed3 from any mirror

# nixpkgs buildNpmPackage npmDeps no-optional

{
  lib,
  buildNpmPackage,
  importNpmLock,
  nodejs,
  fetchNpmDeps,
  fetchFromGitHub,
  jq,
  moreutils,
  git,
  electron,
  nix-update-script,
}:

buildNpmPackage (finalAttrs: {
  pname = "tagspaces";
  version = "6.14.3";
  __structuredAttrs = true;
  strictDeps = true;

  src =
  if true then
  # if false then
  # FIXME npm error Missing: @tagspacespro/tagspacespro@ from lock file
  fetchFromGitHub {
    owner = "milahu";
    repo = "tagspaces";
    rev = "70e2b93b024de912e53ea2835adad4e7ac1b1156";
    hash = "sha256-DxuSNquTcKPIbikrmYJqopezAU/aluBFi7M6g3+KcsU=";
  }
  else
  # FIXME Error: couldn't fetch node_modules/@tagspacespro/tagspacespro at https://npm.pkg.github.com/download/@tagspacespro/tagspacespro/5.0.256/bd151ec6d848ff82f8ed313233c46de290f864f3: Client error: 401 Unauthorized
  fetchFromGitHub {
    owner = "tagspaces";
    repo = "tagspaces";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Lfr55o92zapKohzHKhYww5Pyx1vqOW5pfQSh7SL3Zcw=";
  };

  npmDepsHash = "sha256-B3uSclKMGgib4AH9QV8veJPJia+TxHNRx1/ZsrbCphs=";

  /*
  npmDepsHash = "sha256-v+9vf3/JeycIUpyR5EJMmVUysU28w84deuXVj7DcYcQ=";
  npmDepsFetcherVersion = 2;
  makeCacheWritable = true;
  */

  # FIXME npmFlags is ignored
  # npmDepsHash = "";

  # FIXME cannot pass npmFlags
  # error: function 'importNpmLock' called with unexpected argument 'npmFlags'
  /*
  npmDeps = importNpmLock {
    npmRoot = finalAttrs.src;
    npmFlags = [ "--no-optional" ];
  };
  npmConfigHook = importNpmLock.npmConfigHook;
  */

  # FIXME npmFlags is ignored
  # FIXME prefetch-npm-deps supports no NPM arguments (npmInstallFlags, --no-optional, ...)
  # nixpkgs/pkgs/build-support/node/prefetch-npm-deps/default.nix
  # outputHash="${hash_.outputHash}" prefetch-npm-deps $srcLockfile $out
  /*
  npmDeps = fetchNpmDeps {
    src = finalAttrs.src;
    hash = "";
    npmFlags = [ "--no-optional" ];
    npmPackFlags = [ "--no-optional" ];
    npmRebuildFlags = [ "--no-optional" ];
  };
  */

  # error: attribute 'resolved' missing
  /*
  npmDeps = importNpmLock.buildNodeModules {
    inherit nodejs;
    npmRoot = finalAttrs.src;
    # package = lib.importJSON "${finalAttrs.src}/package.json";
    # packageLock = lib.importJSON "${finalAttrs.src}/package-lock.json";
    derivationArgs = {
      npmFlags = [ "--no-optional" ];
    };
  };
  npmConfigHook = importNpmLock.npmConfigHook;
  */

  /*
  npmDeps = importNpmLock {
    npmRoot = finalAttrs.src;
    # package = lib.importJSON "${finalAttrs.src}/package.json";
    /*
    package = (lib.importJSON "${finalAttrs.src}/package.json") // {
      optionalDependencies = { };
      devDependencies = { };
    };
    *xxxxxxxxxxxxxxxxxx/
    # packageLock = lib.importJSON "${finalAttrs.src}/package-lock.json";
    # fix: error: attribute 'resolved' missing
    # rm package-lock.json; npm install --package-lock-only --include=dev --omit-lockfile-registry-resolved=false --ignore-scripts
    packageLock = lib.importJSON /home/user/src/milahu/nur-packages/tagspaces-6.14.3-src/package-lock.json;
  };
  npmConfigHook = importNpmLock.npmConfigHook;
  */

  # The prepack script runs the build script, which we'd rather do in the build phase.
  # npmPackFlags = [ "--ignore-scripts" ];

  # FIXME dont install optionalDependencies
  # trying https://npm.pkg.github.com/download/@tagspacespro/extensions/2.0.24/5e203fd931ddc7f1f1cc29538865e7bd81b9aed3
  # curl: (22) The requested URL returned error: 401
  # error: cannot download 5e203fd931ddc7f1f1cc29538865e7bd81b9aed3 from any mirror
  /*
  npmDeps2 = importNpmLock {
    npmRoot = "${finalAttrs.src}/release/app";
    package = (lib.importJSON "${finalAttrs.src}/release/app/package.json") // {
      optionalDependencies = { };
    };
  };
  */

  /*
  npmDeps2 = importNpmLock.buildNodeModules {
    inherit nodejs;
    npmRoot = "${finalAttrs.src}/release/app";
    package = (lib.importJSON "${finalAttrs.src}/release/app/package.json") // {
      optionalDependencies = { };
    };
    derivationArgs = {
      # no effect?!
      npmFlags = "--no-optional --omit=optional --legacy-peer-deps --ignore-scripts";
      postPatch = ''
        # FIXME this is never reached?!
        # fix: error: cannot download 5e203fd931ddc7f1f1cc29538865e7bd81b9aed3 from any mirror
        pushd release/app
        cat package.json | jq 'del(.optionalDependencies)' | sponge package.json
        cat package-lock.json | jq 'del(.packages."node_modules/@tagspacespro/extensions")' | sponge package-lock.json
        set -x
        cat package-lock.json | jq '.packages."node_modules/@tagspacespro/extensions"'
        exit 1
        popd
      '';
    };
  };
  */

  npmDeps2 = importNpmLock {
    npmRoot = "${finalAttrs.src}/release/app";
    package = (lib.importJSON "${finalAttrs.src}/release/app/package.json") // {
      optionalDependencies = { };
    };
    # error: function 'importNpmLock' called with unexpected argument 'npmFlags'
    # npmFlags = "--no-optional --omit=optional --legacy-peer-deps --ignore-scripts";
    # error: function 'importNpmLock' called with unexpected argument 'postPatch'
    /*
    postPatch = ''
      # FIXME this is never reached?!
      # fix: error: cannot download 5e203fd931ddc7f1f1cc29538865e7bd81b9aed3 from any mirror
      pushd release/app
      cat package.json | jq 'del(.optionalDependencies)' | sponge package.json
      cat package-lock.json | jq 'del(.packages."node_modules/@tagspacespro/extensions")' | sponge package-lock.json
      set -x
      cat package-lock.json | jq '.packages."node_modules/@tagspacespro/extensions"'
      exit 1
      popd
    '';
    */
  };

  postPatch = ''
    # set -x
    echo "npmFlags: $npmFlags"
    echo "npmFlagsArray: ''${npmFlags[@]}"

    # fix: npm error Missing: @tagspacespro/tagspacespro@ from lock file
    cat package.json | jq -r '. | .optionalDependencies = {}' | sponge package.json
  '';

  nativeBuildInputs = [
    jq
    moreutils # sponge
    # fix: Sorry, this script requires git
    git
  ];

# fix? also install dependencies of release/app/package.json
# FIXME
/*
> tagspaces@0.0.0 build:main
> cross-env NODE_ENV=production TS_NODE_TRANSPILE_ONLY=true webpack --config ./.erb/configs/webpack.config.main.prod.ts

versionmeta: wrote src/renderer/version.json → 6.15.1
versionmeta: synced iOS Xcode project → 6.15.1 (1)
ERROR in ./src/main/mainEvents.ts 2:0-443
Module not found: Error: Can't resolve '@tagspaces/tagspaces-common-node/io-node' in '/build/source/src/main'
 @ ./src/main/main.ts 11:0-42 564:8-22
*/

  buildPhase = ''
    runHook preBuild

    echo "npmDeps2: ${finalAttrs.npmDeps2}"

    set -x
    pwd
    ls
    find . -name tagspaces-common-node
    exit 1

    # fix: npm error request to https://registry.npmjs.org/wasm-vips/-/wasm-vips-0.0.17.tgz failed: cache mode is 'only-if-cached' but no cached response is available.
    cat package.json | jq -r '. | .scripts.prebuild = ":"' | sponge package.json

    # disable parallel building
    substituteInPlace package.json \
      --replace-fail \
        '"build": "npm run prebuild && concurrently \"npm run build:main\" \"npm run build:renderer\" &&' \
        '"build": "npm run prebuild && npm run build:main && npm run build:renderer &&'

    # write build files to out/
    # yarn generate-icon && electron-vite build
    npm run build

    # fix: TypeError: Invalid Version
    # initialLastAppVersion="0.0" makes semver throw at
    # const matchingVersions = useMemo(() => versions
    #   .filter(({ version }) => semver.gt(version, initialLastAppVersion) && semver.lte(version, appVersion))
    #   .sort(({ version: a }, { version: b }) => semver.compare(b, a)), [initialLastAppVersion]);
    # npm run postinstall

    cp -r --no-preserve=owner,mode ${electron.dist} electron-dist
    #     -c.asarUnpack="**/*.node" \
    npm exec electron-builder -- \
        --dir \
        -c.npmRebuild=true \
        -c.electronDist=electron-dist \
        -c.electronVersion=${electron.version}

    # sed -i -E "s|^Exec=.*|Exec=$out/bin/tagspaces|" no.mifi.tagspaces.desktop

    runHook postBuild
  '';

#        --prefix PATH : ${ffmpeg}/bin \
  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt/tagspaces

    cp -v package.json $out/opt/tagspaces

    # cp -r locales $out/opt/tagspaces

    cp -r dist/*-unpacked/{locales,resources{,.pak}} $out/opt/tagspaces

    makeWrapper ${lib.getExe electron} $out/bin/tagspaces \
        --add-flags $out/opt/tagspaces/resources/app.asar \
        --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
        --set-default ELECTRON_IS_DEV 0 \
        --inherit-argv0
  '';

  # npmInstallFlags = [ "--no-optional" ];
  # npmFlags = [ "--no-optional" "--omit=optional" ];
  # npmFlags = [ "--no-optional" "--omit=optional" "--legacy-peer-deps" ];
  # FIXME only the first element of npmFlags is passed to NPM in "Installing dependencies" with "npm ci ..."
  npmFlags = "--no-optional --omit=optional --legacy-peer-deps --ignore-scripts";
  # npmInstallFlags = [ "--no-optional" "--omit=optional" "--legacy-peer-deps" ];
  npmInstallFlags = "--no-optional --omit=optional --legacy-peer-deps --ignore-scripts";
  npmPackFlags = [ "--no-optional" "--omit=optional" "--legacy-peer-deps" ];
  # npmPackFlags = [ "--no-optional" ];
  # npmRebuildFlags = [ "--no-optional" ];
  npmRebuildFlags = "--no-optional --omit=optional --legacy-peer-deps --ignore-scripts";

  # NODE_OPTIONS = "--openssl-legacy-provider";

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Document manager with tagging support";
    homepage = "https://github.com/tagspaces/tagspaces";
    changelog = "https://github.com/tagspaces/tagspaces/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.agpl3Only;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "tagspaces";
    platforms = lib.platforms.all;
  };
})
