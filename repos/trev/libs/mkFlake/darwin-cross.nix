{ lib }:

let
  isLinuxToDarwin = localSystem: crossSystem: localSystem.isLinux && crossSystem.isDarwin;

  # Only stages that build for or run on darwin are touched, so build -> build
  # (pkgsBuildBuild) keeps native hashes and toolchains like rustc stay cached.
  platformOverlay =
    final: prev:
    let
      involvesDarwin = prev.stdenv.hostPlatform.isDarwin || prev.stdenv.targetPlatform.isDarwin;
      bootstrapAppleSdk = prev.apple-sdk.override { enableBootstrap = true; };
      overrideBintools =
        llvmPackages:
        llvmPackages.overrideScope (
          _llvmFinal: llvmPrev:
          let
            targetPrefix = llvmPrev.bintools-unwrapped.passthru.targetPrefix;
            crossLlvm = llvmPrev.llvm;
            # rustc rebuilds libllvm with a clang stdenv for useLLVM targets, and
            # llvm-exegesis CPU-pinning checks hang in sandboxed Linux builds.
            # Only overridden variants are touched so the default stays cached.
            crossLibllvm = llvmPrev.libllvm // {
              override =
                args:
                (llvmPrev.libllvm.override args).overrideAttrs (_: {
                  doCheck = false;
                });
            };
            crossLibunwind = llvmPrev.libunwind.override { doFakeLibgcc = false; };
            darwinLd = prev.buildPackages.writeShellScript "darwin-ld" ''
              set -eu

              minVersion=
              sdkVersion=
              args=()

              while [ "$#" -gt 0 ]; do
                case "$1" in
                  -macosx_version_min)
                    minVersion="$2"
                    shift 2
                    ;;
                  -sdk_version)
                    sdkVersion="$2"
                    shift 2
                    ;;
                  -z)
                    if [ "$#" -lt 2 ]; then
                      args+=("$1")
                      shift
                    else
                      case "$2" in
                        now|relro|text)
                          shift 2
                          ;;
                        *)
                          args+=("$1" "$2")
                          shift 2
                          ;;
                      esac
                    fi
                    ;;
                  # nixpkgs passes --undefined-version, an ELF option, to all LLVM
                  # linkers in some packages, like zlib
                  -lrt|--undefined-version)
                    shift
                    ;;
                  *)
                    args+=("$1")
                    shift
                    ;;
                esac
              done

              if [ -z "$minVersion" ] && [ -n "$sdkVersion" ]; then
                minVersion="''${MACOSX_DEPLOYMENT_TARGET:-$sdkVersion}"
              fi

              if [ -n "$minVersion" ]; then
                if [ -z "$sdkVersion" ]; then
                  sdkVersion="$minVersion"
                fi
                args+=("-platform_version" "macos" "$minVersion" "$sdkVersion")
              fi

              exec ${lib.getBin llvmPrev.lld}/bin/ld64.lld "''${args[@]}"
            '';
            # The strip hook always passes -p, which llvm-strip rejects for
            # Mach-O, so outputs would silently stay unstripped.
            darwinStrip = prev.buildPackages.writeShellScript "darwin-strip" ''
              set -eu

              args=()

              for arg in "$@"; do
                case "$arg" in
                  -p|--preserve-dates)
                    ;;
                  *)
                    args+=("$arg")
                    ;;
                esac
              done

              exec ${lib.getBin crossLlvm}/bin/llvm-strip "''${args[@]}"
            '';
            darwinInstallNameTool = prev.buildPackages.writeShellScriptBin "install_name_tool" ''
              export LLVM_INSTALL_NAME_TOOL=${lib.escapeShellArg "${lib.getBin crossLlvm}/bin/llvm-install-name-tool"}
              export LDID=${lib.escapeShellArg "${lib.getBin prev.buildPackages.ldid}/bin/ldid"}
              exec ${prev.buildPackages.python3}/bin/python3 ${./darwin-install-name-tool.py} "$@"
            '';
            fixCompilerRt =
              package:
              package.overrideAttrs (old: {
                cmakeFlags = map (lib.replaceStrings
                  [ "/${targetPrefix}lipo" ]
                  [ "/${targetPrefix}llvm-lipo" ]
                ) old.cmakeFlags;
              });
          in
          {
            libllvm = crossLibllvm;
            bintools-unwrapped = llvmPrev.bintools-unwrapped.overrideAttrs (old: {
              buildCommand = old.buildCommand + ''
                if [ -n ${lib.escapeShellArg old.passthru.targetPrefix} ]; then
                  ln -sf ${darwinInstallNameTool}/bin/install_name_tool \
                    "$out/bin/${old.passthru.targetPrefix}install_name_tool"
                  ln -sf ${lib.getBin crossLlvm}/bin/llvm-libtool-darwin \
                    "$out/bin/${old.passthru.targetPrefix}libtool"
                  ln -sf ${lib.getBin crossLlvm}/bin/llvm-lipo \
                    "$out/bin/${old.passthru.targetPrefix}lipo"
                  ln -sf ${lib.getBin crossLlvm}/bin/llvm-otool \
                    "$out/bin/${old.passthru.targetPrefix}otool"

                  ln -sf ${darwinInstallNameTool}/bin/install_name_tool "$out/bin/install_name_tool"
                  ln -sf ${lib.getBin crossLlvm}/bin/dsymutil "$out/bin/dsymutil"
                  ln -sf ${lib.getBin crossLlvm}/bin/llvm-libtool-darwin "$out/bin/libtool"
                  ln -sf ${lib.getBin crossLlvm}/bin/llvm-lipo "$out/bin/lipo"
                  ln -sf ${lib.getBin crossLlvm}/bin/llvm-otool "$out/bin/otool"
                  ln -sf ${darwinLd} "$out/bin/${old.passthru.targetPrefix}ld"
                  ln -sf ${darwinStrip} "$out/bin/${old.passthru.targetPrefix}strip"
                fi
              '';
              passthru = old.passthru // {
                unsupportedHardeningFlags = (old.passthru.unsupportedHardeningFlags or [ ]) ++ [
                  "bindnow"
                  "relro"
                ];
              };
            });
            compiler-rt-libc = fixCompilerRt (
              llvmPrev.compiler-rt-libc.overrideAttrs (old: {
                buildInputs = (old.buildInputs or [ ]) ++ [ crossLibunwind ];
                # nixpkgs only sets these when the compiler's libcxx is LLVM's,
                # but darwin cross compilers use the SDK's. Without the builtins
                # library, compiler-rt links gcc_s and other libraries that its
                # static library probes always "find", which ld64 can't.
                cmakeFlags = old.cmakeFlags ++ [
                  (lib.cmakeFeature "SANITIZER_CXX_ABI" "libcxxabi")
                  (lib.cmakeFeature "SANITIZER_CXX_ABI_LIBNAME" "libcxxabi")
                  (lib.cmakeBool "COMPILER_RT_USE_BUILTINS_LIBRARY" true)
                ];
                # The inherited hook assumes ELF libatomic libraries and also
                # attempts to link Darwin's platform directory into itself.
                postInstall = ''
                  for library in "$out/lib"/*/*; do
                    if [ -f "$library" ]; then
                      ln -s "$library" "$out/lib"
                    fi
                  done
                '';
              })
            );
            compiler-rt-no-libc = fixCompilerRt llvmPrev.compiler-rt-no-libc;
            libunwind = crossLibunwind;
          }
        );
      # nixpkgs drops libresolv from the SDK in favor of its own build, whose
      # install name is its store path. Binaries linked against it (including Go
      # binaries, which pass -lresolv to the external linker) would then fail to
      # load on Macs without Nix, so point it at the ABI-compatible system copy.
      fixLibresolv =
        libresolv:
        libresolv.overrideAttrs (old: {
          postFixup = (old.postFixup or "") + ''
            ${prev.stdenv.cc.targetPrefix}install_name_tool \
              -id /usr/lib/libresolv.9.dylib "''${!outputLib}/lib/libresolv.9.dylib"
          '';
        });

      # Same for libiconv, which Rust binaries link, and libcharset, which it
      # re-exports. The re-export keeps its store path, so the linker can find it.
      # Static builds don't have the dylibs.
      fixLibiconv =
        libiconv:
        if libiconv.stdenv.hostPlatform.isStatic then
          libiconv
        else
          libiconv.overrideAttrs (old: {
            postFixup = (old.postFixup or "") + ''
              for library in libiconv.2.dylib libcharset.1.dylib; do
                ${prev.stdenv.cc.targetPrefix}install_name_tool \
                  -id "/usr/lib/$library" "''${!outputLib}/lib/$library"
              done
            '';
          });
    in
    lib.optionalAttrs involvesDarwin {
      apple-sdk = bootstrapAppleSdk;
      llvmPackages = final.llvmPackages_21;
      llvmPackages_21 = overrideBintools prev.llvmPackages_21;
    }
    // lib.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
      darwin = prev.darwin.overrideScope (
        _darwinFinal: darwinPrev: {
          libiconv = fixLibiconv darwinPrev.libiconv;
          libresolv = fixLibresolv darwinPrev.libresolv;
        }
      );
    };

  goOverlay =
    final: prev:
    let
      isLinuxToDarwinTarget = prev.stdenv.buildPlatform.isLinux && prev.stdenv.targetPlatform.isDarwin;
      isLinuxToDarwinHost = prev.stdenv.buildPlatform.isLinux && prev.stdenv.hostPlatform.isDarwin;
      targetLibresolv = final.pkgsBuildTarget.targetPackages.darwin.libresolv;
      targetSuffix = lib.replaceStrings [ "-" ] [ "_" ] prev.stdenv.targetPlatform.config;

      # The bootstrap SDK omits libresolv, but Go builds its target standard
      # library with cgo and invokes the target compiler outside stdenv hooks.
      #
      # nixpkgs makes cross toolchains link externally whenever cgo is enabled,
      # since go's internal linker can't pick an ELF interpreter. Mach-O has no
      # interpreter, so go chooses like upstream: pure go binaries are linked
      # internally and only reference system libraries by their fixed paths.
      fixGo =
        goCompiler:
        goCompiler.overrideAttrs (old: {
          depsBuildTarget = (old.depsBuildTarget or [ ]) ++ [ targetLibresolv ];
          env = removeAttrs (old.env or { }) [ "GO_EXTLINK_ENABLED" ] // {
            "NIX_CFLAGS_COMPILE_${targetSuffix}" = "-isystem ${lib.getDev targetLibresolv}/include";
            "NIX_LDFLAGS_${targetSuffix}" = "-L${lib.getLib targetLibresolv}/lib";
          };
        });

      parseGoName = name: builtins.match "go_([0-9]+)_([0-9]+)" name;
      builderNameFor =
        name:
        let
          version = parseGoName name;
        in
        "buildGo${builtins.elemAt version 0}${builtins.elemAt version 1}Module";
      goVersionNames = builtins.filter (name: parseGoName name != null) (builtins.attrNames prev);
      goBuilderPairs = builtins.filter (pair: builtins.hasAttr pair.builder prev) (
        map (goName: {
          inherit goName;
          builder = builderNameFor goName;
        }) goVersionNames
      );

      goCompilerOverrides = lib.optionalAttrs isLinuxToDarwinTarget (
        lib.genAttrs goVersionNames (name: fixGo prev.${name})
      );
      goBuilderOverrides = lib.optionalAttrs isLinuxToDarwinHost (
        builtins.listToAttrs (
          map (pair: {
            name = pair.builder;
            value = prev.${pair.builder}.override {
              go = final.buildPackages.${pair.goName};
            };
          }) goBuilderPairs
        )
      );
    in
    goCompilerOverrides // goBuilderOverrides;

  overlay = lib.composeExtensions platformOverlay goOverlay;

  fixPackage =
    packages: package:
    if package == null then
      null
    else if
      lib.isDerivation package
      && isLinuxToDarwin package.stdenv.buildPlatform package.stdenv.hostPlatform
      && lib.getName package != lib.getName packages.libiconv
      && lib.getName package != lib.getName packages.darwin.libresolv
    then
      package.overrideAttrs (
        old:
        {
          buildInputs = (old.buildInputs or [ ]) ++ [
            packages.libiconv
            packages.darwin.libresolv
          ];
        }
        # mkRustPackage compiles the dependencies in a separate derivation
        // lib.optionalAttrs (lib.isDerivation (old.cargoArtifacts or null)) {
          cargoArtifacts = fixPackage packages old.cargoArtifacts;
        }
      )
    else
      package;

  config = {
    allowUnsupportedSystem = true;

    replaceCrossStdenv =
      { baseStdenv, ... }:
      baseStdenv.override (old: {
        extraBuildInputs = map (
          package:
          if lib.isDerivation package && lib.getName package == "apple-sdk" then
            package.override { enableBootstrap = true; }
          else
            package
        ) (old.extraBuildInputs or [ ]);
      });
  };
in
{
  inherit
    config
    fixPackage
    isLinuxToDarwin
    overlay
    ;

  configureCrossSystem =
    localSystem: crossSystem:
    if isLinuxToDarwin localSystem crossSystem then
      crossSystem
      // {
        useLLVM = true;
        linker = "lld";
      }
    else
      crossSystem;
}
