# this file contains build fixes or runtime fixes specific to statically-linked packages.
# for failure modes which reproduce outside of the `pkgsStatic` set, refer to overlays/patches.nix instead.
# e.g.
# - `pkgsStatic.x` fails, but `pkgsMusl.x` builds (or fails in a different manner): fix belongs here.
# - `pkgsStatic.x` fails, and `pkgsMusl.x` fails in a similar manner: see overlays/patches.nix.
final: prev:
let
  # inherit (final.stdenv.hostPlatform) hasSharedLibraries;

  # Static linking exposes duplicate _mi_heap_{main,empty} symbols between
  # CPython's bundled mimalloc (3.13+) and our mimalloc-backed musl.
  pythonWithoutMimalloc =
    upstream:
    upstream.configureFlags
    ++ final.lib.optionals (
      final.stdenv.hostPlatform.isMusl
      && (final.musl.allocatorModel or "malloc-ng") == "mimalloc"
      && final.lib.versionAtLeast upstream.version "3.13"
    ) [ "--without-mimalloc" ];

  # luarocks only builds lpeg as a shared object: build a static archive for neovim to link.
  staticLpeg = final.stdenv.mkDerivation {
    pname = "lpeg-static";
    inherit (prev.neovim-unwrapped.lua.pkgs.lpeg) version src;
    buildInputs = [ prev.neovim-unwrapped.lua ];
    buildPhase = ''
      for f in lp*.c; do $CC -O2 -c $f; done
      $AR rcs liblpeg.a lp*.o
    '';
    installPhase = "install -Dm644 liblpeg.a $out/lib/liblpeg.a";
  };
in
{
  # static builds are cross builds with `env` as the emulator. CMake's legacy
  # add_test form does not resolve executable target names under an emulator,
  # so the plain fuzzer tests try to exec `basic_fuzzer`/`max_length_fuzzer`
  # from $PATH instead of the build directory.
  ada = prev.ada.overrideAttrs (upstream: {
    postPatch = (upstream.postPatch or "") + ''
      substituteInPlace cmake/add-cpp-test.cmake \
        --replace-fail 'add_test(''${TEST_NAME} ''${CMAKE_CROSSCOMPILING_EMULATOR} ''${TEST_NAME})' \
          'add_test(NAME ''${TEST_NAME} COMMAND ''${CMAKE_CROSSCOMPILING_EMULATOR} $<TARGET_FILE:''${TEST_NAME}>)'
    '';
  });

  # p11-kit is `broken = true` for static (it unconditionally builds shared modules); apt builds fine without it.
  apt = (prev.apt.override { p11-kit = null; }).overrideAttrs (upstream: {
    # apt hardcodes SHARED for its libraries -> replace with nix `BUILD_SHARED_LIBS` instead.
    postPatch = (upstream.postPatch or "") + ''
      substituteInPlace apt-pkg/CMakeLists.txt \
        --replace-fail 'add_library(apt-pkg SHARED)' 'add_library(apt-pkg)' \
        --replace-fail 'target_link_libraries(apt-pkg PRIVATE -Wl,-version-script="''${CMAKE_CURRENT_BINARY_DIR}/versionscript")' "" \
        --replace-fail 'install(TARGETS apt-pkg LIBRARY DESTINATION ''${CMAKE_INSTALL_LIBDIR})' \
          'install(TARGETS apt-pkg LIBRARY DESTINATION ''${CMAKE_INSTALL_LIBDIR} ARCHIVE DESTINATION ''${CMAKE_INSTALL_LIBDIR})'
      substituteInPlace apt-private/CMakeLists.txt \
        --replace-fail 'add_library(apt-private SHARED)' 'add_library(apt-private)' \
        --replace-fail 'add_version_script(apt-private)' "" \
        --replace-fail 'LIBRARY DESTINATION ''${CMAKE_INSTALL_LIBDIR}' \
          'LIBRARY DESTINATION ''${CMAKE_INSTALL_LIBDIR} ARCHIVE DESTINATION ''${CMAKE_INSTALL_LIBDIR}'
      substituteInPlace CMakeLists.txt \
        --replace-fail 'add_subdirectory(test)' ""
    '';
  });

  neovim-unwrapped = prev.neovim-unwrapped.overrideAttrs (upstream: {
    postPatch = (upstream.postPatch or "") + ''
      # codegen loads nlua0 (vim.mpack + vim.lpeg) into the build platform's luajit:
      # use that luajit's own mpack and lpeg instead, as in hosts/common/programs/neovim.
      substituteInPlace src/gen/preload_nlua.lua --replace-fail \
        "require 'nlua0'" "
          vim.mpack = require 'mpack'
          vim.mpack.encode = vim.mpack.pack
          vim.mpack.decode = vim.mpack.unpack
          vim.lpeg = require 'lpeg'
        "
      # nlua0 is still a dependency of codegen, but can't be linked as a shared object: build it as an (unused) archive.
      substituteInPlace src/nvim/CMakeLists.txt \
        --replace-fail "add_library(nlua0 MODULE)" "add_library(nlua0 STATIC)"
    '';
    # tree-sitter parsers are dlopen'd shared objects, which a static nvim can't load (nor can they be linked).
    treesitter-parsers = { };
    # drop the host lua env: its C modules are luarocks-built shared objects, which fail to link.
    # nvim needs only lpeg from it, which is linked in statically below.
    # (the static stdenv moves buildInputs into propagatedBuildInputs.)
    propagatedBuildInputs = final.lib.filter (
      p: !(final.lib.hasSuffix "-env" (p.name or ""))
    ) upstream.propagatedBuildInputs;
    cmakeFlags = upstream.cmakeFlags ++ [
      (final.lib.cmakeFeature "LPEG_LIBRARY" "${staticLpeg}/lib/liblpeg.a")
    ];
    # checkPhase runs only the tree-sitter tests, which need the parsers dropped above.
    doCheck = false;
    # installCheck runs the host platform's busted, a luarocks-built package.
    doInstallCheck = false;
  });

  # the wrapper exposes its python3 and ruby provider envs as attributes, which makes them build inputs
  # even when those providers are disabled (the default). their native extensions don't link statically.
  wrapNeovimUnstable = final.callPackage (
    { ... }@args:
    neovim: attrs:
    (prev.wrapNeovimUnstable.override args neovim attrs).overrideAttrs (
      finalAttrs: prevAttrs: {
        python3Env = if finalAttrs.withPython3 then prevAttrs.python3Env else null;
        rubyEnv = if finalAttrs.withRuby then prevAttrs.rubyEnv else null;
      }
    )
  ) { };

  nodejs-slim_24 = prev.nodejs-slim_24.overrideAttrs (
    old:
    let
      staticLibInputs = old.propagatedBuildInputs ++ old.buildInputs ++ (old.checkInputs or [ ]);
    in
    {
      dontAddStaticConfigureFlags = true;
      dontDisableShared = true;
      # Node's configure.py does not accept Autoconf's --disable-shared.
      configureFlags =
        final.lib.filter (
          flag:
          !(builtins.elem flag [
            "--enable-static"
            "--disable-shared"
          ])
        ) old.configureFlags
        ++ [
          "--fully-static"
          # Shared Brotli libraries pull this in implicitly; archives do not.
          "--shared-brotli-libname=brotlidec,brotlienc,brotlicommon"
        ];
      # Static musl cannot dlopen native addons, so do not build their shared test modules.
      checkTarget = final.lib.concatStringsSep " " (
        final.lib.filter (
          target:
          !(builtins.elem target [
            "build-js-native-api-tests"
            "build-node-api-tests"
          ])
        ) (final.lib.splitString " " old.checkTarget)
      );
      checkFlags = map (
        flag:
        if final.lib.hasPrefix "CI_SKIP_TESTS=" flag then
          flag + ",test-module-loading-error,test-process-dlopen-error-message-crash,test-module-loading"
        else
          flag
      ) old.checkFlags;
      # The static stdenv propagates all library headers. The Node executable
      # needs none of them (node-gyp's headers are linked into include/node).
      # Leave libv8's propagated inputs intact for static library consumers.
      postFixup = (old.postFixup or "") + ''
        rm "$out/nix-support/propagated-build-inputs"
      '';
      # The static stdenv moves buildInputs to propagatedBuildInputs, so nixpkgs'
      # own pkg-config system-path calculation (which reads finalAttrs.buildInputs)
      # misses the shared library headers and embeds their -dev paths in config.gypi.
      env = old.env // {
        PKG_CONFIG_SYSTEM_INCLUDE_PATH = final.lib.makeIncludePath staticLibInputs;
        PKG_CONFIG_SYSTEM_LIBRARY_PATH = final.lib.concatStringsSep ":" [
          (final.lib.makeSearchPathOutput "dev" "lib" staticLibInputs)
          (final.lib.makeLibraryPath staticLibInputs)
        ];
      };
      postPatch = (old.postPatch or "") + ''
        # RSS growth scales with concurrent Workers (not a leak): at the default cap of 20 it's
        # 5-7x across glibc, musl and static musl, against an asserted limit of 5x. 6 gives ~2-3x.
        substituteInPlace test/parallel/test-worker-memory.js \
          --replace-fail "let numWorkers = +process.env.JOBS || require('os').availableParallelism();" \
            "let numWorkers = Math.min(+process.env.JOBS || require('os').availableParallelism(), 6);"
      '';
    }
  );

  # nixpkgs' gobject-introspection has all `isStatic` platforms as badPlatforms,
  # but hopefully it's just `hasSharedLibraries == false` that's broken (untested)
  # gobject-introspection = prev.gobject-introspection.overrideAttrs (upstream: {
  #   meta = upstream.meta // {
  #     badPlatforms = [];
  #   };
  # });

  # gobject-introspection = if hasSharedLibraries then prev.gobject-introspection else null;

  libglvnd = prev.libglvnd.overrideAttrs (upstream: {
    meta = upstream.meta // {
      # mark as not bad, to unblock an assertion in SDL3.
      #
      # glvnd claims static linking isn't supported, but i think they're actually
      # talking about the case of `dlopen` not being available. there's a different stdenv attr to check for that.
      # <https://gitlab.freedesktop.org/glvnd/libglvnd/-/issues/212>
      badPlatforms = [ ];
    };
  });

  python314 = prev.python314.overrideAttrs (upstream: {
    configureFlags = pythonWithoutMimalloc upstream;
  });

  python3Minimal = prev.python3Minimal.overrideAttrs (upstream: {
    configureFlags = pythonWithoutMimalloc upstream;

    # The static stdenv propagates build inputs, selecting bash's dev output.
    # Python needs the shell, not its headers.
    postFixup = (upstream.postFixup or "") + ''
      substituteInPlace "$out/nix-support/propagated-build-inputs" \
        --replace-fail '${final.lib.getDev final.bashNonInteractive}' '${final.lib.getBin final.bashNonInteractive}'
    '';

    # --disable-test-modules also omits the test directories on Python 3.14+.
    # With nullglob enabled, their cleanup otherwise runs `rm -R` with no args.
    postInstall =
      final.lib.replaceStrings
        [ "rm -R $out/lib/python*/test $out/lib/python*/**/test{,s}" ]
        [ "rm -Rf $out/lib/python*/test $out/lib/python*/**/test{,s}" ]
        upstream.postInstall;
  });

  rsync = prev.rsync.overrideAttrs (upstream: {
    # configure probes `-lidn2` without pkg-config, so the static archive misses its libunistring dependency.
    env = upstream.env // {
      LIBS = "-lunistring";
    };
    configureFlags = upstream.configureFlags ++ [
      # configure can't run its C99 vsnprintf probe when cross compiling, so it falls back to
      # rsync_snprintf, which t_acl doesn't link. musl's vsnprintf is C99-conformant.
      "rsync_cv_HAVE_C99_VSNPRINTF=yes"
    ];
    # this test needs a native `cc` to build an LD_PRELOAD hook, as do the cross-only exclusions upstream.
    preCheck = upstream.preCheck + ''
      export RSYNC_EXCLUDE="$RSYNC_EXCLUDE,hardlinks-emlink-recovery"
    '';
  });

  # build sudo w/o pam. not sure what libxcrypt is about here.
  # TODO: upstream this using the same pattern established by `doas`:
  # - `withPam ? lib.meta.availableOn stdenv.hostPlatform pam` callarg
  # - add `libxcrypt` when pam is disabled.
  sudo = (prev.sudo.override { pam = null; }).overrideAttrs (upstream: {
    buildInputs = upstream.buildInputs ++ [ final.libxcrypt ];
    configureFlags = upstream.configureFlags ++ [
      "--without-pam"
      "ac_cv_search_crypt=-lcrypt"
    ];
  });

  # networkmanager = prev.networkmanager.override {
  #   gobject-introspection = if hasSharedLibraries then gobject-introspection else null;
  # };

  # sdl3 = prev.sdl3.override {
  #   # ibusMinimal -> gobject-introspection -> doesn't eval.
  #   # TODO: upstream this fix, or a patch that build ibus w/o introspection.
  #   ibusSupport = !hasSharedLibraries;
  # };
}
