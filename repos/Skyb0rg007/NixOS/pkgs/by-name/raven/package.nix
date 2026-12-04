{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  linkFarm,
  nix-update-script,
  bison,
  cargo,
  cmake,
  ninja,
  pkg-config,
  pkgsCross,
  python3,
  rustPlatform,
  rustc,
  wayland-scanner,
  wine64Packages,
  dxvk,
  freetype,
  libffi,
  libGL,
  libGLU,
  libpng,
  liberation_ttf,
  libxau,
  libxcb,
  libxdmcp,
  libxkbcommon,
  openssl,
  pixman,
  skia,
  vulkan-headers,
  vulkan-loader,
  wayland,
  wayland-protocols,
}:
let
  # Pinned library releases the installer components are built from (UPSTREAM in scripts/provision-installer.py),
  # named as the script expects to find them in its output directory
  installerSources = [
    (fetchurl {
      url = "https://zlib.net/fossils/zlib-1.3.1.tar.gz";
      name = "zlib-1.3.1-source.tar.gz";
      hash = "sha256-mpOyt9/ax3zrpaVYpYDnRmfdb+3kWFuR7vtg8Dty3yM=";
    })
    (fetchurl {
      url = "https://www.ijg.org/files/jpegsrc.v10.tar.gz";
      name = "libjpeg-10-source.tar.gz";
      hash = "sha256-i56qEyQmkOvQPhcoqx7fl6gaeO1ug2JNSTZV8xrJWrU=";
    })
    (fetchurl {
      url = "https://download.osgeo.org/libtiff/tiff-4.7.1.tar.gz";
      name = "libtiff-4.7.1-source.tar.gz";
      hash = "sha256-9pjZTzED2oynQ42E4DRORT/gujt0huBMW/epo/q+m2k=";
    })
    (fetchurl {
      url = "https://download.gnome.org/sources/libxml2/2.12/libxml2-2.12.8.tar.xz";
      name = "libxml2-2.12.8-source.tar.xz";
      hash = "sha256-Q62HewGLxj3rJGjXH5UhnC+sGWh27zbRvuUdImFz7JM=";
    })
    (fetchurl {
      url = "https://download.gnome.org/sources/libxslt/1.1/libxslt-1.1.42.tar.xz";
      name = "libxslt-1.1.42-source.tar.xz";
      hash = "sha256-hcpiysDUH8d9P2Az2p32/XPSDqL8GLCjYJ/7QRDhuus=";
    })
    (fetchurl {
      url = "https://github.com/google/wuffs/archive/refs/tags/v0.4.0-alpha.12.tar.gz";
      name = "wuffs-0.4.0-alpha.12-source.tar.gz";
      hash = "sha256-DByEqpP8rtpSPtUXhIsVVecuZ5w3eAqqLbjX5bj/ePE=";
    })
  ];

  # Pinned SQLite amalgamation winsqlite3.dll is built from (scripts/provision-sqlite.py)
  sqliteAmalgamation = fetchurl {
    url = "https://www.sqlite.org/2026/sqlite-amalgamation-3540100.zip";
    hash = "sha256-CpyONDUtrUYAaqgoNtU4O/+dxryc5aYFU8Baow5q0fk=";
  };

  # Code signing roots installer signatures are checked against (scripts/provision-roots.py)
  rootCertificates = linkFarm "raven-root-certificates" (
    lib.mapAttrs
      (
        name: hash:
        fetchurl {
          url = "http://www.microsoft.com/pki/certs/${name}";
          inherit hash;
        }
      )
      {
        "MicrosoftRootAuthority.crt" = "sha256-84QG5UDXqdkMtKlHkplkD/tt+eIk7MegHA2VWNja130=";
        "MicrosoftRootCert.crt" = "sha256-iF3mTDQOPqcGWPAeEUX5V/zaJ6q+6hq5+qn9sBAtQHc=";
        "MicRooCerAut_2010-06-23.crt" = "sha256-31Rb+RmiQ5w2mDtUzfyQPfpPN9OZbY2EtMMe7G88Fj4=";
        "MicRooCerAut2011_2011_03_22.crt" = "sha256-hH32p4SXlD8n/HLrk/mmNzIKArVh0KkbCeh6eAftfGE=";
      }
  );
in
stdenv.mkDerivation (finalAttrs: {
  pname = "raven";
  version = "0-unstable-2026-11-30";

  src = fetchFromGitHub {
    owner = "mirkobrombin";
    repo = "raven";
    rev = "d854368acc71e92962771fe37a936bb8bd2342fb";
    hash = "sha256-WbrIJTIDzA/S2JnYbYd/KZ41XZgtxWIStrADV9Gxjkc=";
  };

  # The waits on kernel objects are a Rust static library, built by cargo from CMake
  cargoRoot = "native/waits";
  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs)
      pname
      version
      src
      cargoRoot
      ;
    hash = "sha256-KooDdCeEOD/jWU+AVGZWNDmmIE11fWLDrViGy2ytqtk=";
  };

  # Configure-time fixture provisioning downloads and builds test programs
  postPatch = ''
    substituteInPlace CMakeLists.txt \
      --replace-fail '--output ''${RAVEN_TESTDATA_DIR} ''${FIXTURE_ARGUMENTS}' \
        '--output ''${RAVEN_TESTDATA_DIR} --data-only --skip-downloads'
    # Raven builds Skia's path ops itself because its own Skia excludes them; nixpkgs' does not
    substituteInPlace native/CMakeLists.txt \
      --replace-fail 'file(GLOB RAVEN_SKIA_PATHOPS ''${RAVEN_SKIA_SOURCE}/src/pathops/*.cpp)' \
        'set(RAVEN_SKIA_PATHOPS)'
    # Raven pins Ubuntu's build of the fonts; nixpkgs builds them from source
    substituteInPlace native/CMakeLists.txt \
      --replace-fail 'if(NOT ACTUAL_FONT_HASH STREQUAL FONT_HASH)' 'if(FALSE)'
  '';

  cmakeFlags =
    let
      inherit (finalAttrs.passthru) components;
    in
    [
      (lib.cmakeFeature "RAVEN_VK_XML" "${vulkan-headers}/share/vulkan/registry/vk.xml")
      (lib.cmakeFeature "RAVEN_SKIA_SOURCE" "${skia.src}")
      (lib.cmakeFeature "RAVEN_SKIA_LIBRARY" "${lib.getLib skia}/lib/libskia.so")
      (lib.cmakeFeature "RAVEN_FONT_DIRECTORY" "${liberation_ttf}/share/fonts/truetype")
      (lib.cmakeFeature "RAVEN_ROOT_CERTIFICATE_DIRECTORY" "${rootCertificates}")
      (lib.cmakeFeature "RAVEN_RTL_COMPONENT_PATH" "${components}/rtl/raven-rtl.dll")
      (lib.cmakeFeature "RAVEN_CONTROLS_COMPONENT_DIR" "${components}/controls-x64")
      (lib.cmakeFeature "RAVEN_CONTROLS32_COMPONENT_DIR" "${components}/controls-x86")
      (lib.cmakeFeature "RAVEN_INSTALLER_COMPONENT_DIR" "${components}/installer-x64")
      (lib.cmakeFeature "RAVEN_INSTALLER32_COMPONENT_DIR" "${components}/installer-x86")
      (lib.cmakeFeature "RAVEN_SQLITE_COMPONENT_DIR" "${components}/sqlite")
    ];

  nativeBuildInputs = [
    cargo
    cmake
    ninja
    pkg-config
    rustPlatform.cargoSetupHook
    rustc
    pkgsCross.mingw32.buildPackages.gcc
    pkgsCross.mingwW64.buildPackages.gcc
    python3
    wayland-scanner
  ];

  buildInputs = [
    freetype
    libGL
    libGLU
    libpng
    libxcb
    libxkbcommon
    # Private requirements of wayland-client.pc and xcb.pc, which pkg_check_modules also resolves
    libffi
    libxau
    libxdmcp
    openssl
    pixman
    vulkan-headers
    vulkan-loader
    wayland
    wayland-protocols
  ];

  # `all` also builds hundreds of test fixtures, some of which fail to build with GCC 16
  ninjaFlags = [
    "raven"
    "raven-bootstrap"
    "intl_nls"
    "x86_ucrt_component"
    "mscoree_component"
    "root_certificates"
    "installer_components_64"
    "installer_components_32"
    "sqlite_component"
    "icu_component"
    "windows_winmd"
  ];

  # Every guest component CMake configured, as scripts/package-native.py ships them. Some are copied in by the
  # custom targets `raven` depends on rather than being outputs ninja knows of
  preBuild = ''
    mapfile -t runtimeComponents < <(grep -v '^\.\.' native/runtime-components.txt)
    mapfile -t componentTargets < <(ninja -t targets all | cut -d: -f1 \
      | grep -Fx -f <(printf 'native/%s\n' "''${runtimeComponents[@]}"))
    ninjaFlagsArray+=("''${componentTargets[@]}")
  '';

  # The `raven` launcher runs `raven-runtime`, and the runtime loads its components, from beside its own executable
  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec/raven $out/bin
    pushd native
    cp -r raven raven-runtime raven-bootstrap *.dll *.exe *.nls x86 roots WinMetadata $out/libexec/raven/
    for component in "''${runtimeComponents[@]}"; do
      install -Dm644 "$component" "$out/libexec/raven/$component"
    done
    popd
    cp ${dxvk.bin}/x64/*.dll $out/libexec/raven/
    ln -s ../libexec/raven/raven $out/bin/raven

    runHook postInstall
  '';

  passthru = {
    # Guest components built ahead of the main build, some from pinned library releases
    components = stdenv.mkDerivation {
      pname = "raven-components";
      inherit (finalAttrs) version src;

      nativeBuildInputs = [
        bison
        pkgsCross.mingw32.buildPackages.gcc
        pkgsCross.mingwW64.buildPackages.gcc
        python3
        wine64Packages.minimal # widl
      ];

      buildPhase = ''
        runHook preBuild

        # The import libraries the components link against are named after the output directory
        python3 scripts/provision-rtl.py --output components/rtl
        python3 scripts/provision-sqlite.py --archive ${sqliteAmalgamation} --output components/sqlite
        for arch in x64 x86; do
          python3 scripts/provision-controls.py --arch $arch --output components/controls-$arch
          mkdir -p components/installer-$arch
          for archive in ${toString installerSources}; do
            cp "$archive" "components/installer-$arch/$(stripHash "$archive")"
          done
          python3 scripts/provision-installer.py --arch $arch --output components/installer-$arch
        done

        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall
        cp -r components $out
        runHook postInstall
      '';
    };

    # The pinned library releases, SQLite release and certificates in scripts/provision-*.py must be bumped by hand
    updateScript = nix-update-script {
      extraArgs = [
        "--version=branch"
        # Upstream moves a `nightly` tag along main, which would otherwise become the version prefix
        "--version-regex=(0-unstable-.*)"
      ];
    };
  };

  meta = {
    description = "Runs Windows applications on Linux without a virtual machine";
    homepage = "https://useraven.org/";
    license =
      with lib.licenses;
      AND [
        gpl3Plus # Raven host (raven, raven-bootstrap)
        mit # Raven guest components, libxml2 (msxml3.dll), Wuffs (windowscodecs.dll; MIT OR Apache-2.0)
        unicode-30 # Unicode decomposition data, code page tables
        zlib # zlib (cabinet.dll, libtiff.dll, msxml3.dll), DXVK
        ijg # libjpeg.dll, libtiff.dll
        libtiff # libtiff.dll
        x11 # libxslt (msxml3.dll)
        blessing # SQLite (winsqlite3.dll)
        # libxml2 dict.c and list.c (msxml3.dll)
        (mkLicense {
          shortName = "isc-veillard";
          spdxId = "ISC-Veillard";
          fullName = "ISC Veillard variant";
        })
      ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "raven";
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
