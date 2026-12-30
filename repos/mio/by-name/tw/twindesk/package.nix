{
  pkgs,
  fetchFromGitHub,
  nix-update,
  writeShellApplication,
}:
let
  version = "3.6.5";
  src = fetchFromGitHub {
    owner = "InukaAsith";
    repo = "TwinDesk";
    tag = "v${version}";
    hash = "sha256-6GmGS44BJZUD89DIuzRo17cwMhONGBQ0M3bcIIqi4dI=";
  };

  updateScript = writeShellApplication {
    name = "update-twindesk";
    runtimeInputs = [
      nix-update
      pkgs.coreutils
      pkgs.gnused
      pkgs.git
      pkgs.nix
    ];
    text = ''
      ${pkgs.lib.getExe nix-update} --flake --src-only \
        --version-regex '^v([0-9]+[.][0-9]+[.][0-9]+)$' \
        --override-filename by-name/tw/twindesk/package.nix twindesk "$@"

      # nix-update does not know about the npm dependency lock, so refresh the
      # npmDeps hash after the source bump.
      repo=$(git rev-parse --show-toplevel)
      pkg="$repo/by-name/tw/twindesk/package.nix"
      cd "$repo"
      # shellcheck disable=SC2016
      build_log=$(nix build --impure --no-link --expr '
        let
          flake = builtins.getFlake (toString ./.);
          pkgs = import flake.inputs.nixpkgs.outPath { };
          src = flake.legacyPackages.''${builtins.currentSystem}.twindesk.src;
        in
        pkgs.fetchNpmDeps {
          inherit src;
          postPatch = "cp mac/package-lock.json package-lock.json";
          hash = pkgs.lib.fakeHash;
        }
      ' 2>&1 || true)
      npm_hash=$(printf '%s\n' "$build_log" | sed -nE 's/^ *got: *(sha256-[^ ]+)$/\1/p' | head -n 1)
      if [ -z "$npm_hash" ]; then
        echo "twindesk: could not determine the npm dependency hash; set npmDeps hash by hand" >&2
        exit 1
      fi
      sed -i -E "s|^      hash = \"sha256-.*\";|      hash = \"$npm_hash\";|" "$pkg"
    '';
  };

  # Upstream only supports Linux, so the macOS app is built here.
  meta = with pkgs.lib; {
    description = "All your computers and your phone, working as one desk";
    homepage = "https://github.com/InukaAsith/TwinDesk";
    license = licenses.gpl3Only;
    platforms = platforms.darwin ++ platforms.linux;
  };
in
if pkgs.stdenv.hostPlatform.isDarwin then
  let
    arch = if pkgs.stdenv.hostPlatform.isAarch64 then "arm64" else "x64";
    electron = pkgs.electron_44;
    # The macOS SDK in nixpkgs cannot run without the host's codesign.
    codesignWrapper = writeShellApplication {
      name = "codesign";
      text = ''exec /usr/bin/codesign "$@"'';
    };
  in
  pkgs.stdenv.mkDerivation {
    pname = "twindesk";
    inherit version src meta;

    patches = [ ./remove-update-checker.patch ];

    # Upstream's mac/build-app.sh signs the bundle with the host codesign.
    __noChroot = true;
    dontFixup = true;

    npmDeps = pkgs.fetchNpmDeps {
      inherit src;
      postPatch = "cp mac/package-lock.json package-lock.json";
      hash = "sha256-cybRgCZCTyg9QB8aeX+n24Ygg/YfnwGqZZGRWcC8XMA=";
    };

    nativeBuildInputs = [
      pkgs.nodejs_22
      pkgs.npmHooks.npmConfigHook
      pkgs.swift
      pkgs.clang
      pkgs.rsync
      pkgs.coreutils
      pkgs.android-tools
      pkgs.unzip
      codesignWrapper
    ];

    buildInputs = [
      pkgs.apple-sdk_14
      pkgs.sqlite.dev
    ];

    env = {
      ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
      ELECTRON_VERSION = electron.version;
      CPATH = "${pkgs.sqlite.dev}/include";
      C_INCLUDE_PATH = "${pkgs.sqlite.dev}/include";
      CPLUS_INCLUDE_PATH = "${pkgs.sqlite.dev}/include";
      SQLITE_INCLUDE = "${pkgs.sqlite.dev}/include";
    };

    postPatch = ''
      # npmConfigHook installs at the source root, but the app lives in mac/.
      cp mac/package.json mac/package-lock.json .

      # The SDK in nixpkgs has no sqlite3 module map, which the Swift helper needs.
      REAL_SDK=$(readlink -f ${pkgs.apple-sdk_14}/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk)
      COMBINED_SDK="$PWD/combined-sdk"
      cp -rs "$REAL_SDK" "$COMBINED_SDK"
      chmod -R u+w "$COMBINED_SDK/usr/include"
      cat > "$COMBINED_SDK/usr/include/SQLite3.modulemap" <<'EOF'
      module SQLite3 [system] {
        header "sqlite3.h"
        export *
      }
      EOF
      ln -sf ${pkgs.sqlite.dev}/include/sqlite3.h "$COMBINED_SDK/usr/include/sqlite3.h"
      ln -sf ${pkgs.sqlite.dev}/include/sqlite3ext.h "$COMBINED_SDK/usr/include/sqlite3ext.h"

      # build-app.sh fetches adb and Electron over the network; give it both.
      mkdir -p mac/vendor/adb "$PWD/electron-zip"
      cp ${pkgs.android-tools}/bin/adb mac/vendor/adb/adb
      chmod +x mac/vendor/adb/adb
      ln -s ${electron.src} "$PWD/electron-zip/electron-v${electron.version}-darwin-${arch}.zip"

      # Take the Electron version and the local zip from the build, not from npm.
      grep -q '^EV=' mac/build-app.sh
      sed -i 's|^EV=.*|EV="''${ELECTRON_VERSION}"|' mac/build-app.sh
      sed -i 's#--no-prune --asar=false#--electron-zip-dir="$ELECTRON_ZIP_DIR" --no-prune --asar=false#' mac/build-app.sh
      grep -q 'electron-zip-dir=' mac/build-app.sh
    '';

    buildPhase = ''
      runHook preBuild
      export SDKROOT="$PWD/combined-sdk"
      export ELECTRON_ZIP_DIR="$PWD/electron-zip"
      ln -sfn ../node_modules mac/node_modules
      cd mac
      ./build-app.sh ${arch}
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -R dist/TwinDesk.app $out/Applications/
      runHook postInstall
    '';

    passthru.updateScript = updateScript;
  }
else
  let
    upstream = (import "${src}/flake.nix").outputs {
      self = src.outPath;
      nixpkgs = {
        inherit (pkgs) lib;
        outPath = pkgs.path;
      };
    };
    system = pkgs.stdenv.hostPlatform.system;
    package = (upstream.packages.${system} or upstream.packages.x86_64-linux).twindesk;
  in
  package.overrideAttrs (old: {
    inherit version src;
    patches = (old.patches or [ ]) ++ [ ./remove-update-checker.patch ];
    passthru.updateScript = updateScript;
  })
