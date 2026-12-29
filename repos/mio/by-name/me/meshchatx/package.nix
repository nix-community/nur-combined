# MeshChatX: Reticulum mesh chat client, built from source.
#
# The canonical repository is served over Reticulum (rngit). This package pins
# the release tag from that rns:// remote with the repository's fetchrns fetcher.
# It builds the web frontend, packages the Python backend as the headless web
# application (`meshchatx --headless --host 127.0.0.1`), and builds the Wails v3
# Linux desktop shell (`meshchatx-desktop`). The retired Electron wrapper and
# the Android app are not built here.
{
  lib,
  stdenv,
  pkgs,
  buildGoModule,
  wails3,
  symlinkJoin,
  fetchurl,
  fetchPypi,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpm,
  nodejs_24,
  go,
  tinygo,
  python3,
  fetchrns,
  writeShellApplication,
  nix,
  git,
}:

let
  version = "4.13.0";

  src = fetchrns {
    name = "source";
    url = "rns://06a54b505bb67b25ef3f8097e8001edc/public/MeshChatX";
    tag = "v${version}";
    hash = "sha256-ldx4cmXfYPDN0CAQDn/tYOpThO4fQWG+JfeBJeT3JhU=";
  };

  # The frontend prebuild script normally downloads these two files. Pin them
  # here so the build has no network access.
  micronParserWasm = fetchurl {
    url = "https://github.com/Quad4-Software/Micron-Parser-Go/releases/download/v1.3.0/micron-parser-go.wasm";
    hash = "sha256-u+bJBOFVhCmLGsLSMiylenClJyjBgG/bbQ9T3MPLs3Q=";
  };
  micronParserWasmExec = fetchurl {
    url = "https://raw.githubusercontent.com/golang/go/go1.26.2/lib/wasm/wasm_exec.js";
    hash = "sha256-DJSfSZb5qJaY5LXFht4yJJw7abe6rbZNIgBzzASsuhQ=";
  };

  # Cargo 1.100 puts build-script output in build/<package>/<hash>/out, but
  # the nixpkgs wasmtime postInstall still looks for build/<package>-<hash>/out.
  fixedWasmtime = pkgs.wasmtime.overrideAttrs (old: {
    postInstall =
      lib.replaceStrings
        [
          "cp -r target/${pkgs.stdenv.hostPlatform.rust.cargoShortTarget}/release/build/wasmtime-c-api-impl-*/out/include $dev/include"
        ]
        [
          ''
            cp -r target/${pkgs.stdenv.hostPlatform.rust.cargoShortTarget}/release/build/wasmtime-c-api-impl/*/out/include "$dev/include"
          ''
        ]
        old.postInstall;
  });

  frontend = stdenv.mkDerivation (finalAttrs: {
    pname = "meshchatx-frontend";
    inherit version src;

    pnpmDeps = fetchPnpmDeps {
      inherit (finalAttrs) pname version src;
      fetcherVersion = 4;
      hash = "sha256-QrNj7hszPa4PKj9mmOAbAhRR8D21Y8w6GCFFktrjeaE=";
    };

    nativeBuildInputs = [
      pnpmConfigHook
      pnpm
      nodejs_24
      go
      tinygo
      python3
    ];

    env = {
      MESHCHATX_OFFLINE_BUILD = "1";
      NPM_CONFIG_MANAGE_PACKAGE_MANAGER_VERSIONS = "false";
      ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
      CI = "true";
      GOTOOLCHAIN = "local";
      GOPROXY = "off";
    };

    postPatch = ''
      mkdir -p meshchatx/src/frontend/public/vendor/micron-parser-go
      cp ${micronParserWasm} meshchatx/src/frontend/public/vendor/micron-parser-go/micron-parser-go.wasm
      cp ${micronParserWasmExec} meshchatx/src/frontend/public/vendor/micron-parser-go/wasm_exec.js
    '';

    preBuild = ''
      export HOME=$TMPDIR/home
      export GOCACHE=$TMPDIR/go-cache
      mkdir -p "$HOME" "$GOCACHE"
      export TINYGO=${tinygo}/bin/tinygo
      export VISUALISER_GO_WASM_EXEC=${tinygo}/share/tinygo/targets/wasm_exec.js
      export GEO_GO_WASM_EXEC=${tinygo}/share/tinygo/targets/wasm_exec.js

      # The offline path of copy-bergamot-wasm only checks for these files;
      # copy them from the installed npm dependency first.
      mkdir -p meshchatx/src/frontend/public/vendor/bergamot
      cp node_modules/@browsermt/bergamot-translator/worker/bergamot-translator-worker.js \
         node_modules/@browsermt/bergamot-translator/worker/bergamot-translator-worker.wasm \
         node_modules/@browsermt/bergamot-translator/worker/translator-worker.js \
         meshchatx/src/frontend/public/vendor/bergamot/
    '';

    buildPhase = ''
      runHook preBuild
      pnpm run build-frontend
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/public"
      cp -r meshchatx/public/. "$out/public/"
      cp meshchatx/src/backend/data/map/starter_world.mbtiles "$out/starter_world.mbtiles"
      runHook postInstall
    '';
  });

  python = python3.override {
    self = python;
    packageOverrides = self: super: {
      wasmtime = super.wasmtime.override {
        pkgs = pkgs // {
          wasmtime = fixedWasmtime;
        };
      };

      landlockpy = self.buildPythonPackage rec {
        pname = "landlockpy";
        version = "0.2.1";
        pyproject = true;
        src = fetchPypi {
          inherit pname version;
          hash = "sha256-H91AcTbnz/5DPDfaSvnpiNzxedsBfXreD6ZU0jfO5QM=";
        };
        build-system = [ self.hatchling ];
        doCheck = false;
      };

      seccompy = self.buildPythonPackage rec {
        pname = "seccompy";
        version = "0.2.0";
        pyproject = true;
        src = fetchPypi {
          inherit pname version;
          hash = "sha256-lmMkikM7t4z7fP27b+SY3a4j/yvcG0zZ0nd+4RSJJNk=";
        };
        build-system = [ self.hatchling ];
        doCheck = false;
      };

      cborx = self.buildPythonPackage rec {
        pname = "cborx";
        version = "0.2.6";
        pyproject = true;
        src = fetchPypi {
          inherit pname version;
          hash = "sha256-YmRIRZPM3i5wI2WQgvMv1xcAVs5vws5MFEhpfmiG1Sk=";
        };
        build-system = [
          self.setuptools
          self.cython
        ];
        doCheck = false;
      };
    };
  };
  pythonApp = python.pkgs.buildPythonApplication (finalAttrs: {
    pname = "reticulum-meshchatx";
    inherit version src;

    pyproject = true;

    build-system = [
      python.pkgs.setuptools
      python.pkgs.wheel
    ];

    dependencies = with python.pkgs; [
      aiohttp
      aioquic
      lxmf
      psutil
      pyserial
      rns
      websockets
      bcrypt
      aiohttp-session
      packaging
      cryptography
      pycparser
      audioop-lts
      lxst
      miniaudio
      cborx
      wasmtime
      bleak
      httpx
      h2
      landlockpy
      seccompy
    ];

    preBuild = ''
      mkdir -p meshchatx/public meshchatx/src/backend/data/map
      cp -r ${frontend}/public/. meshchatx/public/
      cp ${frontend}/starter_world.mbtiles meshchatx/src/backend/data/map/starter_world.mbtiles
    '';

    # The test suite needs network access, Reticulum peers, and GUI tooling.
    doCheck = false;

    passthru = {
      # Exposed so updateScript can refresh the pnpm lockfile hash without
      # building the whole application.
      pnpmDeps = frontend.pnpmDeps;
      updateScript = writeShellApplication {
        name = "update-meshchatx";
        runtimeInputs = [
          python3
          nix
          git
          pkgs.cacert
        ];
        text = ''
          export SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
          export UPDATE_NIX_ATTR_PATH=meshchatx
          exec ${python3}/bin/python3 ${./update.py} "$@"
        '';
      };
    };

    meta = {
      description = "Reticulum mesh network communications client";
      longDescription = ''
        MeshChatX is an all-in-one Reticulum client built with a Python backend
        and a web frontend. This package provides the headless web application
        (`meshchatx --headless --host 127.0.0.1`) and the Wails v3 Linux
        desktop application (`meshchatx-desktop`). The Android app is not
        included.

        The source is fetched from the canonical rngit repository over Reticulum
        using this repository's fetchrns fetcher.
      '';
      homepage = "https://meshchatx.com/";
      changelog = "https://github.com/Quad4-Software/MeshChatX/blob/v${version}/CHANGELOG.md";
      license = [
        lib.licenses.bsd0
        lib.licenses.mit
      ];
      mainProgram = "meshchatx";
      platforms = lib.platforms.linux;
      sourceProvenance = [ lib.sourceTypes.fromSource ];
    };
  });

  # The upstream desktop shell is Wails v3 on Linux (GTK 4 + WebKitGTK 6.0).
  # Its Linux build task uses these production flags and bundles the frozen
  # Python backend; here the backend wrapper points at the Nix Python app.
  desktop = buildGoModule {
    pname = "meshchatx-desktop";
    inherit version;
    src = src;
    sourceRoot = "${src.name}/desktop";

    vendorHash = "sha256-LtuB+14Ua3vmcg+2LkKWZSJmCjWALTD2zE15ygpcy4A=";

    nativeBuildInputs = [ wails3 ];

    subPackages = [ "." ];
    tags = [ "production" ];
    ldflags = [
      "-s"
      "-w"
    ];

    env.CGO_ENABLED = "1";

    # Upstream's Linux build task runs `go build`; the Go tests bind loopback
    # listeners and spawn processes, which the Nix sandbox blocks.
    doCheck = false;

    postInstall = ''
      mv $out/bin/desktop $out/bin/meshchatx-desktop
      mkdir -p $out/lib/reticulum-meshchatx/backend
      ln -s ${pythonApp}/bin/meshchatx $out/lib/reticulum-meshchatx/backend/ReticulumMeshChatX
      install -Dm644 build/linux/meshchatx-desktop.desktop $out/share/applications/meshchatx-desktop.desktop
      install -Dm644 build/appicon.png $out/share/icons/hicolor/128x128/apps/meshchatx.png
    '';

    meta = {
      description = "Wails v3 desktop shell for MeshChatX";
      homepage = "https://meshchatx.com/";
      license = [
        lib.licenses.bsd0
        lib.licenses.mit
      ];
      mainProgram = "meshchatx-desktop";
      platforms = lib.platforms.linux;
      sourceProvenance = [ lib.sourceTypes.fromSource ];
    };
  };
in
symlinkJoin {
  name = "reticulum-meshchatx-${version}";
  paths = [
    pythonApp
    desktop
  ];
  passthru = pythonApp.passthru // {
    inherit desktop src;
    pnpmDeps = frontend.pnpmDeps;
  };
  meta = pythonApp.meta;
}
