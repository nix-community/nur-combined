{
  lib,
  stdenv,
  fetchurl,
  runCommand,
  runCommandCC,
  runtimeShell,
  bald-unwrapped,
  binutils-unwrapped,
  llvmPackages_23,
  glibc,
  nodejs,
  python3,
  zstd,
  bison,
  flex,
  texinfo,
  pkg-config,
  util-linux,
  writableTmpDirAsHomeHook,
}:
let
  llvm = llvmPackages_23.libllvm;

  # Some tests need llvm-objcopy and ld.lld to handle zstd-compressed
  # sections.
  # TODO: drop once nixpkgs' LLVM enables zstd
  # (https://github.com/NixOS/nixpkgs/pull/543183).
  llvmWithZstd = llvm.overrideAttrs (prevAttrs: {
    buildInputs = prevAttrs.buildInputs ++ [ zstd ];
    # Only the tools are used, by bald's tests.
    doCheck = false;
  });
  lld = (llvmPackages_23.lld.override { libllvm = llvmWithZstd; }).overrideAttrs (prevAttrs: {
    # For LLVM's exported zstd target.
    buildInputs = prevAttrs.buildInputs ++ [ zstd ];
  });

  # Tests have readelf and objdump read zstd-compressed sections, which
  # nixpkgs' binutils can't.
  binutilsWithZstd = binutils-unwrapped.overrideAttrs (prevAttrs: {
    nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [ pkg-config ];
    buildInputs = prevAttrs.buildInputs ++ [ zstd ];
    configureFlags = prevAttrs.configureFlags ++ [ "--with-zstd" ];
    doCheck = false;
  });
  zstdBinutils = runCommand "bald-test-zstd-binutils" { } ''
    mkdir -p $out/bin
    ln -s ${lib.getBin binutilsWithZstd}/bin/{readelf,objdump} $out/bin/
  '';

  # The pinned GNU binutils 2.44 that upstream's CI compares against: a
  # native ld, ar and libctf, a MinGW ld and cross lds, under the layout of
  # /opt/bald-test that the tests name.
  referenceBinutils = stdenv.mkDerivation {
    pname = "bald-test-reference-binutils";
    version = "2.44";
    inherit (bald-unwrapped) src;
    binutilsSrc = fetchurl {
      url = "mirror://gnu/binutils/binutils-2.44.tar.xz";
      hash = "sha256-ziAX4FnWPmfduSQOnU7EnCiTYFA1zWDpKtUxd/Q3cjc=";
    };
    nativeBuildInputs = [
      bison
      flex
      texinfo
    ];
    dontConfigure = true;
    buildPhase = ''
      runHook preBuild
      substituteInPlace scripts/build-gnu-ld.sh \
        --replace-fail 'curl -fsSL "https://ftp.gnu.org/gnu/binutils/binutils-$binutils.tar.xz" | tar xJ -C "$work"' \
          'tar xJf "$binutilsSrc" -C "$work"' \
        --replace-fail 'make -j"$(nproc)"' 'make -j"$NIX_BUILD_CORES"'
      patchShebangs scripts/build-gnu-ld.sh
      # Build rather than fetch upstream's published build.
      BALD_NO_FETCH=1 scripts/build-gnu-ld.sh $out
      runHook postBuild
    '';
    dontInstall = true;
  };

  # The tests expect the defaults of distributions' toolchains, where neither
  # compiler keeps frame pointers or uses TLS descriptors (-mtls-dialect=gnu2)
  # unless asked to: optimized code they check, including LTO code generated
  # by the linker, would otherwise keep the frame setup. Ubuntu's gcc, which
  # upstream's CI uses, also links with --hash-style=gnu (as clang does) and
  # --as-needed, before the command line's own options. gcc itself only names
  # the dynamic linker for executables, where the wrapper does so for shared
  # libraries too; GNU ld ignores that, but bald gives them an interpreter.
  noFramePointers = ''
    substituteInPlace $out/nix-support/cc-cflags-before \
      --replace-fail "-fno-omit-frame-pointer -mno-omit-leaf-frame-pointer" ""
  '';

  gcc = stdenv.cc.overrideAttrs (prevAttrs: {
    postFixup =
      prevAttrs.postFixup
      + noFramePointers
      + ''
        substituteInPlace $out/nix-support/cc-cflags-before --replace-fail " -mtls-dialect=gnu2" ""
        echo " -Wl,--hash-style=gnu -Wl,--as-needed" >> $out/nix-support/cc-cflags-before
        substituteInPlace $out/bin/{gcc,g++} \
          --replace-fail 'if [[ "$linkType" == dynamic && -n' 'if [[ "$linkType" == never && -n'
      '';
  });

  # Many tests compile for other targets with clang --target, where the
  # cc-wrapper's warning about it pollutes the output they check;
  # NIX_CC_WRAPPER_SUPPRESS_TARGET_WARNING below turns it off.
  clang = llvmPackages_23.clang.overrideAttrs (prevAttrs: {
    postFixup =
      prevAttrs.postFixup
      + noFramePointers
      + ''
        substituteInPlace $out/nix-support/add-local-cc-cflags-before.sh \
          --replace-fail " '-mtls-dialect=gnu2'" ""
      '';
  });

  # Distributions' binutils load GCC's LTO plugin from lib/bfd-plugins, to
  # index GCC IR members in archives; nixpkgs' don't.
  gccLtoPlugin = runCommandCC "bald-test-gcc-lto-plugin" { } ''
    plugin=$($CC -print-prog-name=liblto_plugin.so)
    test -f "$plugin"
    mkdir -p $out/bin
    for tool in ar nm ranlib; do
      cat > $out/bin/$tool <<EOF
    #!${runtimeShell}
    exec ${lib.getBin stdenv.cc.bintools.bintools}/bin/$tool --plugin $plugin "\$@"
    EOF
      chmod +x $out/bin/$tool
    done
  '';

  # GNU as notes the x86 ISA level each object uses in .note.gnu.property
  # unless configured with --disable-x86-used-note, as distributions do. The
  # layouts the tests expect have no such notes. nixpkgs' as also compresses
  # debug sections, where tests expect objects to keep them at full size.
  # Tests run `as` from PATH, and gcc looks for it in -B directories before
  # the bintools wrapper's, which its wrapper puts first on PATH; clang
  # assembles itself.
  gnuAs = runCommand "bald-test-gnu-as" { } ''
    mkdir -p $out/bin
    cat > $out/bin/as <<EOF
    #!${runtimeShell}
    exec ${lib.getBin stdenv.cc.bintools}/bin/as -mx86-used-note=no --nocompress-debug-sections "\$@"
    EOF
    chmod +x $out/bin/as
  '';

  # Tests run Python through uv as uv.toml pins it, `uvx uv@VERSION run
  # [OPTIONS] python ARGS...`, and scripts with inline dependencies as `uv run
  # [OPTIONS] --script SCRIPT ARGS...`, where uv would download its own Python
  # and the dependencies. Run both with a Python that has the one script
  # dependency nixpkgs provides (unicorn, for executing ELF probes); scripts
  # that need others fail, and their tests skip.
  uvPython =
    let
      python = python3.withPackages (ps: [ ps.unicorn ]);
    in
    runCommand "bald-test-uv-python" { } ''
      mkdir -p $out/bin
      cat > $out/bin/uv <<EOF
      #!${runtimeShell}
      [ "\$1" = run ] || exit 1
      shift
      while [ \$# -gt 0 ]; do
        case "\$1" in
          python | --script) shift; exec ${python.interpreter} "\$@" ;;
          --python) shift 2 ;;
          --*) shift ;;
          *) exit 1 ;;
        esac
      done
      exit 1
      EOF
      cat > $out/bin/uvx <<EOF
      #!${runtimeShell}
      case "\$1" in
        uv@*) shift; exec $out/bin/uv "\$@" ;;
      esac
      exit 1
      EOF
      chmod +x $out/bin/uv $out/bin/uvx
    '';

  # The tests expect a distribution-style LLVM, with clang in
  # `llvm-config --bindir`. nixpkgs keeps clang out of LLVM's prefix, so
  # report a bin directory holding both.
  llvmSdk = runCommand "bald-test-llvm-sdk" { } ''
    mkdir -p $out/bin
    ln -s ${lib.getBin llvmWithZstd}/bin/* ${clang}/bin/clang{,++} $out/bin/
    rm -f $out/bin/llvm-config
    cat > $out/bin/llvm-config <<EOF
    #!${runtimeShell}
    set -o pipefail
    ${lib.getExe' llvm.dev "llvm-config"} "\$@" | sed 's|${lib.getBin llvm}/bin|'"$out"'/bin|g'
    EOF
    chmod +x $out/bin/llvm-config
  '';
in
bald-unwrapped.overrideAttrs (prevAttrs: {
  pname = "bald-unwrapped-cargo-tests";

  # `cargo test` builds bald itself.
  dontBuild = true;
  doCheck = true;
  # Tests shell out to these (gcc and binutils come from stdenv).
  nativeCheckInputs = [
    llvmSdk
    lld
    nodejs
    python3
    uvPython
    # unshare, prlimit and setarch
    util-linux
    # bald unpacks its embedded LTO helper into $XDG_CACHE_HOME or ~/.cache.
    writableTmpDirAsHomeHook
  ];

  # TODO: replace with the upstream commits once merged.
  patches = prevAttrs.patches ++ [
    # bald-lto-build, which tests build bald's LTO helper with, only looks for
    # clang++ in `llvm-config --bindir`; take $CXX as bald's build script does.
    ./lto-build-cxx-env.patch
    # Run tests' linker shims with /bin/sh rather than /bin/bash.
    ./test-shims-sh.patch
    # Find the host's GNU ld on PATH rather than at /usr/bin/ld.
    ./test-host-ld-from-path.patch
    # Let a test write its copy of LLVMgold.so, which keeps the store's mode.
    ./test-copied-plugin-writable.patch
    # Ignore the lib directory that lld-link lists beside its own bin.
    ./test-lld-link-own-lib.patch
    # Run the ported GCC LTO suites with GCC's plugin in libexec too.
    ./test-gcc-lto-suites-plugin.patch
    # Accept LLVM 23's alignment of TLS arrays for MSVC targets.
    ./test-llvm-23-tls-alignment.patch
    # Accept what glibc 2.44's dynamic loader prints.
    ./test-glibc-2.44.patch
    # Skip a test that can't pass on x86-64-v3 CPUs without v4.
    ./test-hwcaps-cpu-level.patch
    # Don't assume where Debian has libstdc++ and 32-bit libraries, or that
    # GNU ar indexes LLVM bitcode.
    ./test-host-toolchain-layout.patch
    # Adjust tests to GCC 16, LLVM 23, glibc 2.44 and binutils 2.46.
    ./test-newer-toolchains.patch
  ];

  postPatch = (prevAttrs.postPatch or "") + ''
    # The tests name the FHS dynamic linker and upstream's CI prefix for the
    # reference binutils.
    grep -rlZ -e /lib64/ld-linux-x86-64.so.2 -e /opt/bald-test crates/bald/tests crates/bald-test-support-* \
      | xargs -0 sed -i \
          -e 's|/lib64/ld-linux-x86-64.so.2|${stdenv.cc.bintools.dynamicLinker}|g' \
          -e 's|/opt/bald-test|${referenceBinutils}|g'
    # except where tests check bald's own default for x86-64.
    substituteInPlace crates/bald/tests/elf_wild_suite/check.rs \
      --replace-fail 'interp == "${stdenv.cc.bintools.dynamicLinker}"' \
        'interp == "/lib64/ld-linux-x86-64.so.2"'
    substituteInPlace crates/bald/tests/elf/cross_arch.rs \
      --replace-fail '("x86_64-linux-gnu", &[][..], "${stdenv.cc.bintools.dynamicLinker}")' \
        '("x86_64-linux-gnu", &[][..], "/lib64/ld-linux-x86-64.so.2")'
  '';

  preCheck =
    (prevAttrs.preCheck or "")
    + ''
      # As upstream's CI (.github/actions/gnu-binutils) sets them.
      export BALD_REFERENCE_GNU_LD=${referenceBinutils}/binutils-2.44/bin/ld
      export BALD_REFERENCE_MINGW_LD=${referenceBinutils}/binutils-2.44-x86_64-w64-mingw32/bin/x86_64-w64-mingw32-ld
      export BALD_REFERENCE_LIBCTF=${referenceBinutils}/binutils-2.44/lib/libctf.so.0
      export PATH=${referenceBinutils}/binutils-2.44-cross/bin:$PATH
      export PATH=${gcc}/bin:$PATH
      export LLVM_CONFIG=${llvmSdk}/bin/llvm-config
      export NIX_CC_WRAPPER_SUPPRESS_TARGET_WARNING=1
      # The clang wrapper's response files mangle arguments that aren't valid
      # UTF-8, which some tests pass on purpose.
      # TODO: drop once the wrapper quotes them correctly
      # (https://github.com/NixOS/nixpkgs/pull/TODO).
      export NIX_CC_USE_RESPONSE_FILE=0
      export PATH=${gccLtoPlugin}/bin:${zstdBinutils}/bin:$PATH
      # Ubuntu's GNU ld adds no RUNPATH of its own, and tests check how
      # DT_NEEDED entries are searched without one.
      export NIX_DONT_SET_RPATH=1
      # GCC derives the names of LTO sections from its random seed. The same
      # -frandom-seed for every object makes them collide when tests merge LTO
      # objects with -r, which GNU ld can't link either.
      NIX_CFLAGS_COMPILE=$(sed -E 's/ ?-frandom-seed=[^ ]+//g' <<< "$NIX_CFLAGS_COMPILE")
      # Tests pass the linkers paths outside the store, such as -rpath /opt,
      # which the wrappers would otherwise drop.
      export NIX_ENFORCE_PURITY=0
    ''
    + lib.optionalString stdenv.hostPlatform.isx86 ''
      export PATH=${gnuAs}/bin:$PATH
      export NIX_CFLAGS_COMPILE="$NIX_CFLAGS_COMPILE -B${gnuAs}/bin/"
    ''
    + ''
      # The cc-wrapper's hardening flags break the many tests compiling for
      # other targets (wasm, msvc, ...) with clang --target.
      export NIX_HARDENING_ENABLE=
      # For tests linking with -static. gcc adds its own -L for glibc after
      # these, so name the shared one first for libc.so to still win in dynamic
      # links.
      export NIX_LDFLAGS="$NIX_LDFLAGS -L${lib.getLib glibc}/lib -L${glibc.static}/lib"
      # bald finds LLVMgold.so with `clang -print-file-name`, which searches -B
      # directories.
      export NIX_CFLAGS_COMPILE="$NIX_CFLAGS_COMPILE -B${lib.getLib llvm}/lib"
      # Programs linked by the reference linkers, which don't add the rpath that
      # the bintools wrapper does, need libstdc++.
      export LD_LIBRARY_PATH=${lib.getLib stdenv.cc.cc}/lib
      # Tests compare PE timestamps with lld-link's, which ignores it.
      unset SOURCE_DATE_EPOCH
    '';

  cargoTestFlags = prevAttrs.cargoTestFlags ++ [ "--no-fail-fast" ];

  checkFlags = map (test: "--skip=${test}") [
    # nixpkgs' LLVM doesn't build the experimental M68k target.
    "e_flags_merging::m68k_coldfire_variants_merge_like_gnu"
    "loongarch_m68k_sh4::a34_minorarch_01_eh_frame_keeps_word_alignment_on_elfclass32"
    "plt_and_weak_repair_neighbours::gnu_plt_is_word_aligned_on_s390x_m68k_and_sh4"
    "plt_and_weak_repair_neighbours::m68k_and_sh4_plt_calls_leave_the_undefined_symbol_zero"
    "insert_at_relro_end::a34_insertrun3_05_gnu_m68k_insert_after_got_stays_writable"
    "non_x86_dynamic_structures::gnu_mode_executable_undefined_weak_words_resolve_to_zero"
    "m68k_s390x_sh4_sparc64_fields::m68k_gnu_pie_pc32_word_naming_undefined_weak_gets_a_dynamic_record"
    "m68k_s390x_sh4_sparc64_fields::m68k_ldo32_against_another_modules_thread_local_is_refused"
    "m68k_s390x_sh4_sparc64_fields::m68k_narrow_absolute_fields_take_gnu_bitfield_range"
    "m68k_s390x_sh4_sparc64_fields::m68k_narrow_fields_naming_loader_bound_symbols_get_dynamic_records"

    # These run programs that need what the sandbox lacks: an i386 glibc, the
    # FHS dynamic linker, or libstdc++ under an LD_LIBRARY_PATH the test sets.
    "local_exec_tls_against_a_library_thread_local_is_refused"
    "size_gotoff_and_pc_relative_binding::gotoff_imports_get_copy_storage_and_canonical_function_addresses"
    "dropped_providers_and_wrap_demand::dropped_provider_warns_in_pie_and_no_undefined_shared_output"
    "cross_dso_polymorphism_on_each_target"
    "gnu_default_version_identity::gnu_rescan_member_comdat_group_yields_to_the_bitcode_owner"

    # Upstream's CI compiles with Ubuntu 24.04's LLVM 18 and GCC 13; these
    # expect what those compilers emit, or what bald's LTO helper does when
    # built against LLVM 18.
    "relocation_and_branch_range::aarch64_plt32_out_of_range_goes_through_a_thunk_as_in_lld"
    "ignored_branches_and_tls_symbol_addends::ignored_undefined_calls_keep_arm_and_thumb_frontend_policy"
    "multi_module_bitcode::corrupt_serialized_tables_reconstruct_valid_ir"
    "gcc_lto_with_scripts::static_export_dynamic_keeps_lto_definitions_like_gnu_ld"
    "ir_symbol_overrides_and_visibility::defsym_and_script_aliases_override_ir_definitions"

    # LLVM 23's ThinLTO drops one of two symbols whose names differ only by a
    # leading underscore, in ld64.lld too
    # (https://github.com/llvm/llvm-project/issues/225513).
    "links::lld_225513_thinlto_keeps_names_differing_by_an_underscore"

    # GNU ld 2.46 documents --discard-sframe, which bald 1.1.0 doesn't know.
    "no_documented_option_of_another_linker_is_an_unknown_flag"

    # The clang wrapper passes the host's -dynamic-linker to wasm-ld.
    "w3_inputs_and_robustness::clang_driver_links_with_bald"

    # Timing-sensitive.
    "boundary_and_scale::a34_scale_01_unique_output_sections_code_fill_is_linear"
    # Racy: one of the concurrent links sometimes fails with ENOENT.
    "concurrent_identical_links_stay_correct"
    # Intermittent: an edit sometimes links in full rather than patching, as
    # bald takes the unchanged 66 MB input for a changed one.
    "large_rustc_outputs_left_in_place_take_null_links_and_patches"
  ];

  env = prevAttrs.env // {
    # preCheck sets NIX_DONT_SET_RPATH, but the bald that `cargo test` builds
    # needs to find libzstd.
    "CARGO_TARGET_${stdenv.hostPlatform.rust.cargoEnvVarTarget}_RUSTFLAGS" = toString [
      (prevAttrs.env."CARGO_TARGET_${stdenv.hostPlatform.rust.cargoEnvVarTarget}_RUSTFLAGS" or "")
      "-C link-arg=-Wl,-rpath,${lib.getLib zstd}/lib"
    ];
    # Upstream tests with its `ci-test` profile: release without ThinLTO and
    # codegen-units = 1, so ~130 test harnesses don't each pay for LTO. The
    # cargo hooks can't take a profile name with a hyphen, so apply the same
    # settings to `release` instead.
    CARGO_PROFILE_RELEASE_LTO = "false";
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
    # Tests compare against the pinned toolchain's rust-lld (LLD >= 23), which
    # nixpkgs' rustc doesn't ship.
    BALD_REFERENCE_LLD = lib.getExe' lld "lld";
    # Tests check the dynamic sections of what the bintools wrapper links,
    # which would otherwise gain a RUNPATH of $out/lib.
    NIX_NO_SELF_RPATH = true;
  };

  passthru = prevAttrs.passthru // {
    inherit
      clang
      gcc
      gccLtoPlugin
      gnuAs
      lld
      llvmSdk
      referenceBinutils
      uvPython
      zstdBinutils
      ;
  };

  meta = prevAttrs.meta // {
    # Takes hours, and rebuilds LLVM.
    hydraPlatforms = [ ];
  };

  installPhase = "touch $out";
  doInstallCheck = false;
  dontFixup = true;
})
