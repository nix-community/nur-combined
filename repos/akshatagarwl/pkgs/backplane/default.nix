/**
  Backplane (https://github.com/BackplaneWorks/Backplane, MIT): a workspace for
  agentic hardware development, where agents edit KiCad and CAD files while you
  inspect boards, schematics and 3D models live.

  Built from source: the hub, the guard, the desktop client and the dictation
  helper, each its own Cargo workspace. Left out for now: the embedded Chromium
  (the `cef` feature; the Browser tab falls back to frames from the hub), the
  bun-built browser helper and the OpenCascade STEP mesher (FreeCAD covers it).

  Telemetry: upstream compiles its endpoint and key in only in its release
  workflow, so this build has none and sends nothing. Updates: the launchers set
  BACKPLANE_NO_UPDATE=1. With no release build folders around it, the desktop
  app starts the hub beside itself instead of under the self-updating guard.
  The hub listens on loopback and on the tailnet, where a pairing token guards it.

  macOS only for now: the Linux client also needs X11, Wayland, Vulkan and ALSA.
*/
{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  makeBinaryWrapper,
  cmake,
  pkg-config,
  perl,
  python3,
  openssl,
}: let
  version = "0.17.2";
  commit = "78bbeb5959e2e8b384a037d3cb0e093ab8427797";

  src = fetchFromGitHub {
    owner = "BackplaneWorks";
    repo = "Backplane";
    tag = "v${version}";
    hash = "sha256-6AdkzGpYKBv+nVZD+z88E+rw3sbPCiQMjtwqVZNHPgM=";
  };

  # One derivation per Cargo workspace: each has its own Cargo.lock.
  component = {
    name,
    cargoHash,
    cargoBuildFlags ? [],
    buildFeatures ? [],
  }:
    rustPlatform.buildRustPackage {
      pname = "backplane-${name}";
      inherit version src cargoHash cargoBuildFlags buildFeatures;
      cargoRoot = "native/${name}";
      buildAndTestSubdir = "native/${name}";

      nativeBuildInputs = [cmake pkg-config perl python3];
      buildInputs = [openssl];
      dontUseCmakeConfigure = true;

      # Match upstream's release workflow, which stamps the tag into each crate.
      postPatch = ''
        sed -i '0,/^version = ".*"$/s//version = "${version}"/' native/${name}/Cargo.toml
      '';
      env = {
        BACKPLANE_COMMIT = builtins.substring 0 7 commit;
        MACOSX_DEPLOYMENT_TARGET = "13.0";
      };

      # Upstream runs these suites against live agents, KiCad and the network.
      doCheck = false;
    };

  hub = component {
    name = "host";
    cargoHash = "sha256-NQ1lXzKZAkRuTyau3a5V8wKqU5d4F0SQ2kM+bFwWJUU=";
    cargoBuildFlags = ["--bin" "backplane-hub" "--bin" "bp-sh"];
  };
  client = component {
    name = "gpui";
    cargoHash = "sha256-aEkjdmQn72yk4OflbL8sDgVf2WdYowSD9DZap+P9rLE=";
  };
  guard = component {
    name = "guard";
    cargoHash = "sha256-EriYEFl1M2tMCQu0Rqh1ogpCW8BSEZjJH4lVebsuw90=";
  };
  voice = component {
    name = "voice";
    cargoHash = "sha256-bGEiP9wZKh53PJAljbH8qZDLQheByWPb3b6cVwqybeo=";
    cargoBuildFlags = ["--bin" "backplane-voice"];
  };
in
  stdenv.mkDerivation {
    pname = "backplane";
    inherit version src;

    nativeBuildInputs = [makeBinaryWrapper python3];

    dontConfigure = true;
    dontBuild = true;

    # The programs find each other and assets/ beside themselves, as in a release.
    installPhase =
      ''
        runHook preInstall

        lib=$out/libexec/backplane
        mkdir -p $lib $out/bin
        cp ${hub}/bin/backplane-hub ${hub}/bin/bp-sh $lib/
        cp ${client}/bin/backplane-gpui $lib/
        cp ${guard}/bin/backplane $lib/
        cp ${voice}/bin/backplane-voice $lib/
        cp native/voice/vad/silero_vad.onnx $lib/
        cp -r assets $lib/assets
        python3 scripts/kistack.py build $lib/kistack
        echo ${commit} > $lib/COMMIT

        makeWrapper $lib/backplane $out/bin/backplane --set BACKPLANE_NO_UPDATE 1
        makeWrapper $lib/backplane-gpui $out/bin/backplane-app --set BACKPLANE_NO_UPDATE 1
      ''
      + lib.optionalString stdenv.hostPlatform.isDarwin ''
        app=$out/Applications/Backplane.app/Contents
        mkdir -p $app/MacOS $app/Resources
        makeWrapper $lib/backplane-gpui $app/MacOS/Backplane --set BACKPLANE_NO_UPDATE 1
        cp assets/icon/backplane-desktop-512.png $app/Resources/Backplane.png
        sed -n '/^cat > "\$A\/Info.plist" <<P$/,/^P$/p' scripts/mac-app.sh \
          | sed '1d;$d' \
          | sed 's/''${V%%-\*}/${version}/; s/\$V/${version}/' \
          > $app/Info.plist
        substituteInPlace $app/Info.plist \
          --replace-fail '<key>CFBundleIconFile</key><string>Backplane</string>' \
                         '<key>CFBundleIconFile</key><string>Backplane.png</string>'
      ''
      + ''
        runHook postInstall
      '';

    passthru = {inherit hub client guard voice;};

    meta = {
      description = "Workspace for agentic hardware development with live KiCad and CAD viewers";
      homepage = "https://github.com/BackplaneWorks/Backplane";
      changelog = "https://github.com/BackplaneWorks/Backplane/releases/tag/v${version}";
      license = lib.licenses.mit;
      mainProgram = "backplane-app";
      maintainers = with lib.maintainers; [akshatagarwl];
      platforms = ["aarch64-darwin"];
    };
  }
