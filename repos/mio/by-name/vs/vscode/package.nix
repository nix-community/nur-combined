{
  lib,
  stdenv,
  fetchurl,
  fetchPnpmDeps,
  pnpm_12,
  pnpmConfigHook,
  nodejs_24,
  node-gyp,
  electron_43,
  zip,
  gzip,
  buildVscode,
  writableTmpDirAsHomeHook,
  cctools,
  which,
  jq,
  gnused,
  pkg-config,
  krb5,
  xorgproto,
  git,
  ripgrep,
  runCommand,
  libsecret,
  libpulseaudio,
  flac,
  libx11,
  libxkbfile,
  vscode-extensions,
  commandLineArgs ? "",
  extraPatches ? [ ],
  disableTelemetry ? false,
  useVSCodeRipgrep ? false,
  pname ? "vscode",
  description ? "Open source Visual Studio Code build from microsoft/vscode source (Microsoft stable product configuration)",
}:

# From-source upstream VS Code build matching the official Microsoft stable
# product configuration (product identity, marketplace, telemetry, auth,
# configuration paths and updates).  `disableTelemetry` is for the patched
# variant: it turns off Microsoft telemetry, experiments, crash reporting and
# self-updates.
#
# Upstream 1.151 switched from npm to pnpm workspaces with separate root,
# build/ and remote/ install roots.  The dependency stores are prefetched per
# root and installed offline; the npm lifecycle scripts that only orchestrate
# those installs are skipped in favour of the explicit Nix steps below.
let
  inherit (stdenv) hostPlatform;
  inherit (hostPlatform.node) arch platform;
  nodejs = nodejs_24;
  pnpm = pnpm_12;

  vscodeTag = "1.151.1";
  vscodeRev = "5333c1dd678257d8b3d71cbd683e0923ad2d3d0d";
  vscodeDate = "2026-12-19T00:41:15Z";

  # nixpkgs builds Electron from source on Linux and uses its prebuilt binary
  # on platforms without a source build (Darwin). The VS Code packaging expects
  # an Electron release zip, so repack the source-built tree on Linux.
  electron = electron_43;
  electronVersion = electron.version;
  electron-dist-zip =
    if electron ? src then
      electron.src
    else
      runCommand "electron-v${electron.version}-${platform}-${arch}.zip" { nativeBuildInputs = [ zip ]; }
        ''
          cp -r ${electron.dist} electron-dist
          chmod -R u+w electron-dist
          (cd electron-dist && zip -0Xqr "$out" .)
        '';
  electron-d-ts = fetchurl {
    url = "https://github.com/electron/electron/releases/download/v${electronVersion}/electron.d.ts";
    hash = "sha256-86sz6a4rXPCa52C4aWjc7yCKYdymEHGPIFcFNEsNSPc=";
  };

  src = fetchurl {
    url = "https://github.com/microsoft/vscode/archive/refs/tags/${vscodeTag}.tar.gz";
    hash = "sha256-BlyxuuI9yONqLT+gBHDtBllWdogB8e24FtLOAMlx4z8=";
  };

  # Built-in extensions that upstream normally downloads from GitHub during
  # packaging.  Pin them as FODs so the build stays offline.
  jsDebugCompanion = fetchurl {
    url = "https://github.com/microsoft/vscode-js-debug-companion/releases/download/v1.1.3/ms-vscode.js-debug-companion.1.1.3.vsix";
    hash = "sha256-c4CokHh0UvFLLbeDXfqU3lOMrzWOvCY/nUbdaKxS3pM=";
  };
  jsDebug = fetchurl {
    url = "https://github.com/microsoft/vscode-js-debug/releases/download/v1.151.0/ms-vscode.js-debug.1.151.0.vsix";
    hash = "sha256-0hkuHcBHUzCzBvY34oYYmYH1SrSYZV50ak2BqjdYpKE=";
  };
  jsProfileTable = fetchurl {
    url = "https://github.com/microsoft/vscode-js-profile-visualizer/releases/download/v1.0.11/ms-vscode.vscode-js-profile-table.1.0.11.vsix";
    hash = "sha256-qWKh5qO690yTVLf0f6lubW8EI6Y7/1XX+Xa2E0p0iuk=";
  };
  # The official Microsoft release also ships TypeScriptTeam.jsts-chat-features.
  # The Marketplace serves the VSIX gzip-compressed; fetch the archive and
  # unpack it so the VSIX hash matches the product.json entry.
  jstsChatFeaturesGz = fetchurl {
    url = "https://marketplace.visualstudio.com/_apis/public/gallery/publishers/TypeScriptTeam/vsextensions/jsts-chat-features/0.0.9/vspackage";
    hash = "sha256-fCcB5Hl4UNVU9gsavn4r0w2I0mUxr3nE0NvAswN8hpA=";
  };
  jstsChatFeatures =
    runCommand "TypeScriptTeam.jsts-chat-features-0.0.9.vsix" { nativeBuildInputs = [ gzip ]; }
      ''
        gzip -dc ${jstsChatFeaturesGz} > "$out"
      '';

  # The official Microsoft build receives @vscode/vsce-sign (the extension
  # signature verifier) and its platform binary from the private
  # microsoft/vscode-distro dependency mixin.  Pin the npm packages here and
  # stage them the same way, so signed Marketplace extensions can be verified.
  vsceSignVersion = "2.1.1";
  vsceSignNativeVersion = "2.0.8";
  vsceSignTarget = "${platform}-${arch}";
  vsceSign = fetchurl {
    url = "https://registry.npmjs.org/@vscode/vsce-sign/-/vsce-sign-${vsceSignVersion}.tgz";
    hash = "sha256-4WaECqE6rRsxZTYQUWa3IOGcjxawqWC3GBoiqDPg2U8=";
  };
  vsceSignNative = fetchurl {
    url = "https://registry.npmjs.org/@vscode/vsce-sign-${vsceSignTarget}/-/vsce-sign-${vsceSignTarget}-${vsceSignNativeVersion}.tgz";
    hash =
      {
        "linux-x64" = "sha256-6QZSYjQCd2uf48QNTrrKAIeM74r8fcatlqMMMdM1J0k=";
        "linux-arm64" = "sha256-rZiYsHj5CvgNT70WRycpxRLsmbjnm8DQFzlyzpRxuYk=";
        "darwin-arm64" = "sha256-rgdcp6rSCioTt3lRpPSAUWAqBAz6xxQvfz5srk9XLMs=";
      }
      .${vsceSignTarget} or (throw "Unsupported platform for @vscode/vsce-sign: ${vsceSignTarget}");
  };

  # Each of the three pnpm install roots (root, build/, remote/) has its own
  # lockfile, so prefetch a separate store per root.  The build extracts each
  # into its own store directory and points pnpm at the right one per install.
  pnpmDeps = fetchPnpmDeps {
    pname = "${pname}-${vscodeTag}";
    version = vscodeTag;
    inherit src pnpm;
    fetcherVersion = 5;
    hash = "sha256-KGIE7Gg4GMODNJE7coa94/91gl3UrdeneH4rkSWe8sA=";
  };
  pnpmDepsBuild = fetchPnpmDeps {
    pname = "${pname}-${vscodeTag}-build";
    version = vscodeTag;
    inherit src pnpm;
    sourceRoot = "vscode-${vscodeTag}/build";
    fetcherVersion = 5;
    hash = "sha256-XsVJ4T6A6f9Wa43cejSCz2JgkrJBYUMON1jkZkrg950=";
  };
  pnpmDepsRemote = fetchPnpmDeps {
    pname = "${pname}-${vscodeTag}-remote";
    version = vscodeTag;
    inherit src pnpm;
    sourceRoot = "vscode-${vscodeTag}/remote";
    fetcherVersion = 5;
    hash = "sha256-2GaGxVMRw3YhEku9fjBmubn407i78uKAR9tNsWe6D9U=";
  };

  cache-dir = if hostPlatform.isDarwin then "$HOME/Library/Caches" else "$HOME/.cache";

  vscode-build = stdenv.mkDerivation (finalAttrs: {
    pname = "${pname}-unwrapped";
    version = vscodeTag;
    # `reh` holds the remote server images; the app bundle stays in `out`.
    outputs = [
      "out"
      "reh"
    ];

    inherit src;

    patches = [
      ./patches/nix-offline.patch
      ./patches/nix-electron.patch
      ./patches/nix-date.patch
    ]
    ++ extraPatches;

    pnpmDeps = pnpmDeps;
    dontPnpmConfigure = true;

    buildInputs = [
      krb5
    ]
    ++ lib.optionals hostPlatform.isLinux [
      libsecret
      libx11
      libxkbfile
      libx11.dev
      libxkbfile.dev
      xorgproto
    ];

    nativeBuildInputs = [
      writableTmpDirAsHomeHook
      nodejs
      nodejs.python
      which
      jq
      gnused
      pkg-config
      node-gyp
      git
      pnpm
      pnpmConfigHook
    ]
    ++ lib.optionals hostPlatform.isDarwin [
      stdenv.cc
    ];

    strictDeps = true;

    env = {
      BUILD_DATE = vscodeDate;
      BUILD_SOURCEVERSION = vscodeRev;
      VSCODE_SKIP_NODE_VERSION_CHECK = "1";
      VSCODE_PUBLISH_COUNTER = "1";
      VSCODE_QUALITY = "stable";
      VSCODE_FORCE_INSTALL = "1";
      VSCODE_NIX_SKIP_PNPM_INSTALL = "1";
      VSCODE_NIX_SKIP_POSTINSTALL = "1";
      VSCODE_NIX_ELECTRON_VERSION = electronVersion;
      VSCODE_NIX_ELECTRON_SRC = "${electron-dist-zip}";
      VSCODE_NIX_ELECTRON_TYPES = "${electron-d-ts}";
      VSCODE_NIX_JS_DEBUG_VSIX = "${jsDebug}";
      VSCODE_NIX_JS_DEBUG_COMPANION_VSIX = "${jsDebugCompanion}";
      VSCODE_NIX_JS_PROFILE_TABLE_VSIX = "${jsProfileTable}";
      PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "true";
      ELECTRON_SKIP_BINARY_DOWNLOAD = "true";
      NODE_OPTIONS = "--max-old-space-size=8192";
      npm_config_build_from_source = "true";
      npm_config_node_gyp = "${lib.getExe node-gyp}";
      pnpm_config_pm_on_fail = "ignore";
      pnpm_config_trust_lockfile = "true";
      pnpm_config_offline = "true";
      pnpm_config_side_effects_cache = "false";
    };

    prePatch = ''
      # Seed the node-gyp header cache for the Electron and Node runtimes.
      mkdir -p "${cache-dir}/node-gyp/${electronVersion}"
      echo 11 > "${cache-dir}/node-gyp/${electronVersion}/installVersion"
      ln -sfn "${electron.headers}/include" "${cache-dir}/node-gyp/${electronVersion}/include"

      mkdir -p "${cache-dir}/node-gyp/${nodejs.version}"
      echo 11 > "${cache-dir}/node-gyp/${nodejs.version}/installVersion"
      ln -sfn "${nodejs}/include" "${cache-dir}/node-gyp/${nodejs.version}/include"
    '';

    # gyp probes `xcodebuild -version` for the macOS SDK settings used by
    # @vscode/sqlite3.  The sandbox has no Xcode, so answer that probe.
    preBuild = lib.optionalString hostPlatform.isDarwin ''
      xcodeShim="$TMPDIR/xcode-shim"
      mkdir -p "$xcodeShim"
      printf '#!/bin/sh\necho "Xcode 15.0"\necho "Build version 15A240d"\n' > "$xcodeShim/xcodebuild"
      chmod +x "$xcodeShim/xcodebuild"
      # gyp links the static sqlite3 library with cctools' libtool.
      ln -sf ${cctools.libtool}/bin/libtool "$xcodeShim/libtool"
      export PATH="$xcodeShim:$PATH"
    '';

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      export XDG_CACHE_HOME="$HOME/.cache"

      mkdir -p "${cache-dir}/node-gyp/${electronVersion}"
      echo 11 > "${cache-dir}/node-gyp/${electronVersion}/installVersion"
      ln -sfn "${electron.headers}/include" "${cache-dir}/node-gyp/${electronVersion}/include"

      mkdir -p "${cache-dir}/node-gyp/${nodejs.version}"
      echo 11 > "${cache-dir}/node-gyp/${nodejs.version}/installVersion"
      ln -sfn "${nodejs}/include" "${cache-dir}/node-gyp/${nodejs.version}/include"

      # Install all three pnpm roots offline from their prefetched stores.
      ROOT_STORE=$(mktemp -d)
      tar --zstd -xf "${pnpmDeps}/pnpm-store.tar.zst" -C "$ROOT_STORE"
      chmod -R +w "$ROOT_STORE"
      if [ -f "$ROOT_STORE/v11/index.db.sql" ]; then
        sqlite3 "$ROOT_STORE/v11/index.db" < "$ROOT_STORE/v11/index.db.sql"
        rm "$ROOT_STORE/v11/index.db.sql"
      fi

      BUILD_STORE=$(mktemp -d)
      tar --zstd -xf "${pnpmDepsBuild}/pnpm-store.tar.zst" -C "$BUILD_STORE"
      chmod -R +w "$BUILD_STORE"
      if [ -f "$BUILD_STORE/v11/index.db.sql" ]; then
        sqlite3 "$BUILD_STORE/v11/index.db" < "$BUILD_STORE/v11/index.db.sql"
        rm "$BUILD_STORE/v11/index.db.sql"
      fi

      REMOTE_STORE=$(mktemp -d)
      tar --zstd -xf "${pnpmDepsRemote}/pnpm-store.tar.zst" -C "$REMOTE_STORE"
      chmod -R +w "$REMOTE_STORE"
      if [ -f "$REMOTE_STORE/v11/index.db.sql" ]; then
        sqlite3 "$REMOTE_STORE/v11/index.db" < "$REMOTE_STORE/v11/index.db.sql"
        rm "$REMOTE_STORE/v11/index.db.sql"
      fi

      export pnpm_config_offline=true
      export pnpm_config_pm_on_fail=ignore
      export pnpm_config_trust_lockfile=true
      export pnpm_config_side_effects_cache=false
      export pnpm_config_package_import_method=clone-or-copy

      export pnpm_config_store_dir="$ROOT_STORE"
      pnpm install --offline --ignore-scripts --frozen-lockfile
      export pnpm_config_store_dir="$BUILD_STORE"
      (cd build && pnpm install --offline --ignore-scripts --frozen-lockfile)
      export pnpm_config_store_dir="$REMOTE_STORE"
      (cd remote && pnpm install --offline --ignore-scripts --frozen-lockfile)

      # Electron and Node headers are already in node-gyp's cache; skip the
      # upstream downloader and let node-gyp use the Nix header paths.
      export npm_config_nodedir="${electron.headers}"
      export PATH="${lib.makeBinPath [ node-gyp ]}:$PATH"

      # Build the native addons required by the desktop and remote runtimes.
      # The desktop root builds for Electron; build/ builds for Node; remote/
      # builds for the server's Node runtime.  Explicit package lists avoid
      # network-only postinstall scripts such as Playwright and Foundry.
      export npm_config_runtime=electron
      export npm_config_target="${electronVersion}"
      export npm_config_disturl="https://electronjs.org/headers"
      export npm_config_build_from_source=true
      export pnpm_config_store_dir="$ROOT_STORE"
      pnpm rebuild --reporter append-only @parcel/watcher @vscode/deviceid @vscode/fs-copyfile @vscode/native-watchdog @vscode/policy-watcher @vscode/spdlog @vscode/sqlite3 kerberos native-is-elevated native-keymap node-pty

      # bufferutil and utf-8-validate use node-gyp-build.  Its .bin shim runs
      # helpers such as sed through the system default PATH, which the Nix
      # sandbox does not have, so build both addons with node-gyp directly.
      for addon in bufferutil utf-8-validate; do
        (cd node_modules/.pnpm/$addon@*/node_modules/$addon && node-gyp rebuild)
      done

      export npm_config_runtime=node
      export npm_config_target="${nodejs.version}"
      export npm_config_disturl="https://nodejs.org/dist"
      export pnpm_config_store_dir="$BUILD_STORE"
      (cd build && pnpm rebuild --reporter append-only esbuild)
      export pnpm_config_store_dir="$REMOTE_STORE"
      (cd remote && pnpm rebuild --reporter append-only @parcel/watcher @vscode/fs-copyfile kerberos node-pty)

      ${lib.optionalString disableTelemetry ''
        # Disable Microsoft telemetry endpoints in the source tree, as
        # VSCodium's undo_telemetry.sh does.
        while IFS= read -r telemetry_file; do
          sed -i -E 's|//[^/]+\.data\.microsoft\.com|//0\.0\.0\.0|g' "$telemetry_file"
        done < <(${ripgrep}/bin/rg --no-ignore --hidden -l '\.data\.microsoft\.com' . || true)
      ''}

      # Match the Nix Electron version used for native builds and packaging.
      jq --arg version "${electronVersion}" '.nativeBuild.target = $version' package.json > package.json.tmp
      mv package.json.tmp package.json

      # Stage the Electron archive and type definitions in the places the build
      # expects them, avoiding network access in @electron/get and electronTypes.
      mkdir -p .build/typings
      cp "${electron-d-ts}" .build/typings/electron.d.ts
      electronCacheDir="${cache-dir}/electron/$(printf 'https://github.com/electron/electron/releases/download/v${electronVersion}' | sha256sum | cut -f1 -d' ')"
      mkdir -p "$electronCacheDir"
      ln -sfn "${electron-dist-zip}" "$electronCacheDir/electron-v${electronVersion}-${platform}-${arch}.zip"

      # Use the official Microsoft VS Code stable product configuration
      # (marketplace, telemetry, auth, tunnel, tips, ...).  The static file is
      # extracted from the official 1.151.1 release, with the generated fields
      # and build-only entries (electron/node feeds, darwin credits) omitted.
      cp "${./product-microsoft.json}" product.json

      # Stage the built-in marketplace extensions as local VSIX files.
      mkdir -p .build/builtInExtensions
      ln -sfn "${jsDebugCompanion}" ./ms-vscode.js-debug-companion.vsix
      ln -sfn "${jsDebug}" ./ms-vscode.js-debug.vsix
      ln -sfn "${jsProfileTable}" ./ms-vscode.vscode-js-profile-table.vsix
      ln -sfn "${jstsChatFeatures}" ./TypeScriptTeam.jsts-chat-features.vsix
      jq \
        --arg js_debug_companion_vsix_sha "$(sha256sum ./ms-vscode.js-debug-companion.vsix | cut -d' ' -f1)" \
        --arg js_debug_vsix_sha "$(sha256sum ./ms-vscode.js-debug.vsix | cut -d' ' -f1)" \
        --arg vscode_js_profile_table_vsix_sha "$(sha256sum ./ms-vscode.vscode-js-profile-table.vsix | cut -d' ' -f1)" \
        --arg jsts_chat_features_vsix_sha "$(sha256sum ./TypeScriptTeam.jsts-chat-features.vsix | cut -d' ' -f1)" \
        '.builtInExtensions |=
          map(if .name == "ms-vscode.js-debug-companion" then .vsix = "./\(.name).vsix" | .sha256 = $js_debug_companion_vsix_sha
            elif .name == "ms-vscode.js-debug" then .vsix = "./\(.name).vsix" | .sha256 = $js_debug_vsix_sha
            elif .name == "ms-vscode.vscode-js-profile-table" then .vsix = "./\(.name).vsix" | .sha256 = $vscode_js_profile_table_vsix_sha
            elif .name == "TypeScriptTeam.jsts-chat-features" then .vsix = "./\(.name).vsix" | .sha256 = $jsts_chat_features_vsix_sha
            else . end)' product.json > product.json.tmp && mv product.json.tmp product.json

      ${lib.optionalString disableTelemetry ''
        # Telemetry, experiments, surveys, crash reporting and self-updates are
        # disabled only in the patched variant; the base vscode package matches
        # the official Microsoft release.
        jq '
          .enableTelemetry = false
          | .showTelemetryOptOut = false
          | del(.aiConfig, .appCenter, .surveys, .tasConfig, .updateUrl, .downloadUrl)
        ' product.json > product.json.tmp && mv product.json.tmp product.json
      ''}

      # The desktop and server packaging steps expect these generated files.
      (cd build && pnpm run copy-policy-dto)
      # policyGenerator fetches marketplace language packs when extensionsGallery
      # is set; hide the gallery for this offline step and restore it after.
      cp product.json product.json.policy-saved
      jq 'del(.extensionsGallery)' product.json.policy-saved > product.json
      node build/lib/policies/policyGenerator.ts build/lib/policies/policyData.jsonc ${platform}
      mv product.json.policy-saved product.json

      # Seed the remote server's Node binary.  The build scripts read the
      # target from remote/package.json and otherwise download it.
      node_version=$(jq -r '.nativeBuild.target' remote/package.json)
      node_seed=".build/node/v$node_version/${platform}-${arch}"
      mkdir -p "$node_seed"
      cp --remove-destination --no-preserve=mode ${nodejs}/bin/node "$node_seed/node"
      chmod u+w,a+x "$node_seed/node"

      # Stage @vscode/vsce-sign the way the official build does: the distro
      # dependency mixin places the package in node_modules and the packaging
      # task includes it from .build/distro/npm/package.json.  Without it,
      # Marketplace extension installs fail with "Signature verification was
      # not executed."
      mkdir -p .build/distro/npm node_modules/@vscode
      printf '{"dependencies":{"@vscode/vsce-sign":"%s"}}\n' "${vsceSignVersion}" > .build/distro/npm/package.json
      rm -rf node_modules/@vscode/vsce-sign .build/vsce-sign-tmp
      mkdir -p .build/vsce-sign-tmp
      tar -xzf "${vsceSign}" -C .build/vsce-sign-tmp
      cp -r .build/vsce-sign-tmp/package node_modules/@vscode/vsce-sign
      rm -rf .build/vsce-sign-tmp
      mkdir -p .build/vsce-sign-tmp
      tar -xzf "${vsceSignNative}" -C .build/vsce-sign-tmp
      mkdir -p node_modules/@vscode/vsce-sign/bin
      cp .build/vsce-sign-tmp/package/bin/vsce-sign node_modules/@vscode/vsce-sign/bin/vsce-sign
      chmod +x node_modules/@vscode/vsce-sign/bin/vsce-sign
      rm -rf .build/vsce-sign-tmp

      # Compile and package the desktop app, remote server and web server.
      pnpm run gulp -- vscode-${platform}-${arch}-min
      pnpm run gulp -- vscode-reh-${platform}-${arch}-min
      pnpm run gulp -- vscode-reh-web-${platform}-${arch}-min

      # Mark the packaged product as stable only after gulp packaging. Setting
      # it before gulp makes packaging run the Node compile cache generation
      # step, which crashes with SIGILL in this sandbox. The app handles a
      # missing compile cache at runtime.
      for p in "../vscode-reh-${platform}-${arch}/product.json" "../vscode-reh-web-${platform}-${arch}/product.json"; do
        jq '.quality = "stable"' "$p" > "$p.tmp"
        mv "$p.tmp" "$p"
      done
    ''
    + lib.optionalString hostPlatform.isDarwin ''
      jq '.quality = "stable"' "../VSCode-${platform}-${arch}/Visual Studio Code.app/Contents/Resources/app/product.json" > "../VSCode-${platform}-${arch}/Visual Studio Code.app/Contents/Resources/app/product.json.tmp"
      mv "../VSCode-${platform}-${arch}/Visual Studio Code.app/Contents/Resources/app/product.json.tmp" "../VSCode-${platform}-${arch}/Visual Studio Code.app/Contents/Resources/app/product.json"
    ''
    + lib.optionalString hostPlatform.isLinux ''
      jq '.quality = "stable"' "../VSCode-${platform}-${arch}/resources/app/product.json" > "../VSCode-${platform}-${arch}/resources/app/product.json.tmp"
      mv "../VSCode-${platform}-${arch}/resources/app/product.json.tmp" "../VSCode-${platform}-${arch}/resources/app/product.json"
    ''
    + ''
      mkdir -p "$reh/libexec"
      mv "../vscode-reh-${platform}-${arch}" "$reh/libexec/code-server"
      mv "../vscode-reh-web-${platform}-${arch}" "$reh/libexec/code-server-web"
    ''
    + lib.optionalString hostPlatform.isDarwin ''
      mv "../VSCode-${platform}-${arch}/Visual Studio Code.app" $out
    ''
    + lib.optionalString hostPlatform.isLinux ''
      mv "../VSCode-${platform}-${arch}" $out
    ''
    + ''
      runHook postBuild
    '';

    dontInstall = true;
  });
in
(buildVscode {
  inherit
    commandLineArgs
    useVSCodeRipgrep
    pname
    ;

  # The app ships Electron's files directly instead of using nixpkgs' wrapped
  # electron package.  Point Chromium at this bundle's chrome-sandbox helper so
  # the sandbox starts; without it the main process aborts with SIGILL and the
  # CLI hides the error.
  extraWrapperArgs = [
    "--set"
    "CHROME_DEVEL_SANDBOX"
    "${builtins.placeholder "out"}/lib/vscode/chrome-sandbox"
  ];

  inherit (vscode-build) version;
  vscodeVersion = vscodeTag;

  executableName = "code";
  sourceExecutableName = "code";
  longName = "Visual Studio Code";
  shortName = "Code";
  libraryName = "vscode";
  iconName = "vscode";

  src = vscode-build;
  sourceRoot = "";

  tests = { };
  updateScript = null;

  # Restore and patch the original vsce-sign binary after autoPatchelfHook, as
  # the official binary package does (it has integrity checks).
  hasVsceSign = true;

  meta = {
    inherit description;
    mainProgram = "code";
    longDescription = ''
      Upstream microsoft/vscode sources, compiled in this repository instead
      of using the upstream binary release, with the official Microsoft VS Code
      stable product configuration (identity, configuration paths, marketplace,
      telemetry and updates).
    '';
    homepage = "https://code.visualstudio.com/";
    mainDarwinApp = "Visual Studio Code.app";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
}).overrideAttrs
  (old: {
    __noChroot = hostPlatform.isDarwin;
    buildInputs =
      (old.buildInputs or [ ])
      ++ lib.optionals hostPlatform.isLinux [
        # Needed by the source-built Electron binary's DT_NEEDED entries.
        libpulseaudio
        flac
      ];
    postFixup =
      (old.postFixup or "")
      + ''
        # Ship the locally built remote server, so Remote-SSH, dev containers and
        # `code serve-web` work without downloading a server at runtime.
        mkdir -p "$out/libexec" "$out/bin"
        cp -R --no-preserve=mode ${vscode-build.reh}/libexec/. "$out/libexec/"
        chmod -R u+w "$out/libexec"
        for n in "$out/libexec"/*/node; do
          if [ -e "$n" ]; then
            rm -f "$n"
            ln -s ${nodejs}/bin/node "$n"
          fi
        done
        for b in "$out/libexec"/*/bin/*; do
          if [ -f "$b" ]; then
            chmod +x "$b"
          fi
        done
        ln -sfn "$out/libexec/code-server/bin/code-server" "$out/bin/code-server"
        ln -sfn "$out/libexec/code-server-web/bin/code-server" "$out/bin/code-server-web"
      ''
      + lib.optionalString (hostPlatform.isLinux && !disableTelemetry) ''
        # generic.nix deletes updateUrl to disable update checks; the base
        # package keeps the official Microsoft update URL to match the official
        # release.  The patched variant keeps updates disabled.
        pj="$out/lib/vscode/resources/app/product.json"
        tmpProductJson="$(mktemp)"
        jq '.updateUrl = "https://update.code.visualstudio.com"' "$pj" > "$tmpProductJson"
        chmod u+w "$pj"
        mv "$tmpProductJson" "$pj"
      ''
      + lib.optionalString hostPlatform.isDarwin ''
        chmod -R u+w "$out/Applications/Visual Studio Code.app"
        rg_link=$(find "$out/Applications/Visual Studio Code.app" -type l -name rg | head -1)
        if [ -n "$rg_link" ]; then
          rm "$rg_link"
          cp ${ripgrep}/bin/rg "$rg_link"
          chmod +x "$rg_link"
        fi
        /usr/bin/codesign --force --deep --sign - "$out/Applications/Visual Studio Code.app"
      '';
  })
