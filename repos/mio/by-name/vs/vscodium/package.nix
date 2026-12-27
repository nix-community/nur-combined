{
  lib,
  stdenv,
  stdenvNoCC,
  fetchFromGitHub,
  fetchurl,
  fetchzip,
  git,
  nodejs_24,
  electron_43-bin,
  prefetch-npm-deps,
  npm-lockfile-fix,
  buildVscode,
  writableTmpDirAsHomeHook,
  which,
  jq,
  pkg-config,
  krb5,
  node-gyp,
  writeShellScriptBin,
  cctools,
  xcbuild,
  ripgrep,
  runCommand,
  libsecret,
  libx11,
  libxkbfile,
  vscode-extensions,
  commandLineArgs ? "",
  useVSCodeRipgrep ? false,
  pname ? "vscodium",
  branding ? "vscodium",
  extraPatches ? [ ],
  description ? "Open source VS Code build (from source, VSCodium-branded)",
}:

# From-source VS Code build based on microsoft/vscode.
# Two variants are supported:
#   - branding = "vscodium": VSCodium product branding (prepare_vscode.sh).
#   - branding = "vscode":   upstream microsoft/vscode (Code - OSS) build with
#                            no VSCodium branding overlay.
# Build approach adapted from the experimental nixpkgs code-oss WIP
# (https://github.com/NixOS/nixpkgs/pull/445245), updated for vscode 1.143's
# TypeScript npm postinstall.
let
  inherit (stdenv) hostPlatform;
  inherit (hostPlatform.node) arch platform;
  commitInfo = lib.importJSON ./commit.json;
  isVscodium = branding == "vscodium";
  # Upstream microsoft/vscode release that the VSCodium release tracks.
  vscodeTag = "1.143.1";
  # VSCodium release that our version tracks (used for branding assets).
  vscodiumTag = "1.143.17232";
  appVersion = if isVscodium then vscodiumTag else vscodeTag;
  appBundleName = if isVscodium then "VSCodium.app" else "Code - OSS.app";
  serverName = if isVscodium then "codium-server" else "code-server-oss";
  nodejs = nodejs_24;

  # nixpkgs sets version 0.1.1 (the v0.1.1 tag), but upstream's setup.py still
  # hardcodes version="0.1.0", so pythonMetadataCheckPhase fails. Stamp the
  # derivation version into setup.py so the wheel metadata matches.
  npmLockfileFix = npm-lockfile-fix.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace setup.py --replace-fail 'version="0.1.0"' 'version="${old.version}"'
    '';
  });

  # The integrated terminal is drawn by xterm.js' WebGL renderer, which sets the
  # glyph atlas' canvas font with a leading space (" 12px Menlo"). Chromium
  # 150.0.7871.250's rewritten CSS font parser drops such a font and silently
  # falls back to "10px sans-serif" while the cells keep their configured width,
  # so the terminal shows tiny glyphs with a gap between every two characters
  # (microsoft/vscode#348261). electron#55777 restores the missing whitespace
  # handling in 43.8.11, newer than nixpkgs' electron_43-bin (43.8.10), so pin
  # the first fixed release and use nixpkgs' electron again once it catches up.
  electron-min-fixed-version = "43.8.11";
  electronDistTag =
    {
      aarch64-darwin = "darwin-arm64";
      aarch64-linux = "linux-arm64";
      x86_64-linux = "linux-x64";
    }
    .${hostPlatform.system};
  electronDistHash =
    {
      aarch64-darwin = "sha256-EncwZwq38i5XKHIYBOBkAadGV+CWJtu9Ke/1sxSnifY=";
      aarch64-linux = "sha256-kpOgqEWOG8n+ULTgzNDtx4Dq0YGKyn0AgIcfLpt4v/c=";
      x86_64-linux = "sha256-0+9kyREOXXajggR8RVcynb0BsBzcqx7M+MSbOCvE44Y=";
    }
    .${hostPlatform.system};
  electron =
    if lib.versionAtLeast electron_43-bin.version electron-min-fixed-version then
      electron_43-bin
    else
      {
        version = electron-min-fixed-version;
        src = fetchurl {
          url = "https://github.com/electron/electron/releases/download/v${electron-min-fixed-version}/electron-v${electron-min-fixed-version}-${electronDistTag}.zip";
          hash = electronDistHash;
        };
        headers = fetchzip {
          url = "https://artifacts.electronjs.org/headers/dist/v${electron-min-fixed-version}/node-v${electron-min-fixed-version}-headers.tar.gz";
          hash = "sha256-yoS2t4vL8Yw7rlDCvJWAe3xsRI6fmazN3MWXk1cdK1E=";
        };
      };
  electron-dist-zip = electron.src;
  # build/.npmrc targets Node 22; tree-sitter bindings need its headers (not Node 24).
  buildNodeHeadersVersion = "22.22.1";
  cache-dir =
    if hostPlatform.isDarwin then
      "$HOME/Library/Caches"
    else if hostPlatform.isLinux then
      "$HOME/.cache"
    else
      throw "Unsupported platform: ${platform}";

  # The VSCodium repo's linux-only dependency patch
  # (patches/linux/31-build-fix-dependencies.patch) drops @electron/osx-sign from
  # build/, which darwin's packaging needs
  # (build/darwin/sign.ts), so the prefetched npm cache and the lockfiles we
  # copy back into the tree differ per platform. A single fixed-output hash
  # would make the darwin build reuse a linux-built cache and fail offline in
  # `npm ci` (ENOTCACHED for @electron/osx-sign).
  npmDepsHash =
    if isVscodium then
      (
        if hostPlatform.isDarwin then
          "sha256-CoJ6/T0ZgVJePMRovOI6DcaPZN+mNVBWKrznag5ByFY="
        else
          "sha256-q2Y7ecerzB34BrnVVZf8uyqkr9PWX18a0MLDyqCLc7o="
      )
    else
      "sha256-miPmgWywubDqsEbz69MTGBrBz758Ibbq7QsoovS8nq4=";

  # Upstream VSCodium repository at the release we track: the src/stable source
  # overlay (branded icons, resources and vscode source replacements), the patch
  # set, product.json additions and the welcome-page announcements.
  vscodiumSrc = fetchFromGitHub {
    owner = "VSCodium";
    repo = "vscodium";
    tag = vscodiumTag;
    hash = "sha256-4zKukdMZewlsQqEGXhI5goAv9vo5WMwEsVm18hFzzUs=";
  };

  # Run upstream prepare_vscode.sh against a nested vscode/ tree (the layout
  # that script expects). SKIP_NPM skips its npm ci / undo_telemetry; Nix owns
  # those later. DISABLE_UPDATE=yes matches our old updateUrl=null and also
  # applies upstream's update-disable patch. Stable prepare leaves
  # dataFolderName as vscode's ".vscode-oss" (argv.json / user extensions;
  # home-manager's programs.vscodium uses ~/.vscode-oss/extensions). Both the
  # npm-deps prefetch and the build apply this, because the patches swap
  # packages for VSCodium's forks (@vscodium/policy-watcher, ...), which
  # changes the lockfiles.
  vscodium-prepare = ''
    srcRoot="$PWD"
    prepRoot=$(mktemp -d)
    cp -a ${vscodiumSrc}/. "$prepRoot/"
    chmod -R u+w "$prepRoot"
    patch -p1 -d "$prepRoot" < ${./patches/prepare-vscode-skip-npm.patch}

    mkdir "$prepRoot/vscode"
    find "$srcRoot" -mindepth 1 -maxdepth 1 -exec mv {} "$prepRoot/vscode/" \;

    (
      cd "$prepRoot"
      export VSCODE_QUALITY=stable
      export DISABLE_UPDATE=yes
      export SKIP_NPM=1
      export RELEASE_VERSION=${vscodiumTag}
      export MAX_OLD_SPACE_SIZE=8192
      export OS_NAME=${if hostPlatform.isDarwin then "osx" else "linux"}
      export CI_BUILD=no
      bash ./prepare_vscode.sh
    )

    find "$prepRoot/vscode" -mindepth 1 -maxdepth 1 -exec mv {} "$srcRoot/" \;
    cd "$srcRoot"
    rm -rf "$prepRoot"
  '';

  # @vscode/ripgrep-universal postinstall looks for a pre-downloaded archive.
  # Point it at nixpkgs ripgrep instead of downloading.
  ripgrep-tgz = runCommand "ripgrep-${ripgrep.version}.tar.gz" { } ''
    tar -czf $out -C ${ripgrep}/bin rg
  '';

  # postinstall.ts calls ensureElectronTypes(), which otherwise fetches this.
  # Checksum matches build/checksums/electron.txt for vscode 1.143.1 (Electron 43.7.7).
  electron-d-ts = fetchurl {
    url = "https://github.com/electron/electron/releases/download/v43.7.7/electron.d.ts";
    hash = "sha256-14oR70WLaGcsNZV/AlI5ah+hnnOoyjuReOLnXNCQRT0=";
  };

  build-node-headers = fetchzip {
    url = "https://nodejs.org/dist/v${buildNodeHeadersVersion}/node-v${buildNodeHeadersVersion}-headers.tar.gz";
    hash = "sha256-v0jbsTneBNPe5mQFKt0QywXxgmhgZarW1hhutwlCcsQ=";
  };

  vscodium-build = stdenv.mkDerivation (finalAttrs: {
    pname = "${pname}-unwrapped";
    version = appVersion;
    # `reh` holds the remote server images; the app bundle stays in `out`.
    outputs = [
      "out"
      "reh"
    ];

    src =
      if isVscodium then
        fetchFromGitHub {
          owner = "microsoft";
          repo = "vscode";
          # VSCodium 1.143.17232 tracks vscode 1.143.1.
          tag = vscodeTag;
          hash = "sha256-GuR+613RHZ876yC1e1glj0TC+4syMDG0SV7IVKY7S+4=";
        }
      else
        # Release tarball avoids unpacking tens of thousands of store files on
        # slow stores; the tree contents match the GitHub source archive.
        fetchurl {
          url = "https://github.com/microsoft/vscode/archive/refs/tags/${vscodeTag}.tar.gz";
          hash = "sha256-0KoP6VYCmY7Nq4eh9RE5RVtDSGo6i1D39i9rRZ/9Mag=";
        };

    patches = [
      ./patches/postinstall-nix.patch
      ./patches/date-nix.patch
      ./patches/gulpfile-reh-nodeversion.patch
      ./patches/skip-missing-copilot-sdk.patch
    ]
    ++ extraPatches;

    npmDeps = stdenvNoCC.mkDerivation {
      name = "${branding}-${finalAttrs.version}-npm-deps";
      inherit (finalAttrs) src patches;
      prePatch = lib.optionalString isVscodium vscodium-prepare;

      nativeBuildInputs = [
        prefetch-npm-deps
        npmLockfileFix
        git
        jq
      ];

      buildPhase = ''
        # rspack (and some other) lockfiles omit resolved/integrity for peer deps.
        find . -name package-lock.json -exec npm-lockfile-fix {} \;

        mkdir -p "$out/locks"
        FORCE_EMPTY_CACHE=true find . -name package-lock.json -exec sh -c '
          echo "prefetch-npm-deps $1"
          prefetch-npm-deps "$1" "$out"
          cp --parents "$1" "$out/locks/"
        ' _ {} \;
        rm -f "$out/package-lock.json"
      '';

      outputHashMode = "recursive";
      outputHash = npmDepsHash;
    };

    buildInputs = [
      krb5
    ]
    ++ lib.optionals hostPlatform.isLinux [
      libsecret
      libx11
      libxkbfile
    ];

    nativeBuildInputs = [
      writableTmpDirAsHomeHook
      nodejs
      nodejs.python
      which
      jq
      pkg-config
      node-gyp
      git
      (writeShellScriptBin "npm-install-script" ''
        source "$stdenv/setup"
        set -euo pipefail
        # Used by build/npm/postinstall.ts for each workspace package-lock.json.
        npm ci --ignore-scripts --legacy-peer-deps

        # keytar pulls in node-addon-api 4.x, which initializes a static enum
        # member with -1. Newer clang rejects that out-of-range enum conversion
        # in a constant expression ("in-class initializer for static data member
        # is not a constant expression"), breaking keytar's node-gyp build.
        # Use a value inside the enum's range that Node-API never reports.
        for napi_h in $(find node_modules -path '*/node-addon-api/napi.h'); do
          substituteInPlace "$napi_h" \
            --replace-quiet 'static const napi_typedarray_type unknown_array_type = static_cast<napi_typedarray_type>(-1);' \
                      'static constexpr napi_typedarray_type unknown_array_type = static_cast<napi_typedarray_type>(15);'
        done

        patchShebangs node_modules

        # The root workspace's own preinstall/postinstall are driven by the build
        # itself (postinstall.ts skips the root dir), and npm rebuild would run
        # them here, recursing into the per-directory installs, so hide them for
        # the rebuild. Some dependencies also download binaries at install time,
        # which cannot work in the sandbox.
        root_pkg=0
        if [ -f build/npm/postinstall.ts ] && [ -f package.json ]; then
          cp package.json package.json.nix-orig
          jq 'del(.scripts.preinstall, .scripts.postinstall)' package.json.nix-orig > package.json
          root_pkg=1
        fi
        for pkg in foundry-local-sdk @vscode/ripgrep @vscode/ripgrep-universal @vscode/deviceid; do
          for pj in $(find node_modules -maxdepth 5 -path "*/$pkg/package.json"); do
            jq 'del(.scripts.preinstall, .scripts.install, .scripts.postinstall)' "$pj" > "$pj.nix-tmp"
            mv "$pj.nix-tmp" "$pj"
          done
        done

        # The macOS policy watcher sends `&updatedPolicies[0]` even when no
        # managed preferences exist, which leaves the vector empty (NotSet
        # policies are never collected). Taking the address of element 0 of an
        # empty vector is undefined behaviour, and libc++'s hardening turns it
        # into a trap, so the app died at startup in PolicyWatcher::Execute.
        # (VSCodium replaces this package with @vscodium/policy-watcher, hence
        # the loose path match.)
        for pw_cc in $(find node_modules -path '*/policy-watcher/src/macos/PolicyWatcher.cc'); do
          if grep -q '&updatedPolicies\[0\]' "$pw_cc"; then
            substituteInPlace "$pw_cc" \
              --replace-fail 'progress.Send(&updatedPolicies[0], updatedPolicies.size());' \
                             'progress.Send(updatedPolicies.data(), updatedPolicies.size());'
          fi
        done

        npm rebuild --legacy-peer-deps
        patchShebangs node_modules

        if [ "$root_pkg" = 1 ]; then
          mv package.json.nix-orig package.json
        fi
      '')
    ]
    ++ lib.optionals hostPlatform.isDarwin [
      cctools.libtool
      xcbuild
    ];

    strictDeps = true;

    env = {
      BUILD_DATE = commitInfo.committer.date;
      BUILD_SOURCEVERSION = commitInfo.sha;
      VSCODE_FORCE_INSTALL = "1";
      # prepare_vscode.sh / build.sh for linux.
      VSCODE_SKIP_NODE_VERSION_CHECK = "1";
      VSCODE_PUBLISH_COUNTER = "1";
      VSCODE_QUALITY = "stable";
      npm_install_command = "npm-install-script";
      PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "true";
      ELECTRON_SKIP_BINARY_DOWNLOAD = "true";
      NODE_OPTIONS = "--max-old-space-size=8192";
    };

    # Applied before `patches`, so our nix-specific adaptations land on top of
    # the branded tree. Branding (product.json, patches, announcements, …) is
    # entirely upstream prepare_vscode.sh; see vscodium-prepare.
    prePatch = lib.optionalString isVscodium vscodium-prepare;

    buildPhase = ''
      runHook preBuild

      mkdir -p "$TMPDIR/cache"
      cp -a "$npmDeps/_cacache" "$TMPDIR/cache/"
      chmod -R 700 "$TMPDIR/cache"
      export npm_config_cache="$TMPDIR/cache"
      export npm_config_offline="true"
      export npm_config_progress="false"
      export npm_config_legacy_peer_deps="true"

      mkdir -p "${cache-dir}/node-gyp/${electron.version}"
      echo 11 > "${cache-dir}/node-gyp/${electron.version}/installVersion"
      ln -s "${electron.headers}/include" "${cache-dir}/node-gyp/${electron.version}/include"

      mkdir -p "${cache-dir}/node-gyp/${nodejs.version}"
      echo 11 > "${cache-dir}/node-gyp/${nodejs.version}/installVersion"
      ln -s "${nodejs}/include" "${cache-dir}/node-gyp/${nodejs.version}/include"

      # build/.npmrc targets Node ${buildNodeHeadersVersion} for tree-sitter native addons.
      mkdir -p "${cache-dir}/node-gyp/${buildNodeHeadersVersion}"
      echo 11 > "${cache-dir}/node-gyp/${buildNodeHeadersVersion}/installVersion"
      ln -s "${build-node-headers}/include" "${cache-dir}/node-gyp/${buildNodeHeadersVersion}/include"

      # remote/.npmrc targets 24.22.1; reuse nixpkgs nodejs 24.x headers.
      # Do not set npm_config_nodedir globally: build/ tree-sitter must use Node 22 headers.
      mkdir -p "${cache-dir}/node-gyp/24.22.1"
      echo 11 > "${cache-dir}/node-gyp/24.22.1/installVersion"
      ln -sfn "${nodejs}/include" "${cache-dir}/node-gyp/24.22.1/include"

      # Use lockfiles fixed by npm-lockfile-fix (peer resolved/integrity fields).
      if [ -d "$npmDeps/locks" ]; then
        cp -rT "$npmDeps/locks" .
      fi

      # Align .npmrc electron target with nixpkgs electron_43-bin.
      substituteInPlace .npmrc \
        --replace-fail 'target="43.7.7"' 'target="${electron.version}"'

      electronCacheDir="${cache-dir}/electron/$(printf 'https://github.com/electron/electron/releases/download/v${electron.version}' | sha256sum | cut -f1 -d' ')"
      mkdir -p "$electronCacheDir"
      ln -s ${electron-dist-zip} "$electronCacheDir/electron-v${electron.version}-${platform}-${arch}.zip"

      # Satisfy @vscode/ripgrep / ripgrep-universal download checks with nixpkgs rg.
      mkdir -p "$TMPDIR/vscode-ripgrep-cache-placeholder"
      ln -sf ${ripgrep-tgz} "$TMPDIR"/vscode-ripgrep-cache-*/ripgrep-*.tar.gz 2>/dev/null || true
      for d in "$TMPDIR"/vscode-ripgrep-cache-*; do
        [ -d "$d" ] || continue
        ln -sfn ${ripgrep-tgz} "$d/rg.tar.gz"
      done
      # Also expose rg on PATH for any direct lookups.
      export PATH="${ripgrep}/bin:$PATH"

      ln -s ${vscode-extensions.ms-vscode.js-debug-companion.vsix} ./ms-vscode.js-debug-companion.vsix
      ln -s ${vscode-extensions.ms-vscode.js-debug.vsix} ./ms-vscode.js-debug.vsix
      ln -s ${vscode-extensions.ms-vscode.vscode-js-profile-table.vsix} ./ms-vscode.vscode-js-profile-table.vsix

      jq \
        --arg js_debug_companion_vsix_sha "$(sha256sum ./ms-vscode.js-debug-companion.vsix | cut -d' ' -f1)" \
        --arg js_debug_vsix_sha "$(sha256sum ./ms-vscode.js-debug.vsix | cut -d' ' -f1)" \
        --arg vscode_js_profile_table_vsix_sha "$(sha256sum ./ms-vscode.vscode-js-profile-table.vsix | cut -d' ' -f1)" \
        '.builtInExtensions |=
          map(if .name == "ms-vscode.js-debug-companion" then del(.repo) | .vsix = "./\(.name).vsix" | .sha256 = $js_debug_companion_vsix_sha
            elif .name == "ms-vscode.js-debug" then del(.repo) | .vsix = "./\(.name).vsix" | .sha256 = $js_debug_vsix_sha
            elif .name == "ms-vscode.vscode-js-profile-table" then del(.repo) | .vsix = "./\(.name).vsix" | .sha256 = $vscode_js_profile_table_vsix_sha
            else . end)' product.json > product.json.tmp && mv product.json.tmp product.json

      # Skip electron artifact checksums when using nixpkgs' zip.
      if [ -f build/lib/electron.ts ]; then
        substituteInPlace build/lib/electron.ts \
          --replace-fail 'validateChecksum: true' 'validateChecksum: false' || true
      fi

      # Satisfy ensureElectronTypes() offline (checksum-verified against electron.txt).
      mkdir -p .build/typings
      cp ${electron-d-ts} .build/typings/electron.d.ts

      # preinstall.ts runs before every npm rebuild and installs the Electron
      # headers through build/npm/gyp's own node-gyp, whose path it hardcodes, so
      # that workspace has to be installed first.
      if [ -f build/npm/gyp/package-lock.json ]; then
        (cd build/npm/gyp && npm ci --ignore-scripts && patchShebangs node_modules || true)
      fi

      # Points the rebuilds that honour it at nixpkgs' node-gyp.
      export npm_config_node_gyp="${lib.getExe node-gyp}"

      # build/npm/postinstall.ts skips the root workspace (it assumes the root
      # install already ran its scripts), so run the same script here as well;
      # otherwise root's native modules (policy-watcher, native-keymap, ...)
      # stay unbuilt and the app dies at startup looking for their .node files.
      npm-install-script
      patchShebangs node_modules build/node_modules || true

      node build/npm/postinstall.ts

      patchShebangs node_modules build/node_modules || true

      # undo_telemetry.sh, at the point upstream runs it: after the dependency
      # install, over the whole tree, so vendored code is covered too.
      while IFS= read -r telemetry_file; do
        sed -i -E 's|//[^/]+\.data\.microsoft\.com|//0\.0\.0\.0|g' "$telemetry_file"
      done < <(${ripgrep}/bin/rg --no-ignore --hidden -l '\.data\.microsoft\.com' . || true)

      if [ -f node_modules/@vscode/gulp-electron/src/download.js ]; then
        substituteInPlace node_modules/@vscode/gulp-electron/src/download.js \
          --replace-fail 'let downloadOpts = {' 'let downloadOpts = { unsafelyDisableChecksums: true,' || true
      fi

      ${lib.optionalString isVscodium ''
        # Upstream VSCodium's gulp patch splits compiling (prepack) from
        # packaging (packing) so desktop and remote server share the output.
        npm run gulp -- vscode-min-prepack

        # Remove the Windows-only debugger binaries from the mac/linux package.
        rm -f .build/extensions/ms-vscode.js-debug/src/win32-app-container-tokens.*.node

        # Group Policy / MDM definitions; the packaging below picks them up from
        # .build/policies/${platform}.
        npm run copy-policy-dto --prefix build
        node build/lib/policies/policyGenerator.ts build/lib/policies/policyData.jsonc ${platform}

        # The reh gulp task fetches Node from nodejs.org unless this directory is
        # already populated; seed it with nixpkgs' Node to stay offline.
        # Copy (don't hardlink) so the packaged server owns a private writable binary.
        node_version=$(sed -nE 's/^target="?([^"]+)"?$/\1/p' remote/.npmrc | head -1)
        node_seed=".build/node/v$node_version/${platform}-${arch}"
        mkdir -p "$node_seed"
        cp --remove-destination --no-preserve=mode ${nodejs}/bin/node "$node_seed/node"
        chmod u+w,a+x "$node_seed/node"

        npm run gulp -- vscode-${platform}-${arch}-min-packing

        # Remote server and its web variant, packaged from the same sources.
        npm run gulp -- vscode-reh-${platform}-${arch}-min-packing
        npm run gulp -- vscode-reh-web-${platform}-${arch}-min-packing
      ''}
      ${lib.optionalString (!isVscodium) ''
        # Group Policy / MDM definitions; the packaging below picks them up from
        # .build/policies/${platform}.
        npm run copy-policy-dto --prefix build
        node build/lib/policies/policyGenerator.ts build/lib/policies/policyData.jsonc ${platform}

        # The reh gulp task fetches Node from nodejs.org unless this directory is
        # already populated; seed it with nixpkgs' Node to stay offline.
        # Copy (don't hardlink) so the packaged server owns a private writable binary.
        node_version=$(sed -nE 's/^target="?([^"]+)"?$/\1/p' remote/.npmrc | head -1)
        node_seed=".build/node/v$node_version/${platform}-${arch}"
        mkdir -p "$node_seed"
        cp --remove-destination --no-preserve=mode ${nodejs}/bin/node "$node_seed/node"
        chmod u+w,a+x "$node_seed/node"

        # Plain upstream gulp tasks: compile and package in one pass.
        npm run gulp -- vscode-${platform}-${arch}-min

        # Remote server and its web variant, packaged from the same sources.
        npm run gulp -- vscode-reh-${platform}-${arch}-min
        npm run gulp -- vscode-reh-web-${platform}-${arch}-min
      ''}
      mkdir -p "$reh/libexec"
      mv "../vscode-reh-${platform}-${arch}" "$reh/libexec/${serverName}"
      mv "../vscode-reh-web-${platform}-${arch}" "$reh/libexec/${serverName}-web"
    ''
    + lib.optionalString hostPlatform.isDarwin ''
      mv "../VSCode-${platform}-${arch}/${appBundleName}" $out
    ''
    + lib.optionalString hostPlatform.isLinux ''
      mv "../VSCode-${platform}-${arch}" $out
    ''
    + ''
      runHook postBuild
    '';

    # Avoid stdenv phases that assume a normal install layout.
    dontInstall = true;
  });
in
(buildVscode {
  inherit
    commandLineArgs
    useVSCodeRipgrep
    pname
    ;

  inherit (vscodium-build) version;
  vscodeVersion = vscodeTag;

  executableName = if isVscodium then "codium" else "code";
  # VSCodium's 00-binary-fix-name.patch renames the launcher from bin/code to
  # bin/${applicationName}. Upstream darwin uses bin/code, Linux uses
  # bin/${applicationName} (code-oss).
  sourceExecutableName =
    if isVscodium then "codium" else (if hostPlatform.isDarwin then "code" else "code-oss");
  longName = if isVscodium then "VSCodium" else "Code - OSS";
  shortName = if isVscodium then "vscodium" else "Code - OSS";
  libraryName = "vscode";
  iconName = if isVscodium then "vscodium" else "vscode";

  src = vscodium-build;
  sourceRoot = "";

  tests = { };
  # VSCodium publishes its own release tags (1.143.17232), which lag the vscode
  # tag in `src`. A plain `nix-update` would move vscode ahead of the branding
  # and patch set, so updates must bump `vscodiumTag`, the vscode tag, the
  # Electron major and the npm-deps hashes together.
  updateScript = null;

  meta = {
    inherit description;
    mainProgram = if isVscodium then "codium" else "code";
    longDescription =
      if isVscodium then
        ''
          VSCodium-branded build of Microsoft's MIT-licensed vscode sources, compiled
          in this repository instead of using the upstream binary release.
        ''
      else
        ''
          Upstream microsoft/vscode (Code - OSS) sources, compiled in this
          repository instead of using the upstream binary release.
        '';
    homepage =
      if isVscodium then
        "https://github.com/VSCodium/vscodium"
      else
        "https://github.com/microsoft/vscode";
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
    postFixup =
      (old.postFixup or "")
      + ''
        # Ship the locally built remote server, so Remote-SSH, dev containers and
        # `codium serve-web` work without downloading a server at runtime.
        # autoPatchelfPostFixup runs after this attribute hook: keep the tree
        # writable, and point the packaged Node at nixpkgs' binary (symlink is
        # skipped by auto-patchelf and already has the correct RPATH/libs).
        mkdir -p "$out/libexec" "$out/bin"
        cp -R --no-preserve=mode ${vscodium-build.reh}/libexec/. "$out/libexec/"
        chmod -R u+w "$out/libexec"
        for n in "$out/libexec"/*/node; do
          if [ -e "$n" ]; then
            rm -f "$n"
            ln -s ${nodejs}/bin/node "$n"
          fi
        done
        ln -sfn "$out/libexec/${serverName}/bin/${serverName}" "$out/bin/${serverName}"
        ln -sfn "$out/libexec/${serverName}-web/bin/${serverName}" "$out/bin/${serverName}-web"
      ''
      + lib.optionalString (!isVscodium) ''
        # The copy above does not preserve the executable bit on the server launchers.
        for b in "$out/libexec"/*/bin/*; do
          if [ -f "$b" ]; then
            chmod +x "$b"
          fi
        done
      ''
      + lib.optionalString hostPlatform.isDarwin ''
        # fixup's strip leaves the launcher with an embedded signature that declares
        # resources the bundle no longer has, so launchd refuses to start the app
        # (no window, no crash report). Re-sign the bundle ad hoc afterwards.
        chmod -R u+w "$out/Applications/${appBundleName}"
        # generic.nix symlinks vscode's bundled ripgrep to nixpkgs, and codesign
        # rejects symlinks escaping the bundle, so materialize the target first.
        rg_link=$(find "$out/Applications/${appBundleName}" -type l -name rg | head -1)
        if [ -n "$rg_link" ]; then
          rm "$rg_link"
          cp ${ripgrep}/bin/rg "$rg_link"
          chmod +x "$rg_link"
        fi
        /usr/bin/codesign --force --deep --sign - "$out/Applications/${appBundleName}"
      '';
  })
