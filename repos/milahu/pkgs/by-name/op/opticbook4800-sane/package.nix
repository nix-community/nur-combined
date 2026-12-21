# based on
# https://github.com/egofree71/opticbook4800-sane/blob/main/tools/install_opticbook4800.sh
# https://github.com/egofree71/opticbook4800-sane/blob/main/tools/build_sane_backend.sh

{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  # sane-utils,
  pkg-config,
  libusb1,
  # libsane,
  # sane,
  sane-backends,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "opticbook4800-sane";
  version = "1.0.1-1";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "egofree71";
    repo = "opticbook4800-sane";
    tag = "v${finalAttrs.version}";
    hash = "sha256-nmMZsm6PjCgZONu+4OilOSXMIJnH1fq4b+pm9UeTLlw=";
  };

  nativeBuildInputs = [
    python3
    # sane-utils
    pkg-config
  ];

  buildInputs = [
    libusb1
    # libsane
    # sane
    sane-backends
  ];

  buildPhase = ''
    cxx=''${CXX:-g++}

    path_gates=(
        -DOPTICBOOK4800_ENABLE_HOME_RECOVERY_USB
        -DOPTICBOOK4800_ENABLE_SCAN300_USB
        -DOPTICBOOK4800_ENABLE_SCAN300_FULL_USB
        -DOPTICBOOK4800_ENABLE_LOCK_POSITION_USB
        -DOPTICBOOK4800_ENABLE_SUCCESSIVE_SCAN_USB
    )

    pkg-config --exists libusb-1.0 || { echo 'libusb-1.0-0-dev is missing' >&2; exit 1; }
    # dont overwrite the out variable
     # out=build/libsane-opticbook4800.so.1
    out_so=build/libsane-opticbook4800.so.1
    mode_flags=(-DOPTICBOOK4800_ENABLE_SANE_BACKEND_USB)
    mode_inputs=()
    read -r -a link <<< "$(pkg-config --libs libusb-1.0)"

    # Package tooling supplies whitespace-separated compiler/linker options.
    # No eval: flags are arguments, not shell commands. Retain the original
    # interactive and simulation builds and keep the qualified -O1, PIC and
    # no-LTO policy even when distribution flags contain a different -O level.
    package_cpp=() package_cxx=() package_ld=() package_policy=()
    if [[ "$1" == --hardware-package ]]; then
        read -r -a package_cpp <<< "''${CPPFLAGS:-}"
        read -r -a package_cxx <<< "''${CXXFLAGS:-}"
        read -r -a package_ld <<< "''${LDFLAGS:-}"
        package_policy=(-fno-lto)
    fi

    printf '#include <sane/sane.h>\n' | "$cxx" "''${package_cpp[@]}" "''${package_cxx[@]}" -E -x c++ - >/dev/null 2>&1 ||
        { echo 'libsane-dev (SANE headers) is missing' >&2; exit 1; }

    read -r -a sources <<< "$(python3 -c "
    import sys; sys.path.insert(0, 'tools')
    from opticbook4800_sources import SANE_SOURCES, SOURCES
    print(' '.join(SANE_SOURCES + tuple('sane/backend/opticbook4800/' + s for s in SOURCES)))")"
    mkdir -p "$(dirname "$out_so")"
    # -O1 as in the documented trial-tool build that was physically validated
    # Keep the qualified optimization level.
    # Warning flags do not change code generation.
    # -Wl,--build-id writes the identifier that the scanner.log environment banner
    # reports, so a log can be matched to the exact binary. OPTICBOOK4800_DEBUG_INFO=1
    # adds -g (debug symbols for gdb/coredumpctl/addr2line); it does not change the
    # generated code. See docs/TROUBLESHOOTING.md.
    # Linux/ELF: keep process-local admission/incident provenance across SANE's
    # exit/dlclose/reinit cycles. Previously GNU unique C++ exports incidentally
    # pinned the DSO on glibc; make that lifetime explicit while hiding them.
    # Explicit sane_exit still closes the handle, joins and releases all resources.
    debug_flags=()
    if [ "''${OPTICBOOK4800_DEBUG_INFO:-0}" = 1 ]; then debug_flags=(-g); fi
    warning_flags=()
    if [ "''${OPTICBOOK4800_WERROR:-0}" = 1 ]; then warning_flags=(-Werror); fi

    set -x

    "$cxx" "''${package_cpp[@]}" "''${package_cxx[@]}" "''${package_ld[@]}" "''${package_policy[@]}" \
        -std=c++11 -Wall -Wextra "''${warning_flags[@]}" -pedantic -O1 -fPIC -shared -fvisibility=hidden \
        -Wshadow -Wconversion -Wsign-conversion ''${debug_flags[@]+"''${debug_flags[@]}"} \
        "''${path_gates[@]}" "''${mode_flags[@]}" \
        "''${mode_inputs[@]}" "''${sources[@]}" -pthread "''${link[@]}" -Wl,--no-undefined \
        -Wl,--version-script=sane/standalone/opticbook4800.exports -Wl,-z,nodelete \
        -Wl,--build-id -Wl,-soname,libsane-opticbook4800.so.1 -o "$out_so"

    set +x

    echo "Built $out_so"
  '';

  installPhase = ''
    mkdir -p $out/lib
    cp -v $out_so $out/lib

    mkdir -p $out/etc/udev/rules.d
    cp -v -t $out/etc/udev/rules.d sane/udev/70-opticbook4800.rules
    cp -v -t $out/etc/udev/rules.d sane/udev/99-opticbook4800.rules
  '';

  passthru.updateScript = nix-update-script { };

  passthru = {
    saneBackendNames = [ "opticbook4800" ];
  };

  meta = {
    description = "Open-source SANE driver for the Plustek OpticBook 4800 book scanner on Linux";
    homepage = "https://github.com/egofree71/opticbook4800-sane";
    changelog = "https://github.com/egofree71/opticbook4800-sane/releases/tag/${finalAttrs.src.tag}";
    license = with lib.licenses; [
      gpl2Only
      gpl2Plus
      cc0
    ];
    maintainers = with lib.maintainers; [ ];
    mainProgram = "opticbook4800-sane";
    platforms = lib.platforms.all;
  };
})
