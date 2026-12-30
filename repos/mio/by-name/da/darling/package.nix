{
  clangStdenv,
  lib,
  runCommandWith,
  writeShellScript,
  writeShellApplication,
  nix-update-script,
  fetchgit,
  fetchurl,
  testers,

  freetype,
  libjpeg,
  libpng,
  libtiff,
  giflib,
  libX11,
  libXext,
  libXrandr,
  libXcursor,
  libXi,
  libxkbfile,
  cairo,
  libglvnd,
  fontconfig,
  dbus,
  libGLU,
  fuse3,
  ffmpeg,
  pulseaudio,
  systemdMinimal,

  coreutils,
  makeWrapper,
  python2,
  python3,
  cmake,
  ninja,
  pkg-config,
  unzip,
  util-linux,
  xz,
  bison,
  flex,

  libbsd,
  libxml2,
  openssl,

  xdg-user-dirs,

  addDriverRunpath,

  # Whether to pre-compile Python 2 bytecode for performance.
  compilePy2Bytecode ? false,
}:
let
  stdenv = clangStdenv;

  # The icu submodule tracks icudt78l.dat with Git LFS, but its LFS object is
  # missing from GitHub's server, so the submodule only carries the 132-byte
  # pointer. This is the identical data from the official ICU 78.1 binary
  # release: compressed with xz -9e it hashes to sha256
  # cd04af74e1a5349f57dac31699f6ed5ad27da6c678ab452de941d793f1701ee9, which is
  # exactly the oid named in the pointer.
  icuData = fetchurl {
    url = "https://github.com/unicode-org/icu/releases/download/release-78.1/icu4c-78.1-data-bin-l.zip";
    hash = "sha256-D3sD6IdZsEsNjjsn76XM1tAdL3oDNI4N6TFwBKwWf1E=";
  };

  # The build system invokes clang to compile Darwin executables.
  # In this case, our cc-wrapper must not be used.
  ccWrapperBypass =
    runCommandWith
      {
        inherit stdenv;
        name = "cc-wrapper-bypass";
        runLocal = false;
        derivationArgs = {
          template = writeShellScript "template" ''
            for (( i=1; i<=$#; i++)); do
              j=$((i+1))
              if [[ "''${!i}" == "-target" && "''${!j}" == *"darwin"* ]]; then
                # their flags must take precedence
                exec @unwrapped@ "$@" $NIX_CFLAGS_COMPILE
              fi
            done
            exec @wrapped@ "$@"
          '';
        };
      }
      ''
        unwrapped_bin=${stdenv.cc.cc}/bin
        wrapped_bin=${stdenv.cc}/bin

        mkdir -p $out/bin

        unwrapped=$unwrapped_bin/$CC wrapped=$wrapped_bin/$CC \
          substituteAll $template $out/bin/$CC
        unwrapped=$unwrapped_bin/$CXX wrapped=$wrapped_bin/$CXX \
          substituteAll $template $out/bin/$CXX

        chmod +x $out/bin/$CC $out/bin/$CXX
      '';

  wrappedLibs = [
    # To find all of them: rg -w wrap_elf

    # src/native/CMakeLists.txt
    freetype
    libjpeg
    libpng
    libtiff
    giflib
    libX11
    libXext
    libXrandr
    libXcursor
    # cocotron's X11 backend includes X11/extensions/XInput2.h (X11Touch.m).
    libXi
    libxkbfile
    cairo
    libglvnd
    fontconfig
    dbus
    libGLU

    # src/external/darling-dmg/CMakeLists.txt
    fuse3

    # src/CoreAudio/CMakeLists.txt
    ffmpeg
    pulseaudio
  ];

in
stdenv.mkDerivation (finalAttrs: {
  pname = "darling";
  version = "0.1.20260608-unstable-2026-12-30";

  src = fetchgit {
    # The swift submodule stores its prebuilt libraries through Git LFS, and
    # GitHub's source archives only contain the pointer files. Fetch the full
    # repository with submodules and LFS objects instead.
    # Keep this large recursive fetch from holding the generic source hash lock.
    name = "darling-source";
    url = "https://github.com/darlinghq/darling.git";
    rev = "0d45a13b83da047edc2dfa75c5a87907987d30cd";
    fetchSubmodules = true;
    fetchLFS = true;
    hash = "sha256-HEsMlzgau/ifyXI+ScZlOeltRA3+1az61MsH1raH7Io=";
    # Remove 500MB of dependency test files to get under Hydra output limit
    postFetch = ''
      rm -r $out/src/external/openjdk/test
      rm -r $out/src/external/libmalloc/tests
      rm -r $out/src/external/libarchive/libarchive/tar/test
    '';
  };

  outputs = [
    "out"
    "sdk"
  ];

  patches = [
    ./fuse3.patch
    # Keep XNU headers from shadowing glibc headers in host unit tests.
    ./host-test-headers.patch
    # Metal stubs (ENABLE_METAL=AUTO without Vulkan/LLVM) still need mslc headers.
    ./mslc-include-without-metal.patch
    # Avoid auto-synthesized CAMetalLayer ivars clashing with CAMetalLayerInternal.
    ./cametal-layer-dynamic-stub.patch
  ];

  postPatch = ''
            # We have to be careful - Patching everything indiscriminately
            # would affect Darwin scripts as well
            chmod +x src/external/bootstrap_cmds/migcom.tproj/mig.sh
            patchShebangs \
              src/external/bootstrap_cmds/migcom.tproj/mig.sh \
              src/external/darlingserver/scripts \
              src/external/darlingserver/tests/host \
              src/external/openssl_certificates/scripts

            substituteInPlace src/startup/CMakeLists.txt --replace-warn SETUID ""
            substituteInPlace src/external/basic_cmds/CMakeLists.txt --replace-warn SETGID ""

            # Nix has no /bin/mkdir or /bin/chmod, and bare commands would resolve to the Darling
            # targets, which makes the MIG custom command a dependency cycle.
            substituteInPlace cmake/mig.cmake --replace-warn /bin/mkdir ${coreutils}/bin/mkdir
            substituteInPlace src/external/bootstrap_cmds/CMakeLists.txt --replace-warn /bin/chmod ${coreutils}/bin/chmod

            # Upstream PR #1842 requires libsystem_kernel to publish DARLING_OS_* properties,
            # which is pending xnu submodule update (darling-xnu#46).
            substituteInPlace src/frameworks/CoreServices/CMakeLists.txt \
              --replace-warn 'if (NOT DARLING_OS_PRODUCT_VERSION OR NOT DARLING_OS_BUILD_VERSION)' \
                             'if (NOT DARLING_OS_PRODUCT_VERSION)
          set(DARLING_OS_PRODUCT_VERSION "26.4")
        endif()
        if (NOT DARLING_OS_BUILD_VERSION)
          set(DARLING_OS_BUILD_VERSION "25E246")
        endif()
        if (FALSE)'

            # This revision merged several stub-framework pulls that each added the
            # same add_subdirectory(), and CMake rejects the repeat as a duplicate
            # binary directory. Keep the first occurrence.
            awk '{ key = $0; gsub(/[[:space:]]+/, "", key);
                   if (key ~ /^add_subdirectory[(]/ && seen[key]++) next } { print }' \
              src/private-frameworks/CMakeLists.txt > private-frameworks.CMakeLists.txt.orig
            mv private-frameworks.CMakeLists.txt.orig src/private-frameworks/CMakeLists.txt

            # The pinned cocotron writes the image resolution with
            # kCGImageDestinationDPI, which ImageIO no longer exports. Upstream
            # cocotron fixed this in 433ed8cb5f by passing Onyx2D's own key.
            substituteInPlace src/external/cocotron/AppKit/NSBitmapImageRep.m \
              --replace-warn '#import <AppKit/NSView.h>' '#import <AppKit/NSView.h>
    #import <Onyx2D/O2ImageDestination.h>' \
              --replace-warn kCGImageDestinationDPI kO2ImageDestinationDPI

            # Top-level enable_testing() creates a phony `test` target in every subdirectory,
            # which conflicts with shell_cmds's `test` binary (output of test-bin).
            substituteInPlace CMakeLists.txt \
              --replace-warn "enable_testing()" ""

            # In sandbox package builds there are no running containers and no sudo.
            echo "exit 0" > tools/shutdown-user.sh

            unzip -p ${icuData} icudt78l.dat \
              | xz -9e -T0 -c > src/external/icu/darling/data/icudt78l.dat.xz

  '';

  nativeBuildInputs = [
    bison
    ccWrapperBypass
    cmake
    coreutils
    flex
    makeWrapper
    ninja
    pkg-config
    (python3.withPackages (ps: [ ps.pyyaml ]))
    unzip
    util-linux
    xz
  ]
  ++ lib.optional compilePy2Bytecode python2;
  buildInputs = wrappedLibs ++ [
    libbsd
    libxml2
    openssl
    stdenv.cc.libc.linuxHeaders
    systemdMinimal
  ];

  # Breaks valid paths like
  # Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/include
  dontFixCmake = true;

  # src/external/objc4 forces OBJC_IS_DEBUG_BUILD=1, which conflicts with NDEBUG
  # TODO: Fix in a better way
  cmakeBuildType = " ";

  cmakeFlags = [
    "-DTARGET_i386=OFF"
    "-DCOMPILE_PY2_BYTECODE=${if compilePy2Bytecode then "ON" else "OFF"}"
    "-DDARLINGSERVER_XDG_USER_DIR_CMD=${xdg-user-dirs}/bin/xdg-user-dir"
  ];

  env.NIX_CFLAGS_COMPILE = "-Wno-macro-redefined -Wno-unused-command-line-argument";

  # Linux .so's are dlopen'd by wrapgen during the build
  env.LD_LIBRARY_PATH = lib.makeLibraryPath wrappedLibs;

  # Breaks shebangs of Darwin scripts
  dontPatchShebangs = true;
  dontCheckForBrokenSymlinks = true;

  postInstall = ''
    # Install the SDK as a separate output
    mkdir -p $sdk

    sdkDir=$(readlink -f ../Developer)

    while read -r path; do
      dst="$sdk/Developer/''${path#$sdkDir}"

      if [[ -L "$path" ]]; then
        target=$(readlink -m "$path")
        if [[ -e "$target" && "$target" == "$NIX_BUILD_TOP"* && "$target" != "$sdkDir"* ]]; then
          # dereference
          cp -r -L "$path" "$dst"
        elif [[ -e "$target" ]]; then
          # preserve symlink
          cp -d "$path" "$dst"
        else
          # ignore symlink
          >&2 echo "Ignoring symlink $path -> $target"
        fi
      elif [[ -f $path ]]; then
        cp "$path" "$dst"
      elif [[ -d $path ]]; then
        mkdir -p "$dst"
      fi
    done < <(find $sdkDir)

    mkdir -p $sdk/bin
    cp src/external/cctools-port/cctools/ld64/src/*-ld $sdk/bin
    cp src/external/cctools-port/cctools/ar/*-{ar,ranlib} $sdk/bin
  '';

  postFixup = ''
    echo "Checking for references to $NIX_STORE in Darling root..."

    # The Linux binfmt helper and the host CLT linker legitimately link
    # against the Nix store, as do mldr and the host-side SANE shim it loads.
    storeRefs=$(grep -rl --exclude=mldr --exclude=darpath "$NIX_STORE" $out/libexec/darling \
      | grep -vxF \
        -e "$out/libexec/darling/bin/darling-binfmt" \
        -e "$out/libexec/darling/Library/Developer/DarlingCLT/usr/bin/ld" \
        -e "$out/libexec/darling/lib/libdarling-sane.so" || true)

    if [[ -n $storeRefs ]]; then
      echo "$storeRefs"
      echo "Found references to $NIX_STORE in Darling root (see above)"
      exit 1
    fi

    patchelf --add-rpath "${lib.makeLibraryPath wrappedLibs}:${addDriverRunpath.driverLink}/lib" \
      $out/libexec/darling/usr/libexec/darling/mldr
  '';

  passthru = {
    tests.nixos = testers.nixosTest (import ./test.nix { darling = finalAttrs.finalPackage; });
    updateScript = writeShellApplication {
      name = "update-darling";
      text = ''
        export UPDATE_NIX_ATTR_PATH="darling"

        nix-update() {
          ${
            lib.escapeShellArgs (nix-update-script {
              extraArgs = [ "--version=branch" ];
            })
          } "$@"
        }

        # nix-update writes the new revision and version before it fetches the
        # source for its hash, and that fetch pulls in every submodule and takes
        # a long time. If it is interrupted, the revision has moved but the hash
        # is stale, and later runs report "Not updating version" and leave the
        # mismatch in place. Recompute the hash for the pinned revision even
        # when its version has not changed. Building src with the existing hash
        # can reuse an older fixed-output result without fetching this revision.
        update_hash() {
          ${
            lib.escapeShellArgs (nix-update-script {
              extraArgs = [ "--version=skip" ];
            })
          } "$@"
        }

        # That fetch pulls every submodule (hundreds of MB), so a dropped
        # connection must not leave a stale hash behind: retry before failing.
        update_hash_retry() {
          local attempt
          for attempt in 1 2 3; do
            if update_hash "$@"; then
              return 0
            fi
            if [ "$attempt" -lt 3 ]; then
              echo "update-darling: hash recheck failed (attempt $attempt), retrying" >&2
              sleep $((attempt * 10))
            fi
          done
          return 1
        }

        # --version=branch can use a CI branch name as the base version. Keep
        # the base from the current version (the latest upstream release) and
        # only take the commit date from nix-update.
        package_file="$(git rev-parse --show-toplevel)/by-name/da/darling/package.nix"
        old_base="$(sed -n 's/^  version = "\(.*\)-unstable-[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]";$/\1/p' "$package_file")"
        normalize_version() {
          if [ -n "$old_base" ]; then
            sed -i -E "s|^(  version = \")[^\"]*-unstable-([0-9]{4}-[0-9]{2}-[0-9]{2})\";$|\1''${old_base}-unstable-\2\";|" "$package_file"
          fi
        }

        if ! nix-update "$@"; then
          normalize_version
          echo "nix-update failed; updating the hash for the pinned revision" >&2
          update_hash_retry || true
          exit 1
        fi

        normalize_version
        update_hash_retry "$@"
      '';
    };
  };

  meta = with lib; {
    description = "Open-source Darwin/macOS emulation layer for Linux";
    homepage = "https://www.darlinghq.org";
    changelog = "https://github.com/darlinghq/darling/releases";
    license = licenses.gpl3Plus;
    maintainers = with maintainers; [ zhaofengli ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "darling";
  };
})
