{
  lib,
  buildMozillaMach,
  fetchFromGitHub,
  git,
  libdbusmenu-gtk3 ? null,
  thunderbird-153-unwrapped,
  stdenv,
  fetchhg,
  cacert,
  coreutils,
  aria2,
  gawk,
  mercurial,
  writers,
  nix-prefetch-hg,
  nix,
  writeShellApplication,
  writeText,
}:

let
  betterbirdVersion = "153.9.0esr-bb15";
  majVer = lib.versions.major betterbirdVersion;

  thunderbird-unwrapped = thunderbird-153-unwrapped;

  betterbird-patches = fetchFromGitHub {
    owner = "Betterbird";
    repo = "thunderbird-patches";
    rev = betterbirdVersion;
    hash = "sha256-o4ZtGkJQLsg51A1Ute7wjTZ0OzatBlEyYTfVqnzQI8Y=";
  };

  # Fetch and extract comm subdirectory
  comm-source = fetchhg {
    name = "comm-source";
    url = "https://hg.mozilla.org/releases/comm-esr${majVer}";
    rev = "4ece9c6f78bcb06ca1215873994a5cae37b7685b";
    hash = "sha256-uBNdvfINQFc5ryEurEeF0EW5R3rediuYwFvwQXzGpb0=";
  };

  fetchMozillaSource = writeShellApplication {
    name = "fetch-mozilla-source";
    runtimeInputs = [
      coreutils
      aria2
      gawk
      mercurial
    ];
    text = builtins.readFile ./fetch-mozilla-source.sh;
  };

  updatePackage = writers.writePython3Bin "update-betterbird" {
    libraries = (p: [ p.requests ]);
    flakeIgnore = [ "E501" ];
    makeWrapperArgs = [
      "--prefix"
      "PATH"
      ":"
      (lib.makeBinPath [
        nix
        nix-prefetch-hg
        fetchMozillaSource
      ])
    ];
  } ./update.py;
  updateScript = writeShellApplication {
    name = "update-betterbird";
    runtimeInputs = [
      updatePackage
      git
    ];
    text = ''
      repo_root=$(git rev-parse --show-toplevel)
      exec update-betterbird "$repo_root/by-name/be/betterbird-unwrapped"
    '';
  };
in
(
  (buildMozillaMach {
    pname = "betterbird";
    version = betterbirdVersion;

    updateScript = updateScript;

    # Keep binaryName as "thunderbird" so --with-app-name=thunderbird is passed
    # The betterbird patches change the BINARY variable to "betterbird" while keeping MOZ_APP_NAME=thunderbird
    applicationName = "Betterbird";
    binaryName = "thunderbird";
    finalBinaryName = "betterbird";
    distributionId = if stdenv.hostPlatform.isDarwin then "eu.betterbird" else "org.nixos";
    application = "comm/mail";
    branding = "comm/mail/branding/betterbird";
    inherit (thunderbird-unwrapped) extraPatches;

    src =
      (fetchhg {
        name = "mozilla-source";
        url = "https://hg.mozilla.org/releases/mozilla-esr${majVer}";
        rev = "f358a201fbf6d2eac0fbb60c7b3cc5a44a864fc2";
        hash = "sha256-S2PI99K5z3PM/xu55xiKz1il2ketntSyqU9BBZCcERs=";
      }).overrideAttrs
        (_: {
          nativeBuildInputs = [ fetchMozillaSource ];
          builder = writeText "fetch-mozilla-source-builder.sh" ''
            export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
            fetch-mozilla-source "$url" "$rev" "$out"
          '';
        });

    unpackPhase = ''
      runHook preUnpack

      mozillaDir="$PWD/mozillaDir"
      # --no-preserve=mode doesn't work because it also removes executable bit
      cp -r -T "$src" "$mozillaDir"
      chmod +w "$mozillaDir"
      cp -r -T ${comm-source} "$mozillaDir/comm"
      chmod +w -R "$mozillaDir"

      # Change into the source directory
      cd "$mozillaDir"

      # Set sourceRoot for the build
      sourceRoot="$mozillaDir"

      runHook postUnpack
    '';

    extraPostPatch = thunderbird-unwrapped.extraPostPatch or "" + /* bash */ ''
      echo "extraPostPatch START"
      declare bb_patches="$(mktemp -d --suffix=_bb_patches)"
      cp -r -T --no-preserve=mode "${betterbird-patches}/${majVer}" "$bb_patches"

      function trim_var() {
          declare -n var_ref="$1"
          # remove leading whitespace characters
          var_ref="''${var_ref#"''${var_ref%%[![:space:]]*}"}"
          # remove trailing whitespace characters
          var_ref="''${var_ref%"''${var_ref##*[![:space:]]}"}"
      }

      function applyPatches() {
        declare seriesFileName="$1" srcRoot="$2"
        declare seriesFilePath="${betterbird-patches}/${majVer}/$seriesFileName"
        declare -a patchLines=()
        mapfile -t patchLines <"$seriesFilePath"
        declare patchLine=""
        for patchLine in "''${patchLines[@]}"; do
          patchLine="''${patchLine%%#*}"
          trim_var patchLine
          if [[ -z $patchLine ]]; then
            continue
          fi

          (
            cd -- "$srcRoot"
            echo "Applying patch $patchLine in $PWD"
            ${lib.getExe git} apply -p1 -v --allow-empty < "$bb_patches/$patchLine"
          )
        done
      }

      applyPatches series-moz .
      applyPatches series comm
      echo "extraPostPatch END"
    '';

    extraBuildInputs = lib.optionals (!stdenv.hostPlatform.isDarwin && libdbusmenu-gtk3 != null) [
      libdbusmenu-gtk3
    ];

    # Environment variables from official build
    extraPreConfigure = ''
      export MOZ_APP_REMOTINGNAME=eu.betterbird.Betterbird
      export MOZ_REQUIRE_ADDON_SIGNING=0
    '';

    withWasiSysroot = false;

    # Additional mozconfig options from official Betterbird build
    extraConfigureFlags = [
      "--with-unsigned-addon-scopes=app,system"
      "--allow-addon-sideload"
    ]
    ++ lib.optionals (!stdenv.hostPlatform.isDarwin) [
      "--enable-default-toolkit=cairo-gtk3-wayland"
    ]
    ++ [
      "--without-wasm-sandboxed-libraries"
    ];

    extraPassthru = {
      inherit betterbird-patches comm-source updatePackage;
    };

    meta = {
      description = "a fine-tuned version of Mozilla Thunderbird, Thunderbird on steroids, if you will";
      homepage = "https://www.betterbird.eu/";
      maintainers = with lib.maintainers; [
        shelvacu
        mio
      ];
      mainProgram = "betterbird";
      inherit (thunderbird-unwrapped.meta)
        platforms
        broken
        license
        ;
    };
  }).override
    {
      enableAddonSigning = false;
      enableCrashReporter = false; # not supported
      enableLocation = false;
      enableWebRTC = false;

      enablePGO = false; # console.warn: feeds: "downloadFee d: network connection unavailable"
    }
)
