let
  fetchDlc =
    {
      fetchurl,
      runCommandLocal,
      lib,
    }:
    outputName: archiveUrl: entries:
    let
      packages = map (
        {
          name,
          range,
          hash,
        }:
        (fetchurl {
          inherit name hash;
          url = archiveUrl;
          derivationArgs.env = {
            inherit range;
            rangeUrl = archiveUrl;
          };
        }).overrideAttrs
          (_: {
            builder = ./fetchurl-range-builder.sh;
          })
      ) entries;
    in
    runCommandLocal outputName { } ''
      mkdir -p "$out"
      ${lib.concatMapStringsSep "\n" (package: "cp ${package} \"$out/${package.name}\"") packages}
    '';
in
{
  lib,
  stdenv,
  clangStdenv,
  fetchFromGitHub,
  rexglue-sdk,
  fetchurlAria2,
  fetchurl,
  python3,
  ffmpeg-headless,
  runCommandLocal,
  cmake,
  ninja,
  pkg-config,
  extract-xiso,
  unzip,
  unar,
  gtk3,
  gsettings-desktop-schemas,
  libx11,
  libxcb,
  alsa-lib,
  libpulseaudio,
  pipewire,
  moltenvk,
  vulkan-loader,
  makeWrapper,
  wrapGAppsHook3,
  # Skate 3 Recompiled+'s source contains no game code. The build recompiles
  # the guest's default.xex and EAWebkit.xex, and the complete disc image also
  # supplies the runtime installer. discImage defaults to the archive.org copy
  # of the disc; override it with your own image, e.g.
  #   skate3recomp-plus.override { discImage = /path/to/Skate\ 3.iso; }
  # or pass the two executables from an extracted disc instead:
  #   skate3recomp-plus.override {
  #     discImage = null;
  #     defaultXex = /path/to/Skate3-disc/default.xex;
  #     eaWebkitXex = /path/to/Skate3-disc/data/webkit/EAWebkit.xex;
  #   }
  # Bundle prepared game cities so the game is playable on first launch.
  # bundleGameData = false keeps all game data out of the runtime closure and
  # makes setup ask for your own retail files.
  bundleGameData ? true,
  # Also keep the source disc images, TU3 package and DLC archives next to the
  # launcher for reinstall/update workflows. The prepared cities already contain
  # the playable data, so this is off by default; enabling it add roughly
  # 14 GB to the runtime closure.
  bundleSetupSources ? false,
  # SDL's ALSA and PulseAudio backends handle the usual Linux audio stacks,
  # including PipeWire desktops through pipewire-pulse. The native PipeWire
  # backend pulls in a large GStreamer/libcamera/FFmpeg tree, so it is opt-in.
  enablePipewire ? false,
  defaultXex ? null,
  eaWebkitXex ? null,
  discImage ? fetchurlAria2 {
    name = "Skate_3.iso";
    url = "https://ia800405.us.archive.org/8/items/skate-3_202405/Skate%203.iso";
    hash = "sha256-0hsrtoSG2No9Txw1y0jIS7jiKp9s1FVTIwA8JJAqDD8=";
  },
  # The codegen patches are written against the Title Update 3 payloads (Skate 3
  # title 454108E6, 3.0.0.0 -> 3.0.3.0) and do not apply to the base disc image
  # alone. This Archive.org item contains both TU3 and TU4; extract the TU3
  # STFS container. Override either input to use your own.
  titleUpdateZip ? fetchurlAria2 {
    name = "Skate3_title_updates.zip";
    downloadToTemp = true;
    postFetch = ''mv "$downloadedFile" "$out"'';
    url = "https://archive.org/download/xbox_360_title_updates/Skate%203_454108E6.zip";
    hash = "sha256-lWtOtLCETSBYSqu5gymbvb5Ky8oZPvAVRwl3dlp5k/E=";
  },
  titleUpdatePackage ?
    runCommandLocal "TU_12K2276_000000C000000.00000000000O3"
      {
        nativeBuildInputs = [ unzip ];
      }
      ''
        unzip -p ${titleUpdateZip} 5C087C2C/TU3_v0.0.0.3/604C26EB802141AD13043DD0FBA21848F7F93E24 > $out
        chmod 444 $out
      '',
  # Skate 2 is required for New San Van. The pinned archive contains an
  # extracted disc folder (default.xex and data/), so setup can install it
  # directly. Override it with an ISO, extracted folder, or another archive.
  skate2DiscArchive ? fetchurlAria2 {
    name = "Skate_2.rar";
    downloadToTemp = true;
    postFetch = ''mv "$downloadedFile" "$out"'';
    url = "https://archive.org/download/skate-2_202508/Skate%202.rar";
    hash = "sha256-sy+gpfd5kKP4v5rnfVhgrPn1Z86DKuLaXJz1RWVjZzU=";
  },
  # The Skate 2 map packs are stored as individual LIVE packages inside the
  # public Archive.org Skate 2 content archive. Fetch only their byte ranges
  # instead of downloading the 1.1 GB ZIP; these ranges are pinned to its
  # immutable file and checked by each fixed-output hash. Pass a folder of
  # extracted .big files or another archive to replace this default; set null
  # to omit the bundled DLC.
  skate2Dlc ?
    fetchDlc { inherit fetchurl runCommandLocal lib; } "Skate_2_DLC"
      "https://archive.org/download/xbox_360_dlc_part_2/Skate%202_4541087F.zip"
      [
        {
          name = "Skate_2_Dyrdeks_Fantasy_Park.live";
          range = "247509226-495112425";
          hash = "sha256-ldyFahv2zWRh6BBriyd/4OZX47qwDSexCIi46SaHWR0=";
        }
        {
          name = "Skate_2_Maloof_Money_Cup.live";
          range = "495112538-548647257";
          hash = "sha256-7vrNAQjOENvhBv0GVZGOdNHInO41JnpBViSim85XUj8=";
        }
        {
          name = "Skate_2_San_Van_Classic.live";
          range = "548647369-738931144";
          hash = "sha256-Lm2P2T8KMTclSqCZTQr1lOnHtCRJ1ZQ0x3tdzeTmavU=";
        }
      ],
  # Optional Skate 3 DLC. The archive contains two editions of After Dark;
  # use the edition whose player1p archive supplies the Sanitarium night sky.
  # Set null to omit DLC.
  skate3Dlc ?
    fetchDlc { inherit fetchurl runCommandLocal lib; } "Skate_3_DLC"
      "https://ia801902.us.archive.org/9/items/xbox_360_dlc_part_2/Skate%203_454108E6.zip"
      [
        {
          name = "Skate_3_After_Dark.live";
          range = "226435274-452870345";
          hash = "sha256-jnZi1ejb2iIY6GGztmetBYAlg+0BXYexKkKz1wLlhTA=";
        }
        {
          name = "Skate_3_Black_Box_Distribution_Skate_Park.live";
          range = "452870470-452989253";
          hash = "sha256-zuhvakFSsZKgEpjRIigAsUJAE8/ZhUdq2Wqx6ybYQVI=";
        }
        {
          name = "Skate_3_Danny_Way_s_Hawaiian_Dream.live";
          range = "452989371-575816122";
          hash = "sha256-ZAGQtc8kKy1Vo1E/WkyvHypUxtg+jb+9hg/WHs4ePvA=";
        }
        {
          name = "Skate_3_Filmer_Pack.live";
          range = "575816225-575935008";
          hash = "sha256-loerdbT1D44Rdqh9+pOqX3IGPPtKiN4DaAbwkW7vggQ=";
        }
        {
          name = "Skate_3_Maloof_Money_Cup_2010_NYC.live";
          range = "575935125-644047508";
          hash = "sha256-MVyZ+rHFKtYKOLvOFk7s5M2dOpqoSd1zC6dlOumFHdA=";
        }
        {
          name = "Skate_3_San_Van_Party_Pack.live";
          range = "644047618-1136730881";
          hash = "sha256-x2j7sDCHcLY14ms+4LJv4SJysrF/d2oK2ONoGQ7uW1w=";
        }
        {
          name = "Skate_3_Skate_Share_Pack.live";
          range = "1136730989-1136849772";
          hash = "sha256-Hg5YDN4fsa/aDgMaMTopZr9HeA5Epvrs0wiP4UFjlT4=";
        }
        {
          name = "Skate_3_Skate_Create_Upgrade_Pack.live";
          range = "1136849889-1233462240";
          hash = "sha256-0OejtQj8C1mQnzOwW9eW71LV9/PKR6tvK4HjLPDApjE=";
        }
        {
          name = "Skate_3_Time_is_Money.live";
          range = "1233462345-1233585224";
          hash = "sha256-xzPeN3P0FZ8ihr9qAXhgwTKXrg28+7DSYlkiTFrGQ0w=";
        }
      ],
}:

let
  version = "0.2e";

  src = fetchFromGitHub {
    owner = "dougieprishpreed";
    repo = "skate3recomp-plus";
    tag = "v${version}";
    hash = "sha256-CfHrcWKUlOEuBwZwCSB16xHu4erSZ6b9/+sHyg0G6wY=";
  };

  # The fork of rexglue the project builds against, with its patch and ImGui
  # pin; see the shared rexglue-sdk package for the fixed-output checkout.
  sdkPatchScript = builtins.readFile "${src}/tools/apply_sdk_patches.py";
  sdkRevision = lib.removeSuffix "'" (
    lib.removePrefix "SDK_REVISION = '" (
      lib.findFirst (line: lib.hasPrefix "SDK_REVISION = '" line) "" (lib.splitString "\n" sdkPatchScript)
    )
  );
  sdk =
    if sdkRevision == "" then
      throw "skate3recomp-plus: no SDK_REVISION in tools/apply_sdk_patches.py"
    else
      rexglue-sdk.override {
        owner = "mchughalex";
        repo = "rexglue-skate3";
        rev = sdkRevision;
        version = "0-unstable-2026-07-24";
        patchScript = "${src}/tools/apply_sdk_patches.py";
        outputHash = "sha256-R4ibeHk/YgXbgaGDCNHDlQNiNSc0dKOWI2ve+9NnK38=";
      };

  # The SDK pulls freetype in with FetchContent at configure time. The sandbox
  # has no network, so it gets the same tag as a pinned source directory.
  freetypeSrc = fetchFromGitHub {
    owner = "freetype";
    repo = "freetype";
    tag = "VER-2-13-3";
    hash = "sha256-4l90lDtpgm5xlh2m7ifrqNy373DTRTULRkAzicrM93c=";
  };

  # The archive stores the disc as "Skate 2/", not an ISO. Extract it once and
  # expose the folder under a stable name for the setup dialog.
  skate2Disc =
    if skate2DiscArchive == null then
      null
    else
      runCommandLocal "Skate_2-disc" { nativeBuildInputs = [ unar ]; } ''
        mkdir -p $out
        source=${lib.escapeShellArg (toString skate2DiscArchive)}
        if [ -d "$source" ]; then
          ln -s "$source" "$out/disc"
        elif [[ "$source" == *.iso || "$source" == *.ISO ]]; then
          ln -s "$source" "$out/disc"
        else
          mkdir -p "$out/extract"
          unar -q -f -o "$out/extract" "$source"
          disc=$(find "$out/extract" -type f -name default.xex -print -quit)
          if [ -n "$disc" ]; then
            mv "$(dirname "$disc")" "$out/disc"
          else
            iso=$(find "$out/extract" -type f \( -name '*.iso' -o -name '*.ISO' \) -print -quit)
            if [ -z "$iso" ]; then
              echo "skate3recomp-plus: Skate 2 archive contains no disc" >&2
              exit 1
            fi
            mv "$iso" "$out/disc"
          fi
          rm -rf "$out/extract"
        fi
        test -e "$out/disc"
      '';

  prepareCities =
    bundleGameData
    && discImage != null
    && titleUpdatePackage != null
    && skate2Disc != null
    && skate2Dlc != null;
  python = python3.withPackages (ps: [ ps.numpy ]);
in
# The rexglue SDK refuses to configure with anything but Clang 18 or newer, so
# the build uses clangStdenv even where the default stdenv is GCC.
clangStdenv.mkDerivation {
  pname = "skate3recomp-plus";
  inherit version src;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    python
    unar
  ]
  ++ lib.optional (discImage != null) extract-xiso
  ++ lib.optional stdenv.hostPlatform.isLinux wrapGAppsHook3
  ++ lib.optional stdenv.hostPlatform.isDarwin makeWrapper;

  buildInputs =
    lib.optionals stdenv.hostPlatform.isLinux [
      gtk3
      gsettings-desktop-schemas
      libx11
      libxcb
      alsa-lib
      libpulseaudio
      # volk dlopens the Vulkan loader by name, so nothing links it.
      vulkan-loader
    ]
    ++ lib.optional enablePipewire pipewire
    ++ lib.optionals stdenv.hostPlatform.isDarwin [
      # The runtime reaches Vulkan the way upstream's macOS package does: volk
      # dlopens the loader by name, and the loader picks the driver from the
      # ICD manifest. Nothing is linked, so postFixup points the launcher at
      # both.
      moltenvk
      vulkan-loader
    ];

  # The shared rexglue-sdk package applies the fork's patch and stores the tree
  # without Git metadata, so the configure-time patch check cannot run.
  # The SDK is also a git submodule the release tarball leaves empty, and some
  # of its sources are listed by their submodule path rather than through
  # REXSDK_DIR, so put our patched tree in the submodule's place. It is copied
  # rather than linked because the SDK's build links its own libraries into
  # ${REXSDK_DIR}/out, which a store path does not allow.
  postPatch = ''
    substituteInPlace cmake/RexGlue.cmake \
      --replace-fail 'if(NOT _skate3_sdk_patch_result EQUAL 0)' 'if(FALSE)'
    rm -rf third_party/rexglue-sdk
    cp -a ${sdk} third_party/rexglue-sdk
    chmod -R u+w third_party/rexglue-sdk
    # Keep GTK dimensions and pointer coordinates in the same device-pixel
    # space as the Vulkan surface and ImGui on HiDPI desktops.
    patch -p1 -d third_party/rexglue-sdk --input ${../skate3recomp/rexglue-gtk-device-pixels.patch}
    # The recompiler segfaults while exiting (its cvar registrars unregister
    # after the registry is destroyed), which fails every codegen target even
    # though the code was written. See the patch for the fix.
    patch -p1 -d third_party/rexglue-sdk --input ${./rexglue-cli-skip-static-dtors.patch}
    patch -p1 --input ${./installer-nix-python.patch}
    patch -p1 --input ${./default-bundled-disc.patch}
    ${lib.optionalString prepareCities ''
      patch -p1 --input ${./prepared-cities.patch}
    ''}
  '';

  dontConfigure = true;

  # The code generator writes generated/ into the source tree, which
  # unpackPhase leaves read-write.
  buildPhase = ''
    runHook preBuild

    ${lib.optionalString (discImage == null && (defaultXex == null || eaWebkitXex == null)) ''
      echo "skate3recomp-plus: the build recompiles the game from your own Skate 3 disc." >&2
      echo "Override the package with the disc image, or with the two executables" >&2
      echo "from an extracted disc:" >&2
      echo "  nix build --impure --expr 'with import ./. {}; skate3recomp-plus.override {" >&2
      echo "    discImage = /path/to/Skate\ 3.iso; }'" >&2
      echo "  nix build --impure --expr 'with import ./. {}; skate3recomp-plus.override {" >&2
      echo "    defaultXex = /path/to/Skate3-disc/default.xex;" >&2
      echo "    eaWebkitXex = /path/to/Skate3-disc/data/webkit/EAWebkit.xex; }'" >&2
      exit 1
    ''}

    ${lib.optionalString (titleUpdatePackage == null) ''
      echo "skate3recomp-plus: codegen is generated against the Title Update 3 payloads" >&2
      echo "(Skate 3 title 454108E6, 3.0.0.0 -> 3.0.3.0), so the TU3 package is required;" >&2
      echo "its patches do not apply to the base disc image. Override the package with" >&2
      echo "your own TU3 package:" >&2
      echo "  skate3recomp-plus.override {" >&2
      echo "    titleUpdatePackage = /path/to/TU_12K2276_000000C000000.00000000000O3; }" >&2
      exit 1
    ''}

    # Only these two files are read during code generation. The complete disc
    # image is also used by the city installer.
    mkdir -p game/data/webkit
    ${lib.optionalString (discImage != null) ''
      # extract-xiso has no single-file mode, so unpack the disc and keep only
      # the two executables the recompiler reads.
      extract-xiso -q -x -d disc ${toString discImage}
      install -m444 disc/default.xex game/default.xex
      install -m444 disc/data/webkit/EAWebkit.xex game/data/webkit/EAWebkit.xex
      rm -rf disc
    ''}
    ${lib.optionalString (discImage == null) ''
      install -m444 ${toString defaultXex} game/default.xex
      install -m444 ${toString eaWebkitXex} game/data/webkit/EAWebkit.xex
    ''}

    ${lib.optionalString (titleUpdatePackage != null) ''
      install -m444 ${toString titleUpdatePackage} ./TU_12K2276_000000C000000.00000000000O3
    ''}

    cmake_args=(
      -G Ninja
      -DCMAKE_BUILD_TYPE=RelWithDebInfo
      -DREXSDK_DIR="$PWD/third_party/rexglue-sdk"
      -DREXGLUE_USE_VULKAN=ON
      -DREXGLUE_ENABLE_TRACY=OFF
      -DSKATE3_GAME_DATA_ROOT="$PWD/game"
      -DFETCHCONTENT_SOURCE_DIR_FREETYPE=${freetypeSrc}
      -DPython3_EXECUTABLE=${python}/bin/python3
      -DSKATE3_INSTALLER_PYTHON_ROOT=${python}
      -DSKATE3_INSTALLER_FFMPEG=${ffmpeg-headless}/bin/ffmpeg
    )
    ${lib.optionalString stdenv.hostPlatform.isDarwin ''
      # Upstream's macOS runner sets this explicitly; both the game and the SDK
      # are ARM64-only on Darwin.
      cmake_args+=(-DCMAKE_OSX_ARCHITECTURES=arm64)
    ''}
    ${lib.optionalString (titleUpdatePackage != null) ''
      cmake_args+=(-DSKATE3_TITLE_UPDATE_PACKAGE="$PWD/TU_12K2276_000000C000000.00000000000O3")
    ''}

    cmake -S . -B build "''${cmake_args[@]}"
    cmake --build build --target generate-all -j''${NIX_BUILD_CORES:-1}
    # The generated source lists are picked up by a second configure.
    cmake -S . -B build "''${cmake_args[@]}"
    cmake --build build --target skate3 -j''${NIX_BUILD_CORES:-1}

    ${lib.optionalString prepareCities ''
      cmake --build build --target skate3_prepare_cities -j''${NIX_BUILD_CORES:-1}
    ''}

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    bin_dir=$(dirname "$(find . -type f -name skate3 -perm -u+x -print -quit)")
    install -Dm755 "$bin_dir/skate3" "$out/bin/skate3"
    if [ -d "$bin_dir/installer" ]; then
      cp -a "$bin_dir/installer" "$out/bin/"
    fi
    for lib in "$bin_dir"/*.so* "$bin_dir"/*.dylib; do
      [ -e "$lib" ] && cp -a "$lib" "$out/bin/"
    done
    [ -f "$bin_dir/settings.toml" ] && install -Dm644 "$bin_dir/settings.toml" "$out/bin/settings.toml"
    ${lib.optionalString (bundleSetupSources && discImage != null) ''
      ln -s ${discImage} "$out/bin/Skate_3.iso"
    ''}
    ${lib.optionalString (bundleSetupSources && titleUpdatePackage != null) ''
      ln -s ${titleUpdatePackage} "$out/bin/TU3"
    ''}
    ${lib.optionalString (bundleSetupSources && skate2Disc != null) ''
      ln -s ${skate2Disc}/disc "$out/bin/Skate_2"
    ''}
    ${lib.optionalString (bundleSetupSources && skate2Dlc != null) ''
      if [ -d ${lib.escapeShellArg (toString skate2Dlc)} ]; then
        ln -s ${lib.escapeShellArg (toString skate2Dlc)} "$out/bin/Skate_2_DLC"
      else
        mkdir -p "$out/bin/Skate_2_DLC"
        unar -q -f -o "$out/bin/Skate_2_DLC" ${lib.escapeShellArg (toString skate2Dlc)}
      fi
    ''}
    ${lib.optionalString (bundleSetupSources && skate3Dlc != null) ''
      if [ -d ${lib.escapeShellArg (toString skate3Dlc)} ]; then
        ln -s ${lib.escapeShellArg (toString skate3Dlc)} "$out/bin/Skate_3_DLC"
      else
        mkdir -p "$out/bin/Skate_3_DLC"
        unar -q -f -o "$out/bin/Skate_3_DLC" ${lib.escapeShellArg (toString skate3Dlc)}
      fi
    ''}
    ${lib.optionalString prepareCities ''
      tool=$(find build -type f -name skate3_prepare_cities -perm -u+x -print -quit)
      prepared="$out/bin/prepared-cities"
      if ! "$tool" "$out/bin" "$prepared"; then
        if [ -f "$prepared/install-state/new-san-van.log" ]; then
          cat "$prepared/install-state/new-san-van.log" >&2
        fi
        exit 1
      fi
      rm -rf "$prepared/install-state"
    ''}
    runHook postInstall
  '';

  # volk and the audio backends reach their libraries through dlopen, so the
  # Linux launcher needs their store paths in its library search path.
  preFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath (
          [
            vulkan-loader
            alsa-lib
            libpulseaudio
          ]
          ++ lib.optional enablePipewire pipewire
        )
      }
    )
  '';

  # The installer contains executable helpers of its own; wrap only the game
  # entry point with the GTK schemas and Vulkan loader.
  dontWrapGApps = stdenv.hostPlatform.isLinux;

  postFixup =
    lib.optionalString stdenv.hostPlatform.isLinux ''
      wrapProgram $out/bin/skate3 "''${gappsWrapperArgs[@]}" \
        --set SKATE3_AUTO_SETUP 1
    ''
    + lib.optionalString stdenv.hostPlatform.isDarwin ''
      wrapProgram $out/bin/skate3 \
        --prefix DYLD_FALLBACK_LIBRARY_PATH : ${
          lib.makeLibraryPath [
            vulkan-loader
            moltenvk
          ]
        } \
        --set VK_ICD_FILENAMES ${moltenvk}/share/vulkan/icd.d/MoltenVK_icd.json \
        --set SKATE3_AUTO_SETUP 1
    '';

  passthru = {
    inherit sdk;
    updateScript = ./update.sh;
  };

  meta = {
    description = "Enhanced native Skate 3 recompilation";
    longDescription = ''
      Skate 3 Recompiled+ adds Skate 2's New San Vanelona, a native Vulkan
      renderer and fixes to a recompilation of Skate 3. Its source ships no
      game data: the pinned Skate 3 and Skate 2 discs are used for code
      generation and build-time city preparation, together with the pinned TU3
      package. The prepared cities are bundled by default; set bundleGameData
      to false to keep them out of the runtime closure. bundleSetupSources
      additionally keeps the raw discs, TU3 and DLC archives for reinstall/update
      workflows. New San Van also needs the three Skate 2 map packs, supplied
      through skate2Dlc. Optional Skate 3 packs are supplied through skate3Dlc.
    '';
    homepage = "https://github.com/dougieprishpreed/skate3recomp-plus";
    # No license file in the repository; it is built on the rexglue SDK and
    # states no terms of its own.
    license = lib.licenses.unfree;
    mainProgram = "skate3";
    platforms = [
      "aarch64-darwin"
      "x86_64-linux"
    ];
  };
}
