# Vendored copy of nix/linda.nix from getlinda/linda at
# ca81ee54b4737e2980b9e3a72fbac009a71bd1a2 (see ../package.nix for why this is vendored).
# Local changes are marked with comments where they occur.
# Linda built by its Meson build, with prefix $out, in one of two shapes. With librariesOnly, the
# three native libraries and the key capture helper alone, which the dev shell names too, so that a
# change to the Python tree rebuilds neither them nor the shell. Otherwise the program, which installs those libraries from
# `libraries` when given and builds them itself when not, with the eSpeak NG fork NVDA pins, the CLDR
# data, the louis tables and openevv's driver handed to Meson, and each launcher wrapped for GTK and
# GObject introspection.
{
  lib,
  # The pinned upstream source tree, handed in by the wrapper in
  # ../package.nix (local change; see src and version below).
  lindaSrc,
  stdenv,
  meson,
  ninja,
  pkg-config,
  nlohmann_json,
  glib,
  dbus,
  libevdev,
  pipewire,
  gettext,
  makeWrapper,
  wrapGAppsHook3,
  gobject-introspection,
  at-spi2-core,
  gtk3,
  librsvg,
  icu,
  liblouis,
  strace,
  desktop-file-utils,
  appstream,
  python,
  louisTables ? null,
  nvdaCldr ? null,
  espeak ? null,
  openevvDriver ? null,
  # A tesseract package, whose program OCR then runs and whose language data it then reads, in place
  # of the system's, which is what Linda uses without one. Its languages are those it was built with.
  tesseract ? null,
  # The LINDA_ variables the dev shell sets, which Meson must have fixed to the same values.
  runtimeEnv ? { },
  librariesOnly ? false,
  # Whether to install the system service that runs the key capture helper, which the NixOS module
  # in keyd-module.nix turns on.
  keydService ? false,
  # A build with librariesOnly, whose libraries the program installs instead of building its own.
  libraries ? null,
  # Cross-compiled Wine PE bridge and NVDA Controller Client binaries from nix/wine.nix.
  wineBridge ? null,
}:

let
  buildsLibraries = librariesOnly || libraries == null;

  # Each program installed, with the arguments its launcher puts before the caller's.
  programs = {
    linda = [ ];
  };

  # A caller's values for these would load code from outside the package into
  # the screen reader: a host's alsa-lib or PipeWire's libjack through the
  # loader, or a desktop's event-sound GTK module, which plays sounds through
  # the sound server on its own. GTK finds a module the desktop's settings
  # name, as GNOME's settings daemon names canberra-gtk-module while event
  # sounds are on, only on GTK_PATH; its accessibility bridge it loads by
  # itself.
  callerVariablesCleared = [
    "LD_LIBRARY_PATH"
    "LD_PRELOAD"
    "LD_AUDIT"
    "PYTHONPATH"
    "PYTHONHOME"
    "GTK_PATH"
    "GTK_MODULES"
    "GTK3_MODULES"
  ];

  # What the Meson build must have written into linuxPlatform/installPaths.py: the dev shell's
  # values, and the libraries where this package installed them.
  libDir = "${placeholder "out"}/lib/linda";
  installedPaths =
    runtimeEnv
    // {
      LINDA_LIB_DIR = libDir;
      LINDA_AUDIO_SINK = "pipewire";
    }
    // lib.optionalAttrs (!librariesOnly && wineBridge != null) {
      LINDA_WINE_DIR = "${libDir}/wine";
    }
    // lib.optionalAttrs (!librariesOnly && tesseract != null) {
      LINDA_TESSERACT = lib.getExe tesseract;
    };

  # NVDA's release. Upstream's expression reads it from the lines
  # source/buildVersion.py in its checkout sets it with, at
  # evaluation time. Local change: the vendored expression cannot
  # read the fetched tree during evaluation (restricted evaluation
  # forbids it), so the value is fixed here from the pinned commit's
  # buildVersion.py: version_year 2026, version_major 3,
  # version_minor 1.
  nvdaVersion = "2026.3.1";

  appDir = "$out/share/linda";

  # Only what each shape builds from, so that a change elsewhere does not rebuild it. Built from a
  # git flake, the flake's source holds only tracked files, so nothing generated in the checkout comes
  # in.
  librarySources = [
    ../engine/mirror
    ../engine/vbufengine
    ../engine/bench
    ../engine/vbuf
    ../engine/pwsink
    ../engine/keyd
  ];
  programSources = [
    ../copying.txt
    ../source
    ../linux
    ../user_docs
    ../tools/build-artifacts
    ../tools/cldrDictionaries.py
    ../tools/install-tree
  ];
in
stdenv.mkDerivation {
  pname = if librariesOnly then "linda-libraries" else "linda";
  version = nvdaVersion;

  # Upstream's expression narrows the source with lib.fileset over
  # its own checkout, so that each shape builds only from what it
  # uses (librarySources / programSources above, kept unchanged for
  # reference). Local change: a fileset over the fetched tree reads
  # it during evaluation, which restricted evaluation forbids, so
  # the vendored expression builds from the whole pinned tree
  # (lindaSrc). The same files reach the Meson build; only the
  # rebuild granularity coarsens.
  src = lindaSrc;

  # pwmon records a sink's monitor for the tests. It goes to an output of its own, so that the
  # program's package, which takes only the libraries, never holds a program that records sound.
  outputs = [ "out" ] ++ lib.optionals librariesOnly [ "pwmon" "bench" ];

  mesonBuildType = "release";
  mesonFlags =
    [
      (lib.mesonBool "program" (!librariesOnly))
      (lib.mesonBool "keyd_service" keydService)
    ]
    ++ lib.optionals (!buildsLibraries) [
      (lib.mesonOption "prebuilt_libraries" "${libraries}/lib/linda")
      (lib.mesonOption "prebuilt_helpers" "${libraries}/libexec/linda")
    ]
    ++ lib.optionals (!librariesOnly) [
      (lib.mesonOption "python" "${python}/bin/python3")
      (lib.mesonOption "cldr_data" "${nvdaCldr}")
      (lib.mesonOption "louis_tables" "${louisTables}")
      (lib.mesonOption "mathcat_library" runtimeEnv.LINDA_MATHCAT_LIB)
      (lib.mesonOption "mathcat_data" runtimeEnv.LINDA_MATHCAT_DIR)
      (lib.mesonOption "espeak_library" "${espeak}/lib/libespeak-ng.so.1")
      (lib.mesonOption "espeak_data" "${espeak}/share/espeak-ng-data")
      (lib.mesonOption "openevv_driver" "${openevvDriver}")
    ]
    ++ lib.optional (!librariesOnly && tesseract != null) (
      lib.mesonOption "tesseract" "${lib.getExe tesseract}"
    )
    ++ lib.optionals (!librariesOnly) [
      # icu-uc's pkg-config file names the dev output, which holds no library.
      (lib.mesonOption "icu_lib_dir" "${lib.getLib icu}/lib")
    ]
    ++ lib.optionals (!librariesOnly && wineBridge != null) [
      (lib.mesonBool "wine_bridge" true)
      (lib.mesonOption "prebuilt_wine" "${wineBridge}")
    ];

  nativeBuildInputs =
    [
      meson
      ninja
      pkg-config
      python
    ]
    ++ lib.optionals (!librariesOnly) [
      gettext
      makeWrapper
      gobject-introspection
      wrapGAppsHook3
    ];
  # As the dev shell has them: the typelibs gi loads, GTK's SVG loader and GTK's GSettings schemas,
  # which wrapGAppsHook3 gathers for the wrappers, and what Meson asks pkg-config for.
  buildInputs =
    lib.optionals buildsLibraries [ pipewire glib dbus libevdev nlohmann_json ]
    ++ lib.optionals (!librariesOnly) [
      at-spi2-core
      gtk3
      librsvg
      icu
      liblouis
    ];
  dontWrapGApps = true;

  # Meson's tests here are the engine's, of the ring, the position and the clock of the PipeWire
  # sink and of the key capture helper against its mocked devices, and the validation of the
  # desktop entry and the metadata. The lint needs the git history, which a Nix build has not got.
  doCheck = true;
  mesonCheckFlags =
    lib.optionals buildsLibraries [
      "--suite"
      "engine"
    ]
    ++ lib.optionals (!librariesOnly) [
      "--suite"
      "files"
    ];
  nativeCheckInputs = lib.optionals (!librariesOnly) [
    desktop-file-utils
    appstream
  ];

  postBuild = lib.optionalString librariesOnly ''
    ninja -j "$NIX_BUILD_CORES" engine/pwsink/pwmon engine/bench/linda-bench
  '';

  postInstall = lib.optionalString librariesOnly ''
    install -Dm755 engine/pwsink/pwmon "$pwmon/bin/pwmon"
    install -Dm755 engine/bench/linda-bench "$bench/bin/linda-bench"
  '';

  # After wrapGAppsHook3 has gathered its arguments.
  postFixup = lib.optionalString (!librariesOnly) (
    lib.concatMapStrings (name: ''
      wrapProgram $out/bin/${name} \
        "''${gappsWrapperArgs[@]}" \
        ${lib.concatMapStringsSep " " (n: "--unset ${n}") callerVariablesCleared}
    '') (lib.attrNames programs)
  );

  # Each wrapper, started with every cleared variable set, runs its launcher, which has its exec
  # of Python failed by strace, which records the environment it was handed: so the check sees what
  # the program would get without running it. The paths Meson fixed are checked against the dev
  # shell's, and each library must be there, as one that is not is not loaded, and NVDA carries on
  # without what it gives.
  doInstallCheck = !librariesOnly;
  nativeInstallCheckInputs = [ strace ];
  installCheckPhase = ''
    runHook preInstallCheck
    for setting in ${lib.escapeShellArgs (lib.mapAttrsToList (n: v: ''"${n}": "${v}",'') installedPaths)}; do
      if ! grep -qF "$setting" ${appDir}/linuxPlatform/installPaths.py; then
        echo "error: linuxPlatform/installPaths.py does not hold $setting"
        exit 1
      fi
    done
    for library in ${lib.escapeShellArgs (lib.attrValues (lib.filterAttrs (n: _: lib.hasSuffix "_LIB" n || lib.hasSuffix "_ENGINE" n) installedPaths))}; do
      if [ ! -f "$library" ]; then
        echo "error: linuxPlatform/installPaths.py names $library, which is not a file"
        exit 1
      fi
    done
    # The key capture helper, which a system service of its own runs, beside the libraries.
    if [ ! -x $out/libexec/linda/linda-keyd ]; then
      echo "error: libexec/linda holds no linda-keyd"
      exit 1
    fi
    ${lib.optionalString (wineBridge != null) ''
      for pe in nvdaControllerClient64.dll nvdaControllerClient32.dll \
        linda_ncalrpc_host64.exe linda_ncalrpc_host32.exe \
        linda_wine_bridge64.exe linda_wine_helper32.exe \
        linda_hook64.dll linda_hook32.dll \
        linda_browse64.dll linda_browse32.dll; do
        if [ ! -f "$out/lib/linda/wine/bin/$pe" ]; then
          echo "error: lib/linda/wine/bin holds no $pe"
          exit 1
        fi
      done
      for archdir in bin64 bin32; do
        if [ ! -f "$out/lib/linda/wine/$archdir/nvdaControllerClient.dll" ]; then
          echo "error: lib/linda/wine/$archdir holds no nvdaControllerClient.dll"
          exit 1
        fi
      done
    ''}
    # User documentation is installed under the documentation directory.
    for page in userGuide keyCommands changes; do
      if [ ! -f "$out/share/doc/linda/en/$page.html" ]; then
        echo "error: share/doc/linda/en holds no $page.html"
        exit 1
      fi
    done
    for program in ${lib.escapeShellArgs (lib.attrNames programs)}; do
      env ${lib.concatMapStringsSep " " (n: "${n}=/caller") callerVariablesCleared} \
        strace -f -v -s 65536 -e trace=execve -e inject=execve:error=ENOENT:when=3 -o execve.log \
        $out/bin/$program 2>/dev/null || true
      if ! grep -F 'execve("${python}/bin/python3' execve.log >python.log; then
        echo "error: $program does not run ${python}/bin/python3"
        exit 1
      fi
      if ! grep -qF "\"-I\", \"-B\", \"${appDir}/linda.py\"" python.log; then
        echo "error: $program does not start ${appDir}/linda.py with -I -B"
        exit 1
      fi
      for name in ${lib.escapeShellArgs callerVariablesCleared}; do
        if grep -qF "\"$name=" python.log; then
          echo "error: $program hands Python the caller's $name"
          exit 1
        fi
      done
      # Without dconf's module GSettings falls back to keeping settings in a key file of its own,
      # and a Wayland session's keyboard layout is then not read from GNOME's settings.
      gioModules=$(grep -oE '"GIO_EXTRA_MODULES=[^"]*"' python.log | head -n 1)
      gioModules=''${gioModules#\"GIO_EXTRA_MODULES=}
      gioModules=''${gioModules%\"}
      dconfModule=
      IFS=: read -ra gioModuleDirs <<<"$gioModules"
      for dir in "''${gioModuleDirs[@]}"; do
        if [ -f "$dir/libdconfsettings.so" ]; then
          dconfModule=$dir/libdconfsettings.so
        fi
      done
      if [ -z "$dconfModule" ]; then
        echo "error: $program gives Python no libdconfsettings.so on GIO_EXTRA_MODULES"
        exit 1
      fi
    done
    runHook postInstallCheck
  '';

  passthru = { inherit programs; };

  meta = {
    description =
      if librariesOnly then
        "Linda's native libraries: NVDA's virtual buffer storage, the PipeWire sink and the web document renderer; and its key capture helper"
      else
        "NVDA, the screen reader, on Linux";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.linux;
  } // lib.optionalAttrs (!librariesOnly) { mainProgram = "linda"; };
}
