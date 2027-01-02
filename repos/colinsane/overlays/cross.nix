# this file contains build fixes or runtime fixes specific to cross compiling.
# for failure modes which reproduce outside of the `pkgsCross` set, refer to overlays/patches.nix instead.
# e.g.
# - `pkgsCross.aarch64-multiplatform.x` fails, but `pkgs.x` builds and `pkgsMusl.x` builds: fix belongs here.
# - `pkgsCross.aarch64-multiplatform.x` fails, and `pkgs.x` fails in a similar manner: see overlays/patches.nix.
#
# tracking:
# - all cross compilation PRs: <https://github.com/NixOS/nixpkgs/labels/6.topic%3A%20cross-compilation>
# - potential idiom to fix cross cargo-inside-meson: <https://github.com/NixOS/nixpkgs/pull/434878>
#
# package overrides throughout this file are (with exception) sorted alphabetically by attrname
final: prev:
let
  inherit (prev) lib;
  ## package override helpers
  # addInputs = { buildInputs ? [], nativeBuildInputs ? [], depsBuildBuild ? [] }: pkg: pkg.overrideAttrs (upstream: {
  #   buildInputs = upstream.buildInputs or [] ++ buildInputs;
  #   nativeBuildInputs = upstream.nativeBuildInputs or [] ++ nativeBuildInputs;
  #   depsBuildBuild = upstream.depsBuildBuild or [] ++ depsBuildBuild;
  # });
  # addNativeInputs = nativeBuildInputs: addInputs { inherit nativeBuildInputs; };
  # addBuildInputs = buildInputs: addInputs { inherit buildInputs; };
  # addDepsBuildBuild = depsBuildBuild: addInputs { inherit depsBuildBuild; };
  # mvToNativeInputs = nativeBuildInputs: mvInputs { inherit nativeBuildInputs; };
  # mvToBuildInputs = buildInputs: mvInputs { inherit buildInputs; };
  # mvToDepsBuildBuild = depsBuildBuild: mvInputs { inherit depsBuildBuild; };
  # rmInputs = { buildInputs ? [], depsBuildBuild ? [], nativeBuildInputs ? [] }: pkg: pkg.overrideAttrs (upstream: {
  #   buildInputs = lib.filter
  #     (p: !lib.any (rm: p == rm || (p ? name && rm ? name && p.name == rm.name)) buildInputs)
  #     (upstream.buildInputs or [])
  #   ;
  #   depsBuildBuild = lib.filter
  #     (p: !lib.any (rm: p == rm || (p ? name && rm ? name && p.name == rm.name)) depsBuildBuild)
  #     (upstream.depsBuildBuild or [])
  #   ;
  #   nativeBuildInputs = lib.filter
  #     (p: !lib.any (rm: p == rm || (p ? name && rm ? name && p.name == rm.name)) nativeBuildInputs)
  #     (upstream.nativeBuildInputs or [])
  #   ;
  # });
  # rmBuildInputs = buildInputs: rmInputs { inherit buildInputs; };
  # rmNativeInputs = nativeBuildInputs: rmInputs { inherit nativeBuildInputs; };
  # move items from buildInputs into nativeBuildInputs, or vice-versa.
  # arguments represent the final location of specific inputs.
  # mvInputs = { buildInputs ? [], depsBuildBuild ? [], nativeBuildInputs ? [] }: pkg:
  #   addInputs { inherit buildInputs depsBuildBuild nativeBuildInputs; }
  #   (
  #     rmInputs
  #       {
  #         buildInputs = depsBuildBuild ++ nativeBuildInputs;
  #         depsBuildBuild = buildInputs ++ nativeBuildInputs;
  #         nativeBuildInputs = buildInputs ++ depsBuildBuild;
  #       }
  #       pkg
  #   );

  # build a GI_TYPELIB_PATH out of some packages, useful for build-time tools which otherwise
  # try to load gobject-introspection files for the wrong platform (e.g. `gjspack`).
  # typelibPath = pkgs: lib.concatStringsSep ":" (map (p: "${lib.getLib p}/lib/girepository-1.0") pkgs);

  # `cargo` which adds the correct env vars and `--target` flag when invoked from meson build scripts.
  # use like `foo = prev.foo.override { cargo = crossCargo; }`.
  # the nixpkgs-upstreaming compatible patch looks more like this:
  # - <https://github.com/NixOS/nixpkgs/pull/437748/files>
  # 1. `env.CARGO_BUILD_TARGET = stdenv.hostPlatform.rust.rustcTargetSpec;`
  # 2. `postPatch += ...` to patch `rust_target` to `'${stdenv.hostPlatform.rust.cargoShortTarget}'` in meson.build
  # crossCargo = let
  #   inherit (final.pkgsBuildHost) cargo;
  #   inherit (final.rust.envVars) setEnv rustHostPlatformSpec;
  # in (final.pkgsBuildBuild.writeShellScriptBin "cargo" ''
  #   targetDir=target
  #   isFlavored=
  #   outDir=
  #   profile=

  #   cargoArgs=("$@")
  #   nextIsOutDir=
  #   nextIsProfile=
  #   nextIsTargetDir=
  #   for arg in "''${cargoArgs[@]}"; do
  #     if [[ -n "$nextIsOutDir" ]]; then
  #       nextIsOutDir=
  #       outDir="$arg"
  #     elif [[ -n "$nextIsProfile" ]]; then
  #       nextIsProfile=
  #       profile="$arg"
  #     elif [[ -n "$nextIsTargetDir" ]]; then
  #       nextIsTargetDir=
  #       targetDir="$arg"
  #     elif [[ "$arg" = "build" ]]; then
  #       isFlavored=1
  #     elif [[ "$arg" = "--artifact-dir" ]]; then
  #       nextIsOutDir=1
  #     elif [[ "$arg" = "--profile" ]]; then
  #       nextIsProfile=1
  #     elif [[ "$arg" = "--release" ]]; then
  #       profile=release
  #     elif [[ "$arg" = "--target-dir" ]]; then
  #       nextIsTargetDir=1
  #     fi
  #   done

  #   extraFlags=()

  #   # not all subcommands support flavored arguments like `--target`
  #   if [ -n "$isFlavored" ]; then
  #     # pass the target triple to cargo so it will cross compile
  #     # and fix so it places outputs in the same directory as non-cross, see: <https://doc.rust-lang.org/cargo/guide/build-cache.html>
  #     extraFlags+=(
  #       --target "${rustHostPlatformSpec}"
  #       -Z unstable-options
  #     )
  #     if [ -z "$outDir" ]; then
  #       extraFlags+=(
  #         --artifact-dir "$targetDir"/''${profile:-debug}
  #       )
  #     fi
  #   fi

  #   exec ${setEnv} "${lib.getExe cargo}" "$@" "''${extraFlags[@]}"
  # '').overrideAttrs {
  #   inherit (cargo) meta;
  # };
in
prev.lib.composeManyExtensions [
  (
    _: prev: with final; {
      # default-gcc-version = 15;

      # binutils = prev.binutils.override {
      #   # fix that resulting binary files would specify build #!sh as their interpreter.
      #   # dtrx is the primary beneficiary of this.
      #   # this doesn't actually cause mass rebuilding.
      #   # note that this isn't enough to remove all build references:
      #   # - expand-response-params still references build stuff.
      #   shell = runtimeShell;
      # };

      # 2026-11-17: still required
      # aws-lc = prev.aws-lc.override {
      #   # Go only builds native generators, including the separate symbol-extraction derivation.
      #   inherit (pkgsBuildBuild) go;
      # };

      # 2026-12-26: still required
      clapper-enhancers = prev.clapper-enhancers.overrideAttrs (prevAttrs: {
        nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [
          buildPackages.mesonEmulatorHook
        ];
      });

      # 2026-10-03: still required
      # 2026-01-27: upstreaming is unblocked, but a cleaner solution than this doesn't seem to exist yet
      # confy = prev.confy.overrideAttrs (upstream: {
      #   # meson's `python.find_installation` method somehow just doesn't support cross compilation.
      #   # - <https://mesonbuild.com/Python-module.html#find_installation>
      #   # so, build it to target build python, then patch in the host python
      #   nativeBuildInputs = upstream.nativeBuildInputs ++ [
      #     python3.pythonOnBuildForHost
      #   ];
      #   postFixup = ''
      #     substituteInPlace $out/bin/.confy-wrapped --replace-fail ${python3.pythonOnBuildForHost} ${
      #       python3.withPackages (
      #         ps: with ps; [
      #           icalendar
      #           pygobject3
      #         ]
      #       )
      #     }
      #   '';
      # });

      # 2026-11-13: still required
      electron-source = lib.mapAttrs (
        k: v:
        (
          if lib.hasPrefix "electron" k then
            v.override (prevElectron: {
              electron-unwrapped =
                (prevElectron.electron-unwrapped.override {
                  # Electron consumes Yarn's unspliced passthru hook, which otherwise runs target diff/node.
                  yarn-berry_4 = final.buildPackages.yarn-berry_4;
                  chromium = final.chromium.override {
                    newScope =
                      scope:
                      final.newScope (
                        scope
                        // {
                          rustPlatform = final.rustPlatform // {
                            buildRustPackage =
                              args:
                              let
                                attrs = if builtins.isFunction args then args attrs else args;
                              in
                              if attrs.pname == "crubit" then
                                # Crubit runs on the build machine and links native rustc-private libraries.
                                final.pkgsBuildBuild.rustPlatform.buildRustPackage args
                              else if attrs.pname == "gnrt" then
                                final.pkgsBuildBuild.rustPlatform.buildRustPackage (
                                  nativeAttrs:
                                  (if builtins.isFunction args then args nativeAttrs else args)
                                  // {
                                    buildInputs = [ final.pkgsBuildBuild.openssl ];
                                    nativeBuildInputs = with final.pkgsBuildBuild; [
                                      zstd
                                      pkg-config
                                    ];
                                  }
                                )
                              else
                                final.rustPlatform.buildRustPackage args;
                          };
                          buildGoModule = final.pkgsBuildBuild.buildGoModule;
                          buildPackages = final.buildPackages // {
                            # Chromium supplies --sysroot in response files, invisible to the wrapper.
                            rustc = final.buildPackages.rustc.unwrapped;
                            # Chromium uses bindgen for both target libraries and native Rust build tools.
                            rust-bindgen = final.buildPackages.rust-bindgen.overrideAttrs (old: {
                              buildCommand = old.buildCommand + ''
                                mv "$out/bin/bindgen" "$out/bin/bindgen-target"
                                cat > "$out/bin/bindgen" <<'EOF'
                                #!${final.buildPackages.runtimeShell}
                                for arg in "$@"; do
                                  case "$arg" in
                                    --target=${final.stdenv.buildPlatform.config})
                                      exec ${final.pkgsBuildBuild.rust-bindgen}/bin/bindgen "$@"
                                      ;;
                                  esac
                                done
                                exec "$(dirname "$0")/bindgen-target" "$@"
                                EOF
                                chmod +x "$out/bin/bindgen"
                              '';
                            });
                          };
                        }
                      );
                  };
                }).overrideAttrs
                  (old: {
                    # Thin archive offsets can have a slash after the space padding.
                    postPatch = (old.postPatch or "") + ''
                      substituteInPlace tools/resources/ar.py \
                        --replace-fail 'int(entry_name[1:])' "int(entry_name[1:].rstrip(b' /'))"
                    '';
                    # Dawn's Go generators run on the build machine and need no C interop.
                    env = (old.env or { }) // {
                      CGO_ENABLED = "0";
                      # The cross Go toolchain defaults to external linking even with CGO disabled.
                      GO_EXTLINK_ENABLED = "0";
                    };
                  });
            })
          else
            v
        )
      ) prev.electron-source;

      # envelope = prev.envelope.override {
      #   cargo = crossCargo;
      # };

      # 2025/12/07: upstreaming is blocked on mailutils -> gss -> shishi
      # emacs = prev.emacs.override {
      #   nativeComp = false;  # will be renamed to `withNativeCompilation` in future
      #   # future: we can specify 'action-if-cross-compiling' to actually invoke the test programs:
      #   # <https://www.gnu.org/software/autoconf/manual/autoconf-2.63/html_node/Runtime.html>
      # };

      # 2025/12/07: upstreaming is unblocked
      # firejail = prev.firejail.overrideAttrs (upstream: {
      #   # firejail executes its build outputs to produce the default filter list.
      #   # i think we *could* copy the default filters from pkgsBuildBuild, but that doesn't seem future proof
      #   # for any (future) arch-specific filtering
      #   postPatch = (upstream.postPatch or "") + (let
      #     emulator = stdenv.hostPlatform.emulator buildPackages;
      #   in lib.optionalString (!prev.stdenv.buildPlatform.canExecute prev.stdenv.hostPlatform) ''
      #     substituteInPlace Makefile \
      #       --replace-fail '	src/fseccomp/fseccomp' '	${emulator} src/fseccomp/fseccomp' \
      #       --replace-fail '	src/fsec-optimize/fsec-optimize' '	${emulator} src/fsec-optimize/fsec-optimize'
      #   '');
      # });

      # 2025/12/07: upstreaming is unblocked
      # flare-signal = prev.flare-signal.overrideAttrs (upstream: {
      #    env = let
      #      inherit buildPackages stdenv rust;
      #      ccForBuild = "${buildPackages.stdenv.cc}/bin/${buildPackages.stdenv.cc.targetPrefix}cc";
      #      cxxForBuild = "${buildPackages.stdenv.cc}/bin/${buildPackages.stdenv.cc.targetPrefix}c++";
      #      ccForHost = "${stdenv.cc}/bin/${stdenv.cc.targetPrefix}cc";
      #      cxxForHost = "${stdenv.cc}/bin/${stdenv.cc.targetPrefix}c++";
      #      rustBuildPlatform = stdenv.buildPlatform.rust.rustcTarget;
      #      rustTargetPlatform = stdenv.hostPlatform.rust.rustcTarget;
      #      rustTargetPlatformSpec = stdenv.hostPlatform.rust.rustcTargetSpec;
      #    in {
      #      # taken from <pkgs/build-support/rust/hooks/default.nix>
      #      # fixes "cargo:warning=aarch64-unknown-linux-gnu-gcc: error: unrecognized command-line option ‘-m64’"
      #      # XXX: these aren't necessarily valid environment variables: the referenced nix file is more clever to get them to work.
      #      "CC_${rustBuildPlatform}" = "${ccForBuild}";
      #      "CXX_${rustBuildPlatform}" = "${cxxForBuild}";
      #      "CC_${rustTargetPlatform}" = "${ccForHost}";
      #      "CXX_${rustTargetPlatform}" = "${cxxForHost}";
      #    };
      # });

      # 2026-10-17: still needed
      # gcc16 = wrapCC (prev.gcc16.cc.overrideAttrs (prevAttrs: {
      #   # nixpkgs has a in-tree patch to fix the cross gccNG; it applies cleanly => grab it.
      #   # see: pkgs/development/compilers/gcc/ng/16/libgomp/uid-buffer-size.patch
      #   # there's no patch sharing mechanism between gcc and gccNG inside nixpkgs, so i don't see an easy upstream fix.
      #   # (gccNG expressions are way overcomplicated).
      #   #
      #   # fixes build error:
      #   # > ../../../gcc-16.2.0/libgomp/target.c:5956:31: error: '__builtin___snprintf_chk' output may be truncated before the last format character [-Werror=format-truncation=]
      #   # >  5956 |       snprintf (uid, ln, "%s%d", STR_OMP_DEV_PREFIX, device_num);
      #   patches = (prevAttrs.patches or []) ++ gccNGPackages_16.libgomp.patches;
      # }));

      # 2026-12-22: still required
      # postInstall compiles Python files even when GDB's Python support is disabled.
      # gdb = prev.gdb.overrideAttrs (prevAttrs: {
      #   nativeBuildInputs = (prevAttrs.nativeBuildInputs or [ ]) ++ [
      #     buildPackages.python3
      #   ];
      # });

      # 2026-12-26: still required; upstreaming is unblocked
      git-cinnabar = prev.git-cinnabar.overrideAttrs (prevAttrs: {
        # the Makefile invokes `cargo build` itself (bypassing cargoBuildHook), so it needs
        # `CARGO_TARGET` to place outputs under `target/$triple/release` rather than `target/release`.
        # without this, cc-rs applies the *build* platform's `-m64` to the host compiler.
        makeFlags = (prevAttrs.makeFlags or [ ]) ++ [
          "CARGO_TARGET=${stdenv.hostPlatform.rust.cargoShortTarget}"
        ];
        installPhase =
          lib.replaceStrings
            [ "target/release" ]
            [ "target/${stdenv.hostPlatform.rust.cargoShortTarget}/release" ]
            prevAttrs.installPhase;
      });

      # 2026-12-26: still required
      git-lfs = prev.git-lfs.overrideAttrs (prevAttrs: {
        # The native manpage generator needs no C interop; cross Go defaults to external linking.
        preBuild =
          lib.replaceStrings
            [ "CC= GOOS= GOARCH=" ]
            [ "CGO_ENABLED=0 GO_EXTLINK_ENABLED=0 CC= GOOS= GOARCH=" ]
            prevAttrs.preBuild;
      });

      # 2026-10-03: build is still broken but this no longer fixes it
      # 2026-05-24: upstreaming is unblocked
      # gnome-2048 = prev.gnome-2048.override {
      #   cargo = crossCargo;
      # };

      # 2026-12-26: still required
      # 2026-06-13: upstreaming is blocked by openblas.
      # rebase `pr-frog-zbar` and send for review once openblas is fixed.
      gnome-frog = prev.gnome-frog.override {
        # upstream's own build files configure zbar this way:
        # <https://github.com/TenderOwl/Frog/blob/40ea293327fc574e9a5be9e6010c5fa7e9d842a6/flatpak/zbar.json#L10>
        zbar = zbar.override { enableVideo = false; };
      };

      # 2025/07/27: upstreaming is blocked on gnome-shell
      # fixes: "gdbus-codegen not found or executable"
      # gnome-session = mvToNativeInputs [ glib ] super.gnome-session;

      # 2025/12/07: upstreaming is unblocked
      # # gnustep is going to need a *lot* of work/domain-specific knowledge to truly cross-compile,
      # gnustep-base = prev.gnustep-base.overrideAttrs (upstream: {
      #   # fixes: "checking FFI library usage... ./configure: line 11028: pkg-config: command not found"
      #   # nixpkgs has this in nativeBuildInputs... but that's failing when we partially emulate things.
      #   buildInputs = (upstream.buildInputs or []) ++ [ prev.pkg-config ];
      # });

      # 2026-10-03: still required
      # gom = prev.gom.overrideAttrs (prevAttrs: {
      #   # 2026-05-22: fixes:
      #   # > bindings/python/meson.build:1:27: ERROR: python3 not found
      #   # note that this isn't a full fix; Gom.py doesn't ship, so the python feature likely can't actually run.
      #   postPatch = (prevAttrs.postPatch or "") + ''
      #     substituteInPlace bindings/python/meson.build \
      #       --replace-fail \
      #         "import('python').find_installation('python3')" \
      #         "'${python3.interpreter}'"
      #     perl -0777 -pe 's/python3\.install_sources\(\n  pygobject_override_files,\n  pure: true,\n  subdir: pygobject_override_dir\)/hostPython/g' bindings/python/meson.build > bindings/python/meson.build
      #   '';
      #   nativeBuildInputs = (prevAttrs.nativeBuildInputs or [ ]) ++ [
      #     buildPackages.perl
      #   ];
      #   outputs = [ "out" ];
      #   # sed -z $'s/python3.install_sources\(\n  pygobject_override_files\n  pure: true,\n  subdir: pygobject_override_dir\)/install_data('"'"'gi\/overrides\/Gom.py'"'"', install_dir: pygobject_override_dir)/g' -i bindings/python/meson.build
      # });

      # 2026-12-26: still required
      # 2026-12-26: hyprland is blocked on uwsm
      # hyprland = prev.hyprland.override {
      #   # 2025/07/18: NOT FOR UPSTREAM.
      #   # hyprland uses gcc15Stdenv, with mold patch -> doesn't apply when cross compiling.
      #   # the package fails even after fixing stdenv, though.
      #   # stdenv = gcc14Stdenv;
      #   # stdenv = prev.stdenv;
      # };
      # only `nwg-panel` uses hyprland; `null`ing it seems to Just Work.
      hyprland = null;

      # 2026-10-03: still required; upstreaming is blocked on hyprland-qt-support
      # XXX(2026-01-27): used by hyprland (which is an indirect dep of waybar, nwg-panel, etc),
      # which it shells out to at runtime (and hence, not ever used by me).
      # hyprland-qtutils = null;

      # 2025/12/07: upstreaming is blocked on java-service-wrapper
      # "setup: line 1595: ant: command not found"
      # i2p = mvToNativeInputs [ ant gettext ] prev.i2p;

      # 2024/08/12: upstreaming is blocked on lua, lpeg, pandoc, unicode-collation, etc
      # iotas = prev.iotas.overrideAttrs (_: {
      #   # error: "<iotas> is not allowed to refer to the following paths: <build python>"
      #   # disallowedReferences = [];
      #   postPatch = ''
      #     # @PYTHON@ becomes the build python, but this file isn't executable anyway so shouldn't have a shebang
      #     substituteInPlace iotas/const.py.in \
      #       --replace-fail '#!@PYTHON@' ""
      #   '';
      # });

      # jellyfin-media-player = mvToBuildInputs
      #   [ libsForQt5.wrapQtAppsHook ]  # this shouldn't be: but otherwise we get mixed qtbase deps
      #   (prev.jellyfin-media-player.overrideAttrs (upstream: {
      #     meta = upstream.meta // {
      #       platforms = upstream.meta.platforms ++ [
      #         "aarch64-linux"
      #       ];
      #     };
      #   }));
      # jellyfin-media-player-qt6 = prev.jellyfin-media-player-qt6.overrideAttrs (upstream: {
      #   # nativeBuildInputs => result targets x86.
      #   # buildInputs => result targets correct platform, but doesn't wrap the runtime deps
      #   # TODO: fix the hook in qt6 itself?
      #   depsHostHost = upstream.depsHostHost or [] ++ [ qt6.wrapQtAppsHook ];
      #   nativeBuildInputs = lib.remove [ qt6.wrapQtAppsHook ] upstream.nativeBuildInputs;
      # });

      # 2026-03-27: upstreaming is unblocked, out for PR: <https://github.com/NixOS/nixpkgs/pull/504221>
      # libdng = prev.libdng.overrideAttrs (upstream: {
      #   # to find scdoc for cross builds
      #   depsBuildBuild = (upstream.depsBuildBuild or []) ++ [
      #     pkgsBuildBuild.pkg-config
      #   ];
      # });

      # 2026-12-26: upstreaming is unblocked; fixed upstream for versions > 3.6.3
      # knot-dns probes ML-DSA-44 support with an AC_RUN_IFELSE that has no cross-compiling branch:
      # > configure: error: cannot run test program while cross compiling
      # backport the upstream fix which reads the result from a cache variable instead.
      knot-dns = prev.knot-dns.overrideAttrs (prevAttrs: {
        patches =
          (prevAttrs.patches or [ ])
          ++
            lib.warnIf (lib.versionOlder "3.6.3" prevAttrs.version)
              "knot-dns is updated; remove overlays/cross.nix patch?"
              [
                (fetchpatch {
                  url = "https://gitlab.nic.cz/knot/knot-dns/-/commit/3ff074839210a51dbbea315445cdbcd62772e815.patch";
                  hash = "sha256-8CurCUyEEkqSWpk1ewJ3gScSOtJkrLFZn22W2enMB+w=";
                })
              ];
        # native builds resolve this test to "no" (nixpkgs' gnutls lacks ML-DSA-44), so mirror that here.
        configureFlags = (prevAttrs.configureFlags or [ ]) ++ [ "ac_cv_gnutls_mldsa44_works=no" ];
      });

      # 2026-12-26: out for PR here: <https://github.com/NixOS/nixpkgs/pull/607801>
      # 2026-12-26: fixes build failure:
      # > '/nix/store/wacjs80g4gy5c9ahggh9r0kqv9givxx6-perl-5.42.3/bin/perl' ./libpq_check.pl --input_file libpq.so.5.19 --nm=''
      # > ./libpq_check.pl: --nm must be specified
      # > make[1]: *** [Makefile:140: libpq-refs-stamp] Error 2
      # libpq = prev.libpq.overrideAttrs (prevAttrs: {
      #   configureFlags = (prevAttrs.configureFlags or [ ]) ++ [
      #     "NM=${stdenv.cc}/bin/${stdenv.cc.targetPrefix}nm"
      #   ];
      # });

      # 2026-12-26: still required
      # see also: <https://github.com/NixOS/nixpkgs/pull/598691>
      lief = prev.lief.override {
        # > CMake Error at /nix/store/w0izbzvzknpl224rpz9qzkqp6q4hpdzr-cmake-4.5.1/share/cmake-4.5/Modules/FindPackageHandleStandardArgs.cmake:290 (message):
        # >   Could NOT find Python (missing: Python_INCLUDE_DIRS Interpreter
        # >   Development.Module) (Required is at least version "3.9")
        # >
        # >       Reason given by package:
        # >           Interpreter: Cannot run the interpreter "/nix/store/pa9sg8f1yszdlycm96np8j57m9x4j688-python3-aarch64-unknown-linux-gnu-3.14.11-env/bin/python3.14"
        # >
        # > Call Stack (most recent call first):
        # >   /nix/store/w0izbzvzknpl224rpz9qzkqp6q4hpdzr-cmake-4.5.1/share/cmake-4.5/Modules/FindPackageHandleStandardArgs.cmake:654 (_FPHSA_FAILURE_MESSAGE)
        # >   /nix/store/w0izbzvzknpl224rpz9qzkqp6q4hpdzr-cmake-4.5.1/share/cmake-4.5/Modules/FindPython/Support.cmake:4450 (find_package_handle_standard_args)
        # >   /nix/store/w0izbzvzknpl224rpz9qzkqp6q4hpdzr-cmake-4.5.1/share/cmake-4.5/Modules/FindPython.cmake:756 (include)
        # >   build/_deps/nanobind-src/CMakeLists.txt:145 (find_package)
        withPython = prev.stdenv.buildPlatform.canExecute prev.stdenv.hostPlatform;
      };

      # libsForQt5 = prev.libsForQt5.overrideScope (self: super: {
      #   # 2025/07/27: upstreaming is blocked on qtsvg
      #   phonon = super.phonon.overrideAttrs (orig: {
      #     # fixes "ECM (required version >= 5.60), Extra CMake Modules"
      #     buildInputs = orig.buildInputs ++ [ extra-cmake-modules ];
      #   });
      # });
      # libsForQt5 = prev.libsForQt5.overrideScope (self: super: {
      #   # emulate all the qt5 packages, but rework `libsForQt5.callPackage` and `mkDerivation`
      #   # to use non-emulated stdenv by default.
      #   mkDerivation = self.mkDerivationWith stdenv.mkDerivation;
      #   callPackage = self.newScope { inherit (self) qtCompatVersion qtModule srcs; inherit stdenv; };
      # });

      # 2026-11-17: still required
      # lixPackageSets = prev.lixPackageSets.extend (
      #   _: lixPrev: {
      #     lix_2_95 = lixPrev.lix_2_95.overrideScope (
      #       _: compsPrev: {
      #         lix = compsPrev.lix.overrideAttrs (prevAttrs: {
      #           # XXX(2026-10-02): fixes: "lix/lix-doc/meson.build:1:7: ERROR: Unknown compiler(s): [['rustc']]"
      #           depsBuildBuild = (prevAttrs.depsBuildBuild or [ ]) ++ [
      #             pkgsBuildBuild.stdenv.cc
      #           ];
      #         });
      #       }
      #     );
      #   }
      # );

      # 2026-12-22: still required; upstreaming is unblocked
      mercurial = prev.mercurial.overrideAttrs (prevAttrs: {
        # setup.py invokes `cargo rustc` itself (bypassing cargoBuildHook), and hardcodes
        # `rust/target/release` as the output dir. without `CARGO_BUILD_TARGET`,
        # cc-rs applies the *build* platform's `-m64` to the host compiler.
        env = (prevAttrs.env or { }) // {
          CARGO_BUILD_TARGET = stdenv.hostPlatform.rust.rustcTargetSpec;
          # pyo3 refuses to cross compile without an explicit target python.
          PYO3_CROSS_LIB_DIR = "${python3}/lib/${python3.libPrefix}";
        };
        postPatch = (prevAttrs.postPatch or "") + ''
          substituteInPlace setup.py --replace-fail \
            "rusttargetdir = os.path.join('rust', 'target', 'release')" \
            "rusttargetdir = os.path.join('rust', 'target', '${stdenv.hostPlatform.rust.cargoShortTarget}', 'release')"
        '';
      });

      # 2026/01/27: upstreaming is unblocked
      mepo =
        (prev.mepo.override {
          # nixpkgs mepo correctly puts `zig_0_14.hook` in nativeBuildInputs,
          # but that ends up being the wrong offset: `hook` isn't spliced.
          # see:
          # - pkgs/development/compilers/zig/generic.nix
          # - pkgs/development/compilers/zig/passthru.nix
          # even if `zig_0_14` has a `__spliced` attribute, its _passthru_ isn't spliced:
          # `zig_0_14.passthru.hook` (and others) are designed to run on the _host_.
          # the easiest correct fix is likely `makeScopeWithSplicing`.
          inherit (buildPackages) zig_0_14;
        }).overrideAttrs
          (upstream: {
            nativeBuildInputs = upstream.nativeBuildInputs ++ [
              # zig hardcodes the /lib/ld-linux.so interpreter which breaks nix dynamic linking & dep tracking.
              # this shouldn't have to be buildPackages.autoPatchelfHook...
              # but without specifying `buildPackages` the host coreutils ends up on the builder's path and breaks things
              buildPackages.autoPatchelfHook
            ];
            postPatch = (upstream.postPatch or "") + ''
              substituteInPlace src/sdlshim.zig \
                --replace-fail 'cInclude("SDL2/SDL2_gfxPrimitives.h")' 'cInclude("SDL2_gfxPrimitives.h")' \
                --replace-fail 'cInclude("SDL2/SDL_image.h")' 'cInclude("SDL_image.h")' \
                --replace-fail 'cInclude("SDL2/SDL_ttf.h")' 'cInclude("SDL_ttf.h")'
            '';
            # fix the self-documenting build of share/doc/mepo/documentation.md
            postInstall =
              lib.replaceStrings
                [ "$out/bin/mepo " ]
                [ "${stdenv.hostPlatform.emulator buildPackages} $out/bin/mepo " ]
                ''
                  autoPatchelf "$out"
                  ${upstream.postInstall}
                '';
            # optional `zig build` debugging flags:
            # - --verbose
            # - --verbose-cimport
            # - --help
            zigBuildFlags = [ "-Dtarget=aarch64-linux-gnu" ];
          });

      # ministream = prev.ministream.overrideAttrs (prevAttrs: {
      #   # Introspection requires meson.can_run_host_binaries() even with g-ir-scanner available.
      #   nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [
      #     buildPackages.mesonEmulatorHook
      #   ];
      # });

      # 2026-10-02: still required
      # orc = prev.orc.overrideAttrs (upstream: {
      #   nativeBuildInputs = (upstream.nativeBuildInputs or []) ++ [
      #     buildPackages.mesonEmulatorHook
      #   ];
      # });

      # 2026-10-01: still required
      # mesa = prev.mesa.overrideAttrs (prevAttrs: {
      #   # nixpkgs mesa places both `llvmPackages.clang` and `llvmPackages.clang-unwrapped` in the buildInputs,
      #   # but only the latter cross compiles.
      #   # unclear why they're both present, fingers crossed the wrapped one is extraneous.
      #   buildInputs = lib.remove llvmPackages.clang prevAttrs.buildInputs;
      # });

      # fixes: "ar: command not found"
      # `ar` is provided by bintools
      # 2025/12/07: upstreaming is unblocked by deps; but turns out to not be this simple
      # ncftp = addNativeInputs [ bintools ] prev.ncftp;

      # 2026-12-26: still required
      newsflash = prev.newsflash.overrideAttrs (prevAttrs: {
        # The newsflash build script and SQLx proc macros need build-platform SQLite.
        env = (prevAttrs.env or { }) // {
          HOST_PKG_CONFIG = lib.getExe pkgsBuildBuild.pkg-config;
          HOST_PKG_CONFIG_PATH = "${lib.getDev buildPackages.sqlite}/lib/pkgconfig";
        };
      });

      # fixes "properties/gresource.xml: Permission denied"
      #   - by providing glib-compile-resources
      # 2025/07/27: upstreaming is blocked on gst-plugins-good, qtkeychain, qtmultimedia, qtquick3d, qt-jdenticon
      # nheko = (prev.nheko.override {
      #   gst_all_1 = gst_all_1 // {
      #     # don't build gst-plugins-good with "qt5 support"
      #     # alternative build fix is to remove `qtbase` from nativeBuildInputs:
      #     # - that avoids the mixd qt5 deps, but forces a rebuild of gst-plugins-good and +20MB to closure
      #     gst-plugins-good.override = attrs: gst_all_1.gst-plugins-good.override (builtins.removeAttrs attrs [ "qt5Support" ]);
      #   };
      # }).overrideAttrs (orig: {
      #   # fixes "fatal error: lmdb++.h: No such file or directory
      #   buildInputs = orig.buildInputs ++ [ lmdbxx ];
      # });
      # 2025/07/27: upstreaming blocked on emacs, ruby (via vim-gems)
      # - previous upstreaming attempt: <https://github.com/NixOS/nixpkgs/pull/225111/files>
      # notmuch = prev.notmuch.overrideAttrs (upstream: {
      #   # fixes "Error: The dependencies of notmuch could not be satisfied"  (xapian, gmime, glib, talloc)
      #   # when cross-compiling, we only have a triple-prefixed pkg-config which notmuch's configure script doesn't know how to find.
      #   # so just replace these with the nix-supplied env-var which resolves to the relevant pkg-config.
      #   postPatch = upstream.postPatch or "" + ''
      #     sed -i 's/pkg-config/\$PKG_CONFIG/g' configure
      #   '';
      #   XAPIAN_CONFIG = buildPackages.writeShellScript "xapian-config" ''
      #     exec ${lib.getBin xapian}/bin/xapian-config $@
      #   '';
      #   # depsBuildBuild = [ gnupg ];
      #   nativeBuildInputs = upstream.nativeBuildInputs ++ [
      #     gnupg  # nixpkgs specifies gpg as a buildInput instead of a nativeBuildInput
      #     perl  # used to build manpages
      #     # pythonPackages.python
      #     # shared-mime-info
      #   ];
      #   buildInputs = [
      #     xapian gmime3 talloc zlib  # dependencies described in INSTALL
      #     # perl
      #     # pythonPackages.python
      #     ruby  # notmuch links against ruby.so
      #   ];
      #   # buildInputs =
      #   #   (lib.remove
      #   #     perl
      #   #     (lib.remove
      #   #       gmime
      #   #       (lib.remove gnupg upstream.buildInputs)
      #   #     )
      #   #   ) ++ [ gmime ];
      # });
      # notmuch = prev.notmuch.overrideAttrs (upstream: {
      #   # fixes "Error: The dependencies of notmuch could not be satisfied"  (xapian, gmime, glib, talloc)
      #   # when cross-compiling, we only have a triple-prefixed pkg-config which notmuch's configure script doesn't know how to find.
      #   # so just replace these with the nix-supplied env-var which resolves to the relevant pkg-config.
      #   postPatch = upstream.postPatch or "" + ''
      #     sed -i 's/pkg-config/\$PKG_CONFIG/g' configure
      #     sed -i 's: gpg : ${buildPackages.gnupg}/bin/gpg :' configure
      #   '';
      #   XAPIAN_CONFIG = buildPackages.writeShellScript "xapian-config" ''
      #     exec ${lib.getBin xapian}/bin/xapian-config $@
      #   '';
      #   # depsBuildBuild = upstream.depsBuildBuild or [] ++ [
      #   #   buildPackages.stdenv.cc
      #   # ];
      #   nativeBuildInputs = upstream.nativeBuildInputs ++ [
      #     # gnupg
      #     perl
      #   ];
      #   # buildInputs = lib.remove gnupg upstream.buildInputs;
      # });

      # 2026-11-17: still required
      # 2026-01-27: upstreaming is unblocked, but most of this belongs in _oils_ repo
      oils-for-unix = prev.oils-for-unix.overrideAttrs (upstream: {
        postPatch = (upstream.postPatch or "") + ''
          substituteInPlace _build/oils.sh \
            --replace-fail ' strip ' ' ${stdenv.cc.targetPrefix}strip '
        '';

        buildPhase =
          lib.replaceStrings [ "_build/oils.sh" ] [ "_build/oils.sh --cxx ${stdenv.cc.targetPrefix}c++" ]
            upstream.buildPhase;

        installPhase =
          lib.replaceStrings
            [ "./install" ]
            [ "./install _bin/${stdenv.cc.targetPrefix}c++-opt-sh/oils-for-unix.stripped" ]
            upstream.installPhase;

        configureFlags = upstream.configureFlags ++ [
          "--cxx-for-configure=${stdenv.cc}/bin/${stdenv.cc.targetPrefix}c++"
        ];
      });

      # 2026-12-26: still required
      onnxruntime = prev.onnxruntime.override {
        # openvino does not cross compile
        openvinoSupport = false;
      };

      # 2025/07/27: upstreaming is blocked on gnome-session (itself blocked on gnome-shell)
      # phosh = prev.phosh.overrideAttrs (upstream: {
      #   buildInputs = upstream.buildInputs ++ [
      #     libadwaita  # "plugins/meson.build:41:2: ERROR: Dependency "libadwaita-1" not found, tried pkgconfig"
      #   ];
      #   mesonFlags = upstream.mesonFlags ++ [
      #     "-Dphoc_tests=disabled"  # "tests/meson.build:20:0: ERROR: Program 'phoc' not found or not executable"
      #   ];
      #   # postPatch = upstream.postPatch or "" + ''
      #   #   sed -i 's:gio_querymodules = :gio_querymodules = "${buildPackages.glib.dev}/bin/gio-querymodules" if True else :' build-aux/post_install.py
      #   # '';
      # });
      # 2024/05/31: upstreaming is blocked on qtsvg, libgweather, webp-pixbuf-loader, appstream, gnome-color-manager, apache-httpd, ibus, freerdp (mostly gnome-shell i think)
      # phosh-mobile-settings = mvInputs {
      #   # fixes "meson.build:26:0: ERROR: Dependency "phosh-plugins" not found, tried pkgconfig"
      #   # phosh is used only for its plugins; these are specified as a runtime dep in src.
      #   # it's correct for them to be runtime dep: src/ms-lockscreen-panel.c loads stuff from
      #   buildInputs = [ phosh ];
      #   nativeBuildInputs = [
      #     gettext  # fixes "data/meson.build:1:0: ERROR: Program 'msgfmt' not found or not executable"
      #     wayland-scanner  # fixes "protocols/meson.build:7:0: ERROR: Program 'wayland-scanner' not found or not executable"
      #     glib  # fixes "src/meson.build:1:0: ERROR: Program 'glib-mkenums mkenums' not found or not executable"
      #     desktop-file-utils  # fixes "meson.build:116:8: ERROR: Program 'update-desktop-database' not found or not executable"
      #   ];
      # } prev.phosh-mobile-settings;

      pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
        (pyself: pysuper: {
          # 2026-12-26: still required
          argon2-cffi-bindings = pysuper.argon2-cffi-bindings.overridePythonAttrs (prevAttrs: {
            cmakeFlags =
              (prevAttrs.cmakeFlags or [ ])
              ++ lib.optionals (stdenv.buildPlatform != stdenv.hostPlatform) [
                "-DCMAKE_CROSSCOMPILING_EMULATOR=${stdenv.hostPlatform.emulator buildPackages}"
              ];
            env = (prevAttrs.env or { }) // {
              # upstream documents this specifically to aid cross-compiling:
              # ```markdown
              # .. confval:: cmake.python-hints
              #
              #   :Type: ``bool``
              #   :Default: true
              #   :Config-settings: ``cmake.python-hints`` or ``skbuild.cmake.python-hints``
              #   :Environment variable: ``SKBUILD_CMAKE_PYTHON_HINTS``
              #
              #   Do not pass the current environment's python hints such as ``Python_EXECUTABLE``.
              #   Primarily used for cross-compilation where the CMAKE_TOOLCHAIN_FILE should handle it
              #   instead.
              # ```
              SKBUILD_CMAKE_PYTHON_HINTS = "false";
            };
          });

          # 2026-12-26: still required
          # python3.14-litellm>    Compiling sqlx-macros v0.9.0
          # python3.14-litellm> error: linking with `/nix/store/xpr2di452kmp3a60inpzr51drpfd9gxw-gcc-wrapper-16.2.0/bin/cc` failed: exit status: 1
          # python3.14-litellm>   = note: /nix/store/xrv9zpswl93aknm0pyv1aq1qf1sxcjkg-binutils-2.46.1/bin/ld.bfd: skipping incompatible /nix/store/wifg51xnsrh1bibzghdfxxc52ig48322-aws-lc-aarch64-unknown-linux-gnu-5.16.0/lib/libcrypto-awslc.so when searching for -lcrypto-awslc
          # python3.14-litellm>           /nix/store/xrv9zpswl93aknm0pyv1aq1qf1sxcjkg-binutils-2.46.1/bin/ld.bfd: cannot find -lcrypto-awslc: No such file or directory
          # python3.14-litellm>           /nix/store/xrv9zpswl93aknm0pyv1aq1qf1sxcjkg-binutils-2.46.1/bin/ld.bfd: skipping incompatible /nix/store/wifg51xnsrh1bibzghdfxxc52ig48322-aws-lc-aarch64-unknown-linux-gnu-5.16.0/lib/libcrypto-awslc.so when searching for -lcrypto-awslc
          # python3.14-litellm>           collect2: error: ld returned 1 exit status
          # python3.14-litellm> error: could not compile `sqlx-macros` (lib) due to 1 previous error
          litellm = pysuper.litellm.overridePythonAttrs (prevAttrs: {
            depsBuildBuild = (prevAttrs.depsBuildBuild or [ ]) ++ [
              pkgsBuildBuild.stdenv.cc
              pkgsBuildBuild.aws-lc
            ];
          });

          # 2026-12-26: still required
          # dependency graph is sane-fetch -> crawl4ai -> shapely
          shapely = pysuper.shapely.overridePythonAttrs (prevAttrs: {
            # Meson cannot import target NumPy with the build Python; use its known version
            # and let dependency('numpy') find the target headers through pkg-config.
            postPatch = (prevAttrs.postPatch or "") + ''
              substituteInPlace meson.build \
                --replace-fail 'import numpy as np; print(np.__version__)' \
                  'print("${pyself.numpy.version}")'
            '';
          });

          # XXX(2026-11-29): the package author for `torch` was a bit confused about cross compilation; just ship the prebuilt torch.
          # it turns out LOTS is left to do for torch cross-compilation
          # torch = pysuper.torch.override {
          #   # pkgsCross.aarch64-multiplatform.python3Packages.triton has numerous cross-compilation errors;
          #   # disabling triton loses `torch.compile`.
          #   tritonSupport = false;
          #   targetPackages = final.targetPackages // {
          #     # nixpkgs torch takes `targetPackages.ninja` when it really wants the ordinary host `ninja`.
          #     inherit (final) ninja;
          #   };
          # };
        })
      ];

      # pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
      #   (pyself: pysuper: {
      #     pip = pysuper.pip.overridePythonAttrs (prevAttrs: {
      #       # skip shell completions. could be re-enabled by using emulator.
      #       postInstall = lib.replaceStrings [ "installShellCompletion" ] [ "true || installShellCompletion" ] prevAttrs.postInstall;
      #     });
      #     # 2025/07/23: upstreaming is unblocked, but solution is untested.
      #     # the references here are a result of the cython build process.
      #     # cython is using the #include files from the build python, and leaving those paths in code comments.
      #     # better solution is to get cython to use the HOST python??
      #     #
      #     # python3Packages.srsly is required by `newelle` program.
      #     # srsly = pysuper.srsly.overridePythonAttrs (upstream: {
      #     #   nativeBuildInputs = (upstream.nativeBuildInputs or []) ++ [
      #     #     removeReferencesTo
      #     #   ];
      #     #   postFixup = (upstream.postFixup or "") + ''
      #     #     remove-references-to -t ${pyself.python.pythonOnBuildForHost} $out/${pyself.python.sitePackages}/srsly/msgpack/*.cpp
      #     #   '';
      #     # });
      #   })
      # ];

      # qt6 = prev.qt6.overrideScope (self: super: {
      #   # qtbase = super.qtbase.overrideAttrs (upstream: {
      #   #   # cmakeFlags = upstream.cmakeFlags ++ lib.optionals (stdenv.buildPlatform != stdenv.hostPlatform) [
      #   #   cmakeFlags = upstream.cmakeFlags ++ lib.optionals (stdenv.buildPlatform != stdenv.hostPlatform) [
      #   #     # "-DCMAKE_CROSSCOMPILING=True" # fails to solve QT_HOST_PATH error
      #   #     "-DQT_HOST_PATH=${buildPackages.qt6.full}"
      #   #   ];
      #   # });
      #   # qtModule = args: (super.qtModule args).overrideAttrs (upstream: {
      #   #   # the nixpkgs comment about libexec seems to be outdated:
      #   #   # it's just that cross-compiled syncqt.pl doesn't get its #!/usr/bin/env shebang replaced.
      #   #   preConfigure = lib.replaceStrings
      #   #     ["${lib.getDev self.qtbase}/libexec/syncqt.pl"]
      #   #     ["perl ${lib.getDev self.qtbase}/libexec/syncqt.pl"]
      #   #     upstream.preConfigure;
      #   # });
      #   # # qtwayland = super.qtwayland.overrideAttrs (upstream: {
      #   # #   preConfigure = "fixQtBuiltinPaths . '*.pr?'";
      #   # # });
      #   # # qtwayland = super.qtwayland.override {
      #   # #   inherit (self) qtbase;
      #   # # };
      # });

      # 2026/01/27: upstreaming is unblocked
      # squeekboard = prev.squeekboard.overrideAttrs (upstream: {
      #   # fixes: "meson.build:1:0: ERROR: 'rust' compiler binary not defined in cross or native file"
      #   # new error: "meson.build:1:0: ERROR: Rust compiler rustc --target aarch64-unknown-linux-gnu -C linker=aarch64-unknown-linux-gnu-gcc can not compile programs."
      #   # NB(2023/03/04): upstream nixpkgs has a new squeekboard that's closer to cross-compiling; use that
      #   # NB(2023/08/24): this emulates the entire rust build process
      #   mesonFlags =
      #     let
      #       # ERROR: 'rust' compiler binary not defined in cross or native file
      #       crossFile = writeText "cross-file.conf" ''
      #         [binaries]
      #         rust = [ 'rustc', '--target', '${stdenv.hostPlatform.rust.rustcTargetSpec}' ]
      #       '';
      #     in
      #       # upstream.mesonFlags or [] ++
      #       [
      #         "-Dtests=false"
      #         "-Dnewer=true"
      #         "-Donline=false"
      #       ]
      #       ++ lib.optional
      #         (stdenv.hostPlatform != stdenv.buildPlatform)
      #         "--cross-file=${crossFile}"
      #       ;

      #   # cargoDeps = null;
      #   # cargoVendorDir = "vendor";

      #   # depsBuildBuild = (upstream.depsBuildBuild or []) ++ [
      #   #   pkg-config
      #   # ];
      #   # this is identical to upstream, but somehow build fails if i remove it??
      #   nativeBuildInputs = [
      #     meson
      #     ninja
      #     pkg-config
      #     glib
      #     wayland
      #     rustPlatform.cargoSetupHook
      #     cargo
      #     rustc
      #   ];
      # });

      # 2026/01/03: upstreaming is unblocked
      # tangram = prev.tangram.overrideAttrs (upstream: {
      #   # gsjpack has a shebang for the host gjs. patchShebangs --build doesn't fix that: just manually specify the build gjs.
      #   # the proper way to patch this for nixpkgs is:
      #   # 1. split `gjspack` into its own package.
      #   #   - right now it's a submodule of all of sonnyp's repos,
      #   #     and each nix package re-builds it (forge-sparks, junction, tangram).
      #   # 2. wrap `gjspack` the same way i did blueprint-compiler, and put it in nativeBuildInputs
      #   postPatch = let
      #     gjspack' = buildPackages.writeShellScriptBin "gjspack" ''
      #       export GI_TYPELIB_PATH=${typelibPath [ buildPackages.glib ]}:$GI_TYPELIB_PATH
      #       exec ${buildPackages.gjs}/bin/gjs $@
      #     '';
      #   in (upstream.postPatch or "") + ''
      #     substituteInPlace src/meson.build \
      #       --replace-fail "find_program('gjs').full_path()" "'${gjs}/bin/gjs'" \
      #       --replace-fail "gjspack,"  "'${gjspack'}/bin/gjspack', '-m', gjspack,"
      #   '';
      #   # postPatch = (upstream.postPatch or "") + ''
      #   #   substituteInPlace src/meson.build \
      #   #     --replace-fail "find_program('gjs').full_path()" "'${gjs}/bin/gjs'" \
      #   #     --replace-fail "gjspack," "'env', 'GI_TYPELIB_PATH=${typelibPath [
      #   #       buildPackages.glib
      #   #     ]}', '${buildPackages.gjs}/bin/gjs', '-m', gjspack,"
      #   # '';
      # });

      # fixes: "ar: command not found"
      # `ar` is provided by bintools
      # 2026/01/27: upstreaming is blocked on gnustep-base cross compilation
      # unar = addNativeInputs [ bintools ] prev.unar;

      # 2026-12-16: still required
      # nixpkgs' fastCross rust bootstrap uses `pkgsBuildBuild.rustPackages` (the default
      # toolchain, 1.99), which cannot compile rust 1.100's std (`invalid ABI: llvm-intrinsic`).
      # rustPackages_1_100 =
      #   let
      #     native = pkgsBuildBuild.rustPackages_1_100;
      #     buildRustPackages = prev.rustPackages_1_100.buildRustPackages.overrideScope (
      #       _self: super: {
      #         rustc-unwrapped = super.rustc-unwrapped.override {
      #           rustc = native.rustc;
      #           cargo = native.cargo;
      #           rustfmt = native.rustfmt;
      #         };
      #       }
      #     );
      #   in
      #   prev.rustPackages_1_100.overrideScope (
      #     _self: _super: {
      #       inherit buildRustPackages;
      #     }
      #   );

      # 2026-11-29: still required
      # vips = prev.vips.overrideAttrs (prevAttrs: {
      #   # patchShebangs needs build Python for doc/fixup-gir-for-doc.py.
      #   nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [
      #     buildPackages.python3
      #   ];
      # });

      # 2025/12/07: upstreaming is blocked on h5py, pyarrow/arrow-cpp, thrift, apache-orc, google-cloud-cpp
      # visidata = prev.visidata.override {
      #   # hdf5 / h5py don't cross-compile, but i don't use that file format anyway.
      #   # setting this to null means visidata will work as normal but not be able to load hdf files.
      #   h5py = null;
      # };
      # 2025/12/07: upstreaming is blocked on qtsvg, qtx11extras
      # vlc = prev.vlc.overrideAttrs (orig: {
      #   # fixes: "configure: error: could not find the LUA byte compiler"
      #   # fixes: "configure: error: protoc compiler needed for chromecast was not found"
      #   nativeBuildInputs = orig.nativeBuildInputs ++ [ lua5_5_compat protobuf ];
      #   # fix that it can't find the c compiler
      #   # makeFlags = orig.makeFlags or [] ++ [ "CC=${prev.stdenv.cc.targetPrefix}cc" ];
      #   env = orig.env // {
      #     BUILDCC = "${stdenv.cc}/bin/${stdenv.cc.targetPrefix}cc";
      #   };
      # });

      # 2026-12-22: still required
      # implemented on my 2026-06-14-wezterm-cross-2 and 2026-06-15-wezterm-cross nixpkgs branches
      wezterm = prev.wezterm.overrideAttrs (prevAttrs: {
        # env = let
        #   prefix = stdenv.buildPlatform.rust.cargoEnvVarTarget;
        # in {
        #   "${prefix}_OPENSSL_LIB_DIR" = "${lib.getLib pkgsBuildBuild.openssl}/lib";
        #   "${prefix}_OPENSSL_INCLUDE_DIR" = "${lib.getDev pkgsBuildBuild.openssl}/include";
        # };
        env = (prevAttrs.env or { }) // {
          HOST_PKG_CONFIG = lib.getExe pkgsBuildBuild.pkg-config;
          HOST_PKG_CONFIG_PATH = "${lib.getDev buildPackages.openssl}/lib/pkgconfig";
        };
        # depsBuildBuild = (prevAttrs.depsBuildBuild or []) ++ [
        #   pkgsBuildBuild.pkg-config
        # ];
        # nativeBuildInputs = (prevAttrs.nativeBuildInputs or []) ++ [
        #   buildPackages.openssl
        # ];
        # preConfigure = (prevAttrs.preConfigure or "") + ''
        #   export HOST_PKG_CONFIG=$(PKG_CONFIG_FOR_BUILD)
        #   export HOST_PKG_CONFIG_PATH=$(PKG_CONFIG_PATH_FOR_BUILD)
        # '';
        # env.PKG_CONFIG_PATH = "${buildPackages.openssl.dev}/lib/pkgconfig";
        # depsBuildBuild = (prevAttrs.depsBuildBuild or []) ++ [
        #   pkgsBuildBuild.pkg-config
        # ];
        # nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [
        #   buildPackages.openssl
        # ];
      });

      # 2025/12/07: upstreaming is unblocked
      # fixes `hostPrograms.moby.neovim` (but breaks eval of `hostPkgs.moby.neovim` :o)
      # wrapNeovimUnstable = neovim: config: (prev.wrapNeovimUnstable neovim config).overrideAttrs (upstream: {
      #   # nvim wrapper has a sanity check that the plugins will load correctly.
      #   # this is effectively a check phase and should be rewritten as such
      #   postBuild = lib.replaceStrings
      #     [ "! $out/bin/nvim-wrapper" ]
      #     # [ "${stdenv.hostPlatform.emulator buildPackages} $out/bin/nvim-wrapper" ]
      #     [ "false && $out/bin/nvim-wrapper" ]
      #     upstream.postBuild;
      # });

      # 2026-12-22: still required
      # 2026-01-27: upstreaming is unblocked
      xdg-desktop-portal-phosh = prev.xdg-desktop-portal-phosh.overrideAttrs (orig: {
        postPatch = (orig.postPatch or "") + ''
          substituteInPlace src/meson.build --replace-fail \
            "'src' / cargo_target / pmp_exe_name" \
            "'src' / '${stdenv.hostPlatform.rust.cargoShortTarget}' / cargo_target / pmp_exe_name"

          substituteInPlace subprojects/pfs/src/meson.build --replace-fail \
            "'src' / rust_target" \
            "'src' / '${stdenv.hostPlatform.rust.cargoShortTarget}' / rust_target"
        '';
        nativeBuildInputs = orig.nativeBuildInputs ++ [
          pkgs.glib
        ];
        env = (orig.env or { }) // {
          CARGO_BUILD_TARGET = stdenv.hostPlatform.rust.rustcTargetSpec;
        };
      });

      # XXX(2026-02-15): i tried to get x86_64 -> aarch64 cross compilation of electron working, failed:
      # yarn-berry_3-fetcher = prev.yarn-berry_3-fetcher.overrideScope (f: p: {
      #   yarnBerryConfigHook = p.yarnBerryConfigHook.override {
      #     diffutils = final.buildPackages.diffutils;
      #     nodejs = final.buildPackages.nodejs;
      #     yarn-berry-offline = buildPackages.yarn-berry_3-fetcher.yarn-berry-offline;
      #   };
      # });

      # yarn-berry_4-fetcher = prev.yarn-berry_4-fetcher.overrideScope (f: p: {
      #   yarnBerryConfigHook = p.yarnBerryConfigHook.override {
      #     diffutils = final.buildPackages.diffutils;
      #     nodejs = final.buildPackages.nodejs;
      #     yarn-berry-offline = buildPackages.yarn-berry_4-fetcher.yarn-berry-offline;
      #   };
      # });

      # # `yarn-berry.passthru.yarnBerryConfigHook` &c aren't spliced,
      # # however `yarn-berry_{3,4}-fetcher` is that same `yarn-berry_{3,4}.passthru` scope but properly spliced.
      # # i should port nixpkgs `yarn-berry.yarnBerryConfigHook` users over to `yarn-berry_{3,4}-fetcher.yarnBerryConfigHook`
      # # but in the meantime, force `yarn-berry.yarnBerryConfigHook` to be equivalent
      # yarn-berry = prev.yarn-berry.overrideAttrs (upstream: {
      #   passthru = upstream.passthru // {
      #     inherit (final.yarn-berry_4-fetcher)
      #       berryCacheVersion
      #       berryOfflinePatches
      #       berryVersion
      #       # callPackage
      #       fetchYarnBerryDeps
      #       libzip
      #       # newScope
      #       # override
      #       # overrideDerivation
      #       # overrideScope
      #       # packages
      #       yarn-berry
      #       yarn-berry-fetcher
      #       yarn-berry-offline
      #       yarnBerryConfigHook
      #       ;
      #   };
      # });
      # yarn-berry_3 = prev.yarn-berry_3.overrideAttrs (upstream: {
      #   passthru = upstream.passthru // {
      #     inherit (final.yarn-berry_3-fetcher)
      #       berryCacheVersion
      #       berryOfflinePatches
      #       berryVersion
      #       # callPackage
      #       fetchYarnBerryDeps
      #       libzip
      #       # newScope
      #       # override
      #       # overrideDerivation
      #       # overrideScope
      #       # packages
      #       yarn-berry
      #       yarn-berry-fetcher
      #       yarn-berry-offline
      #       yarnBerryConfigHook
      #       ;
      #   };
      # });
      # yarn-berry_4 = prev.yarn-berry_4.overrideAttrs (upstream: {
      #   passthru = upstream.passthru // {
      #     inherit (final.yarn-berry_4-fetcher)
      #       berryCacheVersion
      #       berryOfflinePatches
      #       berryVersion
      #       # callPackage
      #       fetchYarnBerryDeps
      #       libzip
      #       # newScope
      #       # override
      #       # overrideDerivation
      #       # overrideScope
      #       # packages
      #       yarn-berry
      #       yarn-berry-fetcher
      #       yarn-berry-offline
      #       yarnBerryConfigHook
      #       ;
      #   };
      # });

      # yt-dlp = let
      #   # XXX(2026-02-04): yt-dlp accepts one of 4 JS runtimes, in order:
      #   # - deno
      #   # - nodejs
      #   # - quickjs (a.k.a. quickjs-ng)
      #   # - bun
      #   # nixpkgs allows providing any of these simply by overriding the `deno` callpackage argument,
      #   # but yt-dlp only actually checks for `deno` unless configured otherwise (i guess there's some runtime config?)
      #   # jsRuntime = final.deno;  # 2026-02-04: doesn't cross compile
      #   jsRuntime = final.nodejs;  # 2026-02-04: runtime error: "WARNING: [youtube] [jsc] Error solving n challenge request using "node" provider: Error running node process (returncode: 1): found 0 sig function possibilities."
      #   # jsRuntime = final.quickjs-ng; # 2026-02-04: runtime error: "WARNING: [youtube] [jsc] Error solving n challenge request using "quickjs" provider: Error running QuickJS process (returncode: 1): found 0 sig function possibilities"
      #   # jsRuntime = final.bun;  # 2026-02-04: doesn't cross compile
      #   #
      #   # TODO: just fix deno cross compilation and drop this overlay: it's unclear if it actually works.
      #   jsRuntimeYtdlpName = {
      #     deno = "deno";
      #     node = "node";
      #     qjs = "quickjs";
      #     bun = "bun";
      #   }.${jsRuntime.meta.mainProgram};
      # in
      #   (prev.yt-dlp.override {
      #     deno = jsRuntime;
      #   }).overrideAttrs (upstream: {
      #     postPatch = (upstream.postPatch or "") + ''
      #       substituteInPlace yt_dlp/YoutubeDL.py \
      #         --replace-fail \
      #           "self.params.get('js_runtimes', {'deno': {}})" \
      #           "self.params.get('js_runtimes', {'${jsRuntimeYtdlpName}': {}})"
      #       substituteInPlace yt_dlp/options.py \
      #         --replace-fail \
      #           "default=['deno']" \
      #           "default=['${jsRuntimeYtdlpName}']"
      #     '';
      #   });
      # yt-dlp = prev.yt-dlp.override {
      #   # TODO(2025-11-17): yt-dlp needs deno (JavaScript) for full capability:
      #   # <https://github.com/NixOS/nixpkgs/pull/460892>
      #   javascriptSupport = false;  # a.k.a.: `deno = null;`
      # };

      # 2023/12/10: zbar barcode scanner: used by megapixels, frog.
      # the video component does not cross compile (qt deps), but i don't need that.
      # N.B.: if desired, the "video" portion (zbarcam-gtk, zbarcam-qt) can be built for only gtk, by configuring with `--without-qt`.
      # N.B.: pyzbar uses `zbar.override { enableVideo = false; }` in nixpkgs;
      #       i could submit a PR to do the same for nixpkgs.
      #       prior art is that <repo:megapixels:develop.sh> uses `apt add ... zbar-devel`,
      #       and the aports for zbar-devel builds with `--disable-video`.
      # 2026/01/27: still broken upstream
      # zbar = prev.zbar.override { enableVideo = false; };
    }
  )
] final prev
