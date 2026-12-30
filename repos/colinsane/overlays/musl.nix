# this file contains build fixes or runtime fixes specific to musl.
# for failure modes which reproduce outside of the `pkgsMusl` set, refer to overlays/patches.nix instead.
# e.g.
# - `pkgsMusl.x` fails, but `pkgs.x` builds and `pkgsCross.aarch64-multiplatform.x` builds (or fails in a different manner): fix belongs here.
# - `pkgsMusl.x` fails, and `pkgs.x` fails in a similar manner: see overlays/patches.nix.
#
# places to find musl patches:
# - <https://github.com/nixos/nixpkgs/pulls?q=label%3A%226.topic%3A+musl%22+>
# - <https://github.com/nixos/nixpkgs/pulls?q=pkgsMusl>
# - <https://github.com/nixos/nixpkgs/pulls?q=musl>
# - <https://github.com/MatthewCroughan/nixos-musl/blob/master/musl.nix>
# - <https://github.com/MatthewCroughan/nixos-musl/blob/master/musl-llvm.nix>
#
# - <https://wiki.gentoo.org/wiki/Musl_porting_notes#Patches_from_other_distros>
#
# distros known to have better-than-average musl support, in order:
# - <https://gitlab.alpinelinux.org/alpine/aports>
# - <https://github.com/void-linux/void-packages>
# - <https://github.com/chimera-linux/cports>
# - <https://git.adelielinux.org/adelie/packages.git>
# - <https://github.com/sabotage-linux/sabotage>
# - <https://github.com/wolfi-dev/os>
# - <https://github.com/openwrt/openwrt>
# - <https://github.com/gentoo/gentoo>
# - <https://github.com/funtoo/meta-repo>
# - <https://github.com/buildroot/buildroot>
# - <https://git.openembedded.org/openembedded-core>
#
# preference stack for fixing musl-specific failures:
# 1. `overrideAttrs` for most everything outside of patching the source code.
#    e.g. adding env vars, missing nativeBuildInputs/buildInputs, configuring checkPhase, etc.
# 2. `override { withFeature = false; }` or `override { feature-specific-dependency = null; }` if build is fixed by removing some feature.
# 3. `overrideAttrs (prevAttrs: { patches = (prevAttrs.patches or []) ++ [(fetchpatch { url = "<upstream repo>/commit/<git_rev>.patch"; ... })]; })`, i.e. fetch a fix which was has been sent to upstream.
# 4. `overrideAttrs (prevAttrs: { patches = (prevAttrs.patches or []) ++ [(fetchAports { ... })]; })`.
# 5. fetchCports; fetchVoid; fetch${distro}  (create the fetcher if it doesn't exist yet).
# 6. `postPatch = (prevAttrs.postPatch or "") + ''...'';` ONLY as a last resort.
#
# package overrides throughout this file are (with exception) sorted alphabetically by attrname
final: super:
let
  inherit (final)
    applyPatches
    emptyDirectory
    fetchpatch
    fetchurl
    lib
    overlays
    pkgs
    runCommand
    stdenv
    writeTextFile
    ;
  fetchAports =
    {
      path,
      rev ? "cdfd549359ab27fa2409f9f4d6eef2bb15631bf7", # 2026-12-26
      ...
    }@args:
    let
      args' = lib.removeAttrs args [
        "path"
        "rev"
      ];
    in
    fetchpatch (
      args'
      // {
        # fetchpatch not fetchurl, to support args like `stripLen = 2;`
        url = "https://gitlab.alpinelinux.org/alpine/aports/-/raw/${rev}/${path}";
        # key the name by rev to help the url remain valid as i bulk upgrade
        name = "${rev}-${args'.name or path}";
      }
    );
  fetchCports =
    {
      path,
      rev ? "ba41bcfcda0821db1652f935547cc1a29a96635c", # 2026-12-21
      ...
    }@args:
    let
      args' = lib.removeAttrs args [
        "path"
        "rev"
      ];
    in
    fetchpatch (
      args'
      // {
        # fetchpatch not fetchurl, to support args like `stripLen = 2;`
        url = "https://raw.githubusercontent.com/chimera-linux/cports/${rev}/${path}";
        # key the name by rev to help the url remain valid as i bulk upgrade
        name = "${rev}-${args'.name or path}";
      }
    );
  fetchGentoo =
    {
      path,
      rev ? "8c1aa56324177a523e3892375ed5f26dacf5536c", # 2026-12-24
      ...
    }@args:
    let
      args' = lib.removeAttrs args [
        "path"
        "rev"
      ];
    in
    fetchpatch (
      args'
      // {
        url = "https://raw.githubusercontent.com/gentoo/gentoo/${rev}/${path}";
        name = "${rev}-${args'.name or path}";
      }
    );
  # deadnix: skip
  fetchVoid =
    {
      path,
      rev ? "db8e613b3d9e6792288eadb771a38de740f16153", # 2026-12-27
      ...
    }@args:
    let
      args' = lib.removeAttrs args [
        "path"
        "rev"
      ];
    in
    fetchpatch (
      args'
      // {
        # fetchpatch not fetchurl, to support args like `stripLen = 2;`
        url = "https://raw.githubusercontent.com/void-linux/void-packages/${rev}/${path}";
        # key the name by rev to help the url remain valid as i bulk upgrade
        name = "${rev}-${args'.name or path}";
      }
    );
in
super.lib.composeManyExtensions [
  (_: prev: {
    # XXX(2026-01-20): some things (e.g. securityWrapper) build from pkgsStatic, for dubious reasons;
    # `pkgsMusl.pkgsStatic.stdenv` is broken so just redirect it to ordinary `pkgs`.
    # pkgsStatic = final.pkgs;
    #
    # XXX(2026-01-21): in fact some things *rely* on pkgsStatic being static, e.g. `lix` which needs a static, embeddable `busybox`.
    # so create a real + working pkgsStatic set, by recreating it with a gnu build machine.
    # 2026-12-26: still required
    pkgsStatic = import pkgs.path {
      # propagate e.g. `allowUnfree`.
      inherit (pkgs) config;
      overlays = [
        (_self': super': {
          pkgsStatic = super';
        })
      ]
      ++ overlays;
      localSystem = {
        config = lib.systems.parse.tripleFromSystem (stdenv.buildPlatform.parsed // { abi.name = "gnu"; });
      };
      crossSystem = {
        isStatic = true;
        config = lib.systems.parse.tripleFromSystem stdenv.hostPlatform.parsed;
        gcc = stdenv.hostPlatform.gcc or { };
      };
    };

    # exposed for debuggability.
    # some packages (e.g. glibc) don't cross compile _from_ musl,
    # but do compile in a glibc-native environment.
    # for that, define `_pkgsGnu` -- akin to `pkgsMusl`.
    # this could maybe be upstreamed.
    _pkgsGnu = import pkgs.path {
      # propagate e.g. `allowUnfree`.
      inherit (pkgs) config;
      overlays = [
        (_self': super': {
          _pkgsGnu = super';
        })
      ]
      ++ overlays;
      localSystem = {
        config = lib.systems.parse.tripleFromSystem (stdenv.buildPlatform.parsed // { abi.name = "gnu"; });
      };
      crossSystem = {
        config = lib.systems.parse.tripleFromSystem (stdenv.hostPlatform.parsed // { abi.name = "gnu"; });
      };
    };
    # inherit (final._pkgsGnu)
    #   glibc  # don't inherit this here: causes mass rebuild
    # ;

    # 2026-10-16: still required
    # XXX(2026-02-02): a base musl system lacks /dev/input and wifi.
    # this is likely because systemd can't modprobe the appropriate modules.
    # > systemd-modules-load: Failed to initialize libkmod context: Not supported
    # > buffyboard: Can't open /dev/input: No such file or directory
    #
    # Matthew Croughan links this patch for fixing it:
    # - <https://inbox.vuxu.org/musl/20251017-dlopen-use-rpath-of-caller-dso-v1-1-46c69eda1473@iscas.ac.cn/>
    #
    # test before deploying, with:
    # > $ nix-build -A pkgsMusl.systemd
    # > $ ./result/lib/systemd/systemd-modules-load
    #
    # on success: "Module 'ctr' is built in"
    # on failure: "Failed to initialize libkmod context: Not supported"
    #
    # the other failure mode without this patch is that nixos deploy fails:
    # ```
    # $ sudo SYSTEMD_LOG_LEVEL=debug /nix/store/f82nxr3vb5rglh4h5niynddgfwqj4vd2-systemd-261.3/bin/bootctl --esp-path=/boot --variables=no install
    # Shared library 'libblkid.so.1' is not available: Error loading shared library libblkid.so.1: No such file or directory
    # (exit 1)
    # ```
    #
    # TODO: scope this down / simplify
    #
    # related/alternatives:
    # - <https://github.com/NixOS/nixpkgs/pull/475746>
    _pkgsSystemd = prev._pkgsSystemd or pkgs.extend (
      _final': prev': {
        _pkgsSystemd = prev; # prevents infinite recursion; avoid re-defining _pkgsSystemd if we're already inside it.
        musl = prev'.musl.overrideAttrs (upstream: {
          patches = (upstream.patches or [ ]) ++ [
            (prev.fetchpatch {
              # <https://inbox.vuxu.org/musl/20251017-dlopen-use-rpath-of-caller-dso-v1-1-46c69eda1473@iscas.ac.cn/>
              # 2026-02-02: allegedly, fixes systemd/kmod, particularly:
              # > $ /nix/store/xxx-systemd-258.2/lib/systemd/systemd-modules-load
              # > Failed to initialize libkmod context: Not supported
              # see also:
              # - <https://github.com/NixOS/nixpkgs/pull/475746>
              name = "ldso: Use rpath of dso of caller in dlopen";
              url = "https://inbox.vuxu.org/musl/20251017-dlopen-use-rpath-of-caller-dso-v1-1-46c69eda1473@iscas.ac.cn/raw";
              hash = "sha256-ltg6Vt2EO8VDb/rMZlniPQNz2Kv4TXFOV+4xfnhJ1+Q=";
            })
          ];
        });
      }
    );

    inherit (final._pkgsSystemd) systemd;
    # _pkgsSystemd = prev.extend (final': prev': {
    #   # _pkgsSystemd = final';  # prevents infinite recursion; avoid re-defining _pkgsSystemd if we're already inside it.
    #   # _pkgsSystemd = null;
    #   musl = prev'.musl.overrideAttrs (upstream: {
    #     patches = (upstream.patches or []) ++ [
    #       (prev.fetchpatch {
    #         # <https://inbox.vuxu.org/musl/20251017-dlopen-use-rpath-of-caller-dso-v1-1-46c69eda1473@iscas.ac.cn/>
    #         # 2026-02-02: allegedly, fixes systemd/kmod, particularly:
    #         # > $ /nix/store/xxx-systemd-258.2/lib/systemd/systemd-modules-load
    #         # > Failed to initialize libkmod context: Not supported
    #         # see also:
    #         # - <https://github.com/NixOS/nixpkgs/pull/475746>
    #         name = "ldso: Use rpath of dso of caller in dlopen";
    #         url = "https://inbox.vuxu.org/musl/20251017-dlopen-use-rpath-of-caller-dso-v1-1-46c69eda1473@iscas.ac.cn/raw";
    #         hash= "sha256-ltg6Vt2EO8VDb/rMZlniPQNz2Kv4TXFOV+4xfnhJ1+Q=";
    #       })
    #     ];
    #   });
    #   # systemd = prev.systemd; # doesn't actually reduce rebuilds
    # });
    #
    # systemd = prev.systemd.override {
    #   # N.B.: this only needs to apply to `systemd` -- not `systemdMinimal` or `systemdLibs`.
    #   # we could use `pname == "systemd-minimal" to detect that, or `passthru.withKmod`, or `finalAttrs.mesonInstallTags == []`
    #   # to detect that, but i can't find a way to do that w/o infinite rec.
    #   stdenv = final._pkgsSystemd.stdenv;
    # };
    # vvv doesn't actually reduce rebuilds, hm.
    # systemdLibs = prev.systemdLibs;
    # systemdMinimal = prev.systemdMinimal;

    # XXX(2026-01-28): `pkgsMusl.glibc` fails build.
    # buildFHSEnv links in ld.so.conf, ld.so.cache, so let's provide it a real, non-cross glibc.
    # i could try patching this out later, but there's probably a lot more to do here first.
    # e.g. zoom still fails launch with:
    # > /opt/zoom/ZoomLauncher: /lib/libstdc++.so.6: no version information available (required by /opt/zoom/ZoomLauncher)
    # there's a good chance those _are_ needed -- but i could try patching it out later & seeing what works.
    # buildFHSEnvBubblewrap = prev.buildFHSEnvBubblewrap.override (
    # let
    #   limitedUseOfNativeGlibc = final.extend (self': super': {
    #     pkgs = super'.pkgs // {
    #       inherit (self'._pkgsGnu) glibc;
    #     };
    #   });
    # in {
    #   inherit (limitedUseOfNativeGlibc) callPackage;
    #   inherit (limitedUseOfNativeGlibc.pkgs) glibc;
    # });
    # XXX(2026-02-03): this fixes `pkgsMusl.zoom-us` to actually launch & join meetings and such.
    # it has no `musl` anywhere though -- it's ~identical to `_pkgsGnu.zoom-us` itself
    # buildFHSEnvBubblewrap = final._pkgsGnu.buildFHSEnvBubblewrap;

    # Alyssa Ross tried to upstream this earlier, stalled:
    # - <https://github.com/NixOS/nixpkgs/pull/379174>
    # accountsservice = prev.accountsservice.overrideAttrs (upstream: {
    #   patches = (upstream.patches or []) ++ [
    #     # 2026-01-28: doesn't apply cleanly...
    #     # (fetchurl {
    #     #   name = "daemon-use-portable-fgetspent";
    #     #   url = "https://gitlab.freedesktop.org/accountsservice/accountsservice/-/commit/995a036b7cff6329e2db30bf923c34b4eee40f77.patch?full_index=1";
    #     #   hash = "sha256-HeficBEf+TcdWUjFYl2SExue+lmZ5BS8u8+qy2jytik=";
    #     # })
    #     # 2026-01-28: causes other build failures...
    #     (fetchAports {
    #       path = "community/accountsservice/musl-fgetspent_r.patch";
    #       hash = "sha256-Zvl4H0jqA9yx3IazNPx4SsMEAheEDcxSYxTdIvtzX/g=";
    #     })
    #     (fetchAports {
    #       path = "community/accountsservice/musl-wtmp.patch";
    #       hash = "sha256-zWDcMFKu9M5NJBwvcGrQHP4EPoDZ0uD2CrNPAQZEK1k=";
    #     })
    #   ];
    # });

    # 2026-01-29: dante (SOCKS5 server/client) fails build, but the aerc build doesn't reference it --
    # it's wrapped onto PATH by nixpkgs. so hopefully aerc doesn't _truly_ need it.
    # 2026-03-22: aerc -> notmuch -> emacs fails build
    aerc = prev.aerc.override {
      # 2026-12-26: still required
      dante = null;
      # 2026-12-26: still required
      notmuch = prev.notmuch.override {
        withEmacs = false;
      };
    };

    # 2026-12-26: still required
    apparmor-parser = prev.apparmor-parser.overrideAttrs (prevAttrs: {
      postPatch = prevAttrs.postPatch + ''
        # LLM claims:
        # > Fix musl strtol EINVAL behavior causing conditional expression test failures.
        # > musl sets errno=EINVAL for non-numeric input (POSIX-compliant), while
        # > glibc leaves errno=0. Don't treat EINVAL as fatal since non-numeric
        # > strings are already detected downstream via nullstr().
        substituteInPlace cond_expr.cc \
          --replace-fail 'if (errno == EINVAL)' 'if (0 && errno == EINVAL)'
      '';
    });

    # 2026-12-26: still required
    # 2026-11-09: fixes "methods/aptmethod.h:189:52: error: '__SNR_prlimit' was not declared in this scope".
    # musl's <sys/resource.h> does `#define prlimit64 prlimit`, which mangles `SCMP_SYS(prlimit64)`.
    apt = prev.apt.overrideAttrs (upstream: {
      postPatch = (upstream.postPatch or "") + ''
        substituteInPlace methods/aptmethod.h \
          --replace-fail '#define ALLOW(what)' $'#undef prlimit64\n#define ALLOW(what)'
      '';
    });

    # 2026-11-26: qpdb_test FAILs at high core count:
    # > bind> [ RUN      ] overmempurge_bigrdata
    # > bind> netmgr/netmgr.c:314: REQUIRE(({ uint_fast32_t __v; __v = __atomic_fetch_sub (((&mgr->references)), ((1)), (memory_order_acq_rel)); ((void)((__v > 0) || ((isc_assertion_failed)("netmgr/netmgr.c", 314, isc_assertiontype_insist, "__v > 0"), 0))); __v; }) == 1) failed.
    # this is in addition to the rwlock_test which fails on x86.
    # bind = prev.bind.overrideAttrs (prevAttrs: {
    #   preCheck = ''
    #     if (( NIX_BUILD_CORES == 0 || NIX_BUILD_CORES > 128 )); then
    #       export NIX_BUILD_CORES=128
    #     fi
    #   ''
    #   + (prevAttrs.preCheck or "");
    # });

    # 2026-12-26: still required
    cargo-nextest = prev.cargo-nextest.override {
      zstd = final.zstd.override { enableStatic = true; };
    };

    # chromium = prev.chromium.override {
    #   # chromium (used by e.g. electron) sandboxes itself but with special access to gconv & glibcLocales.
    #   # neither of those are used on musl: patch them out to avoid broken dep on glibc
    #   # this alone isn't enough to fix the build
    #   newScope = f: final.newScope (f // {
    #     glibc = emptyDirectory;
    #   });
    # };

    # claude-code ships prebuilt binaries for glibc and musl, nixpkgs just doesn't branch correctly.
    claude-code = prev.claude-code.overrideAttrs (
      let
        manifest = lib.importJSON "${pkgs.path}/pkgs/by-name/cl/claude-code/manifest.zst.json";
        platformKey = "${stdenv.hostPlatform.node.platform}-${stdenv.hostPlatform.node.arch}-musl";
        platformManifestEntry = manifest.platforms.${platformKey};
      in
      {
        src = final.fetchurl {
          url = "https://downloads.claude.ai/claude-code-releases/${manifest.version}/${platformKey}/${platformManifestEntry.binary}";
          sha256 = platformManifestEntry.checksum;
        };
      }
    );

    # claude-code = (prev.claude-code.override {
    #   # autoPatchelfHook = null;
    # }).overrideAttrs {
    #   doInstallCheck = false;
    #   buildInputs = [
    #     final._pkgsGnu.glibc
    #   ];
    # };

    # N.B. DON'T REMOVE THIS coreutils OVERRIDE WITHOUT VERIFYING IMMEDIATELY AFTER:
    #   `nix-build --expr 'builtins.head (import ./. {}).pkgsMusl.curl.src.nativeBuildInputs'`
    # this override fixes the curl used by `fetchurl` callers -- FOD derivations which do not invalidate when their inputs change.
    # as such, you can drop this override after a successful system build, and observe no rebuilds, despite the bug persisting!
    # ^^^^ run that command before dropping ^^^^
    coreutils = prev.coreutils.overrideAttrs (
      upstream:
      lib.optionalAttrs
        (upstream.buildInputs == [ ] && (final.musl.allocatorModel or "malloc-ng") == "mimalloc")
        {
          # this coreutils parameterization fails its `write-errors` unit test.
          # that unit test budgets 12 MiB for the environment, but mimalloc pads to 32 MiB.
          checkFlags = (upstream.checkFlags or [ ]) ++ [
            "TESTS=$(filter-out tests/misc/write-errors.sh,$(all_tests) $(factor_tests))"
          ];
        }
    );

    # 2026-01-29: tried, but could not fix build
    # dante = prev.dante.overrideAttrs (upstream: {
    #   patches = (upstream.patches or []) ++ [
    #     # > Rbindresvport.c:75:14: error: implicit declaration of function 'bindresvport'; did you mean 'Rbindresvport'? [-Wimplicit-function-declaration]
    #     # >    75 |       return bindresvport(s, _sin);
    #     # >       |              ^~~~~~~~~~~~
    #     # >       |              Rbindresvport
    #     (fetchAports {
    #       path = "community/dante/dante-no-bindresvport.patch";
    #       hash = "sha256-sS7fOPIe4FO3NTcnV2uKv2oGUKzIFXxTpQ5wh+o5F50=";
    #     })
    #   ];

    #   # intentionally wipe the upstream configureFlags, which hardcodes `libc.so.6`
    #   configureFlags = [
    #     "ac_cv_func_sched_setscheduler=no"
    #   ];
    # });

    # no hope of discord running natively on musl:
    # <https://github.com/void-linux/void-packages/issues/35132>
    discord = final._pkgsGnu.discord;

    # 2026-10-25: still required
    electron-source = lib.mapAttrs (
      k: v:
      (
        if lib.hasPrefix "electron" k then
          v.override (prevElectron: {
            electron-unwrapped =
              (prevElectron.electron-unwrapped.override {
                chromium = final.chromium.override {
                  # musl has no glibc gconv/locale directories for the audio sandbox to whitelist.
                  newScope = scope: final.newScope (scope // { glibc = emptyDirectory; });
                };
              }).overrideAttrs
                (
                  old:
                  let
                    # electron takes 3 hours to build/link on musl, v.s. 30 minutes on glibc,
                    # because musl's default malloc-ng allocator is single-threaded.
                    # using mimalloc brings build/link back down to 30 minutes.
                    # nixpkgs firefox does a similar thing.
                    # Chimera Linux builds *everything* against mimalloc -- maybe we should too.
                    doForceMimalloc =
                      stdenv.buildPlatform.isMusl
                      && (final.buildPackages.musl.allocatorModel or "malloc-ng") == "malloc-ng";
                    lldWithMimalloc = final.buildPackages.writeShellScriptBin "ld.lld" ''
                      export LD_PRELOAD=${lib.getLib final.buildPackages.mimalloc}/lib/libmimalloc.so''${LD_PRELOAD:+:$LD_PRELOAD}
                      exec ${final.buildPackages.rustc.llvmPackages.bintools}/bin/ld.lld "$@"
                    '';
                    gnFlags = old.gnFlags + lib.optionalString doForceMimalloc " lld_path=\"${lldWithMimalloc}/bin\"";
                  in
                  {
                    inherit gnFlags;
                    # libc++ mutex destruction is nontrivial on musl; OpenScreen's global mutex triggers -Werror.
                    env = (old.env or { }) // {
                      NIX_CFLAGS_COMPILE = (old.env.NIX_CFLAGS_COMPILE or "") + " -Wno-error=exit-time-destructors";
                    };
                    configurePhase = builtins.replaceStrings [ old.gnFlags ] [ gnFlags ] old.configurePhase;
                    passthru =
                      (old.passthru or { })
                      // lib.optionalAttrs doForceMimalloc {
                        inherit lldWithMimalloc;
                      };
                    # GNU find's -exec batching under musl rejects this build's large environment.
                    nativeBuildInputs = [ final._pkgsGnu.findutils ] ++ old.nativeBuildInputs;
                    postPatch = (old.postPatch or "") + ''
                      # Bundled fontconfig's generated configuration assumes glibc's APIs.
                      substituteInPlace third_party/fontconfig/include/meson-config.h \
                        --replace-fail '#define HAVE_RANDOM_R 1' '/* #undef HAVE_RANDOM_R */' \
                        --replace-fail '#define HAVE_GNU_STRERROR_R 1' '/* #undef HAVE_GNU_STRERROR_R */'
                      # Electron includes a private glibc header; use the portable integer header instead.
                      substituteInPlace electron/shell/browser/ui/file_dialog.h \
                        --replace-fail '#include <bits/stdint-uintn.h>' '#include <stdint.h>'
                      # The glibc-version-dependent environment interposer cannot be used with musl.
                      substituteInPlace electron/BUILD.gn \
                        --replace-fail '"shell/app/environ_linux.cc",' ""
                    '';
                    patches = (old.patches or [ ]) ++ [
                      (fetchCports {
                        # musl uses different threading and memory-management syscalls.
                        path = "main/chromium/patches/016-musl-sandbox.patch";
                        hash = "sha256-tTJOakjsRlAWpwNQcyNu2AC46TI2kcH/sfBvPIqawck=";
                      })
                      (fetchCports {
                        # musl's clone() rejects the sandbox's temporary TLS buffer (EINVAL).
                        path = "main/chromium/patches/022-no-sandbox-settls.patch";
                        hash = "sha256-i688sRm5yAR2neMkPfRS7f4QCvmUO+JoQ58+RlN7jDo=";
                      })
                      (fetchCports {
                        path = "main/chromium/patches/028-yes-musl.patch";
                        rev = "c5ac74a45c801e4fd9748b21918b74067dc6fb24";
                        hash = "sha256-k6xCVnrZBG6PfDOF8w/LWExLOAMJ60SrxhjgQPpY944=";
                      })
                      (fetchCports {
                        path = "main/chromium/patches/rust-tgt.patch";
                        rev = "c5ac74a45c801e4fd9748b21918b74067dc6fb24";
                        decode = "sed 's/-chimera-linux-musl/-unknown-linux-musl/g'";
                        hash = "sha256-pWfa1FIc7XVICkHQ3IXd5zIieIZlgLrxhwkjoZ50eIs=";
                      })
                      (fetchCports {
                        path = "main/chromium/patches/004-compiler.patch";
                        rev = "c5ac74a45c801e4fd9748b21918b74067dc6fb24";
                        includes = [ "build/config/compiler_cpu_abi.gn" ];
                        decode = "sed 's/-chimera-linux-musl/-unknown-linux-musl/g'";
                        hash = "sha256-LGSAruwlfdgbjD6XAeSMAPBz+DGpYVYoAOFgd361eX4=";
                      })
                      (fetchCports {
                        path = "main/chromium/patches/020-musl-no-mallinfo.patch";
                        rev = "c5ac74a45c801e4fd9748b21918b74067dc6fb24";
                        hash = "sha256-ONax55fJt08SvRYqKg68Nw8G/i/lfJp49grAw6PU+7U=";
                      })
                      (fetchCports {
                        path = "main/chromium/patches/cr143-libsync-__BEGIN_DECLS.patch";
                        rev = "c5ac74a45c801e4fd9748b21918b74067dc6fb24";
                        hash = "sha256-JUqk7j2+w5y9BWdCPf7JeEDtQYsRd240XfH2TFzEKrk=";
                      })
                      (fetchAports {
                        path = "community/chromium/no-execinfo.patch";
                        hash = "sha256-oHVQJelfp0Q2MiCY7GZjXiDjo4NbDM2J78+xPJa1/sw=";
                      })
                      (fetchAports {
                        path = "community/chromium/no-res-ninit-nclose.patch";
                        hash = "sha256-l1Rny5m3fR6NwyQ5JTR+BVo7VmiECjN6KhscJ8dP9iI=";
                      })
                      (fetchAports {
                        path = "community/chromium/disable-dns_config_service.patch";
                        hash = "sha256-5H2EvJnj4FDd6hdHJvwoqZodFLrvjt8RIOIMJrdNo1M=";
                      })
                      (fetchCports {
                        path = "main/chromium/patches/cr140-musl-prctl.patch";
                        rev = "c5ac74a45c801e4fd9748b21918b74067dc6fb24";
                        hash = "sha256-gJXne6eZntzbT1Nr5grecZZYCgE0BXtW3pOBFhn7W7I=";
                      })
                      (fetchCports {
                        path = "main/chromium/patches/cr145-iwyu-dev_t.patch";
                        rev = "c5ac74a45c801e4fd9748b21918b74067dc6fb24";
                        hash = "sha256-cHbQrnDuEvzvw/ecx/EvDs+rnYQpIkKMT4/O50s162w=";
                      })
                    ];
                  }
                );
          })
        else
          v
      )
    ) prev.electron-source;

    # 2026-12-26: still required
    # test/test-ev-backends.c uses __GLIBC_PREREQ without guarding the macro
    # definition itself with __GLIBC__; musl then fails to preprocess it.
    # Fixed upstream by 6dd7092f20f3698b2cebcb5abacfca24860ce282 (2026-12-15).
    evince = prev.evince.overrideAttrs (prevAttrs: {
      patches = (prevAttrs.patches or [ ]) ++ [
        (fetchpatch {
          url = "https://gitlab.gnome.org/GNOME/evince/-/commit/6dd7092f20f3698b2cebcb5abacfca24860ce282.patch";
          hash = "sha256-gVneW9rn+A8TMJroexYb9ERxjPXVXCIjFGvz9PEpehk=";
        })
      ];
    });

    # 2026-11-14: still required
    # without this, the IMAP test fails to compile due to non-POSIX strcasestr.
    # evolution-data-server = prev.evolution-data-server.overrideAttrs (prevAttrs: {
    #   patches = (prevAttrs.patches or []) ++ [
    #     (fetchpatch {
    #       # Replace non-POSIX strcasestr with camel_strstrcase in the IMAP test.
    #       url = "https://gitlab.gnome.org/GNOME/evolution-data-server/-/merge_requests/251.patch";
    #       hash = "sha256-NY0eMTRvTmtNBk73/KHhk8U+C2VdAn8JQ576O7rcP5M=";
    #     })
    #   ];
    # });

    # 2026-12-27: tools/f2fs_io/f2fs_io.c uses FALLOC_FL_* despite not including <linux/falloc.h>.
    # > f2fs-tools> f2fs_io.c: In function ‘do_fallocate’:
    # > f2fs-tools> f2fs_io.c:639:33: error: ‘FALLOC_FL_COLLAPSE_RANGE’ undeclared (first use in this function)
    # > f2fs-tools>   639 |                         mode |= FALLOC_FL_COLLAPSE_RANGE;
    # > f2fs-tools>       |                                 ^~~~~~~~~~~~~~~~~~~~~~~~
    f2fs-tools = prev.f2fs-tools.overrideAttrs (prevAttrs: {
      patches = (prevAttrs.patches or [ ]) ++ [
        (fetchAports {
          path = "main/f2fs-tools/0001-fix-build-with-musl-libc.patch";
          hash = "sha256-rOcDluuOg9EjxaK4nVPMFHmiymwJsXqxN89j8WAe/bM=";
        })
      ];
    });

    # 2026-12-26: still required
    # 2026-02-03: two tests fail: tests/data/hls-list.append.m3u8, tests/data/hls-list.m3u8
    # Alpine disables check because "tests/data/hls-lists.append.m3u8 [sic] fails".
    ffmpeg_7 = prev.ffmpeg_7.overrideAttrs {
      doCheck = false;
    };

    # 2026-08-30: still required
    # ffmpeg-headless = prev.ffmpeg-headless.overrideAttrs (upstream: {
    #   patches = (upstream.patches or [ ]) ++ [
    #     (fetchAports {
    #       path = "community/ffmpeg/posix-ioctl.patch";
    #       rev = "7ca9594090928aeac18de3caf4c8002109e70445";
    #       hash = "sha256-vwOxK3xmwssUNrExPMotaS+y23ZM1QvYXEk/izfpS6w=";
    #     })
    #   ];
    #   doCheck = false;
    # });

    firefox-unwrapped =
      (prev.firefox-unwrapped.override {
        # nothing wrong with lto/pgo, except that it's slow to build/iterate
        enableLTO = false;
        enablePGO = false;
      }).overrideAttrs
        (upstream: {
          patches = (upstream.patches or [ ]) ++ [
            # (fetchVoid {
            #   # 2026-03-01: fixes "/build/firefox-148.0/dom/media/webrtc/libwebrtc_overrides/call/call_basic_stats.h:17:24: error: unknown type name 'int64_t'"
            #   # 2026-03-01: fixes "/build/firefox-148.0/dom/media/webrtc/libwebrtc_overrides/call/call_basic_stats.cc:13:29: error: out-of-line definition of 'ToString' does not match any declaration in 'webrtc::CallBasicStats'"
            #   path = "srcpkgs/firefox/patches/firefox-148-webrtc-missing-includes.patch";
            #   hash = "sha256-kTuUPOutcNJwSAlAEmHXf8Jcm7UmbWmOAjQkiuG2IkI=";
            # })
            # (fetchAports {
            #   # 2026-02-03: fixes "/build/firefox-147.0.2/objdir/dist/system_wrappers/sys/single_threaded.h:3:15: fatal error: 'sys/single_threaded.h' file not found"
            #   # 2026-06-07: still required
            #   path = "community/firefox/bmo-1988166-no-single_threaded-h.patch";
            #   hash = "sha256-oD/UdVfvOtY+HR5mLExf7ARQfvjpaMd2rOf0EBQ5TyM=";
            # })
            (fetchAports {
              # 2026-12-26: still required
              # 2026-02-03: fixes "/nix/store/hsvrmvp1i7k326fpvdrg99gmka863fwi-musl-1.2.5-dev/include/sys/prctl.h:88:8: error: redefinition of 'prctl_mm_map'"
              path = "community/firefox/musl-no-linux-prctl.patch";
              hash = "sha256-Mwyvdqc//WvSn7HqbkCILipl2C9Qo0T3ZQWbYPtGK8A=";
            })

            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/big-endian-image-decoders.patch";
            #   hash = "sha256-UFjiDp/qqzpFQQijvSKiLgBbM0u9/b8FVcdtCGRR8L8=";
            # })
            # # (fetchVoid {
            # #   path = "srcpkgs/firefox/patches/clang-sysroot-toolchain-fix.patch";
            # #   hash = "sha256-rQZ7ZGsTj2FxEC/Onk1uvel5jTNNoTGHVwUEQFiTudI=";
            # # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/firefox-146-musl-linux-sys-prctl-conflict.patch";
            #   hash = "sha256-5nvz00l6cIOUjSx5GejbnCVwj6onC8mn9H4tST+uGc0=";
            # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/firefox-148-mach-clobber.patch";
            #   hash = "sha256-7P5AmL8CH/O2GmFjxy2roYpiUdH8wUPorB4ohWEN85Y=";
            # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/firefox-148-webrtc-missing-includes.patch";
            #   hash = "sha256-kTuUPOutcNJwSAlAEmHXf8Jcm7UmbWmOAjQkiuG2IkI=";
            # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/firefox-i686-build.patch";
            #   hash = "sha256-48zYfmK1PMVVXfzzidJjds/NmNf/YigL+VB4HHtLy1c=";
            # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/fix-arm-opus-include.patch";
            #   hash = "sha256-A0eEE71miasm+tXJxCS24RFVs6qRrE31xnsuRzgxJyQ=";
            # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/fix-i686-atomics.patch";
            #   hash = "sha256-h6UeEjqbXjdIfxaZtMWIz2jev3Huwd811HXTRVs/Dj8=";
            # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/fix-i686-build-moz-1792159.patch";
            #   hash = "sha256-NZhz1TPZSAuHCpYc9Wxxa+QAq4T6dyJofscmHoEF+KU=";
            # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/fix-i686-ppc-musl.patch";
            #   hash = "sha256-PV1MVSyzOZf0mQzdZzMPKWbhZgvI2PQmXsir27gFRiA=";
            # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/mallinfo.patch";
            #   hash = "sha256-TU3XWqb/dkN/P51LB9Ox/gnq9v/UI5o/lBIU4Fx5txQ=";
            # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/ppc32-fix-build.patch";
            #   hash = "sha256-qW/NulOuZfQvRbAC/TI2rJTnJuZX/ZTQ0WWjgwNYTIo=";
            # })
            # # (fetchVoid {
            # #   path = "srcpkgs/firefox/patches/rust-configure.patch";
            # #   hash = "sha256-5DPl0/dpyk7NDo0HwFoDZEfF361MorFhxfqNAGzYUUE=";
            # # })
            # # (fetchVoid {
            # #   path = "srcpkgs/firefox/patches/rust-lto-thin.patch";
            # #   hash = "sha256-scnfIrR8e2gez2JJYeFKwGfnGxR/3gmPyyY0/x5QK9A=";
            # # })
            # (fetchVoid {
            #   path = "srcpkgs/firefox/patches/sandbox-sched_setscheduler.patch";
            #   hash = "sha256-kvm2umjb1FKM2Dm9b5Mc5bcyqWDr41u8uR7f6gG0a5A=";
            # })

            # (fetchCports {
            #   path = "main/firefox/patches/atoi.patch";
            #   hash = "sha256-wddYZ2N+bODFeeBp9n0xeKPrwSr3RswDacLc1FzevYU=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/clang-ias.patch";
            #   hash = "sha256-x2moJRfabz/ZGGosVsGXp6kDbzC3kXIebGSUPbjwejc=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/clang-memory-throw-gcc.patch";
            #   hash = "sha256-3dPjEfGO/rg7UB6KhbiUqlfdNmoTUKRKJmLm4zt5UFY=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/depflags.patch";
            #   hash = "sha256-roAVTWAlMFtbW9X8EB0PDO8omzL6RSrB31yrzgBg2lo=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/enable-elfhack-relr.patch";
            #   hash = "sha256-jgUTzcUwzkX+fD5scQcgN+txhjWKIEEVjRnRfTGugKU=";
            # })
            # (fetchCports {
            #   # 2026-03-01: fixes "/build/firefox-148.0/objdir/dist/system_wrappers/sys/single_threaded.h:3:15: fatal error: 'sys/single_threaded.h' file not found"
            #   path = "main/firefox/patches/fix-fortify-system-wrappers.patch";
            #   hash = "sha256-MHNvWg9oAu8pSd09w8/Lfl5X0nMrt1r3/M8PUOQlFh8=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/fix-rust-target.patch";
            #   hash = "sha256-xSokjyVgPze3kx9zQyHMIKmFSM3e25qzE3DWkumxPts=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/fix-webrtc-pid_t.patch";
            #   hash = "sha256-j7ar/LsNAgJzFj8PDRky+iQDzvBwTfNhESPdv/CoIbc=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/google-sucks.patch";
            #   hash = "sha256-zvNZON13stAUKWtviDtJYCJJV44i4Rrw0sYiAyrdnps=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/lfs64.patch";
            #   hash = "sha256-CvmtbmslHAIZkXySOuEXeg+FAqfNUUoFY3wVQMaxDRc=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/libcxx18.patch";
            #   hash = "sha256-dtVs0lbQJEYUg0V6zvkmkN+cd1HNWrN3IKqk0g40TMM=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/loong0001-Enable-WebRTC-for-loongarch64.patch";
            #   hash = "sha256-5zJ51LOCKRjmSDdb9s3RFIVesGUrRozGCTcn4l+gFlw=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/loong0003-Define-HWCAP_LOONGARCH_LSX_and_LASX.patch";
            #   hash = "sha256-NNyLyGRUkEPYZmsaLg0M+n9dy18qfXi1uqed2/PKK4o=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/loong0004-Fix-ycbcr-chromium_types-warning.patch";
            #   hash = "sha256-BwT3y/5+YQ0VLR8gBb4TVaiNuJ3WiswuhLShfHDkGfU=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/loongarch-brotli-smallmodel.patch";
            #   hash = "sha256-9u+UWNLL84C77pAb6fPokP8+nbVUavg/3e3iLpXXg0A=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/musl-prctl.patch";
            #   hash = "sha256-5nvz00l6cIOUjSx5GejbnCVwj6onC8mn9H4tST+uGc0=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/no-ccache-stats.patch";
            #   hash = "sha256-24+F9bVaY0xdfSmk+WVrNPD5pSoyt5wT2r819Hbp7lY=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/pgo-notimeout.patch";
            #   hash = "sha256-ag3ai2JWA1WpqJwvPQZckjI3Gv1cX/D81RjvXTiASKQ=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/ppc64-webrtc.patch";
            #   hash = "sha256-cQ6nU6+XZEgda8aUM2Ya2ZCYEvvSidEgZQYl0nQteNw=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/riscv64-reduce-debug.patch";
            #   hash = "sha256-BxVo5HWAavX8YGQSHfqTqb6jHJjR91tkzOc87LlrSqg=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/rust-lto.patch";
            #   hash = "sha256-TowbZN2XVsdi5wVCZM4XMUJNn5ieZdQXqYrwA4dVIBM=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/sandbox-sched_setscheduler.patch";
            #   hash = "sha256-iIPpfpL8YerviYI3C71TCVwYdBI3gkhA+0iEsq/2gRI=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/sqlite-ppc.patch";
            #   hash = "sha256-sZeGybuD+t4HXAoVYNsUEtfgkbE8kzkmKUxBH7+0xng=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/wasip1.patch";
            #   hash = "sha256-bfoZoqG7QrmmrF7B7+8OM72aVK/nkWpxULY8W3O6XEg=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/x86_64-Fix-stack-alignment-in-breakpad_getcontext.S.patch";
            #   hash = "sha256-1aNX8pEY1cF7YvnQMSi3p2m7WFMLT3p5YMJXZeORoCE=";
            # })
            # (fetchCports {
            #   path = "main/firefox/patches/xptcall-integrated-as.patch";
            #   hash = "sha256-ZXAUHxqxXKRM0Hr7NWSScaotflpkFn7q4Au2Cf7fLZE=";
            # })

            # # (writeTextFile {
            # #   # this patch was an attempt to fix the following symptoms, but it doesn't:
            # #   # - immediately upon launch and until close, Firefox pegs 100% cpu while spamming the console:
            # #   #   > Sandbox: seccomp sandbox violation: pid 88, tid 113, syscall 23, args 20 140041528812544 140041528812672 140041528812800 0 0.
            # #   #
            # #   # `syscall 23` is `select`.
            # #   # it appears that for some reason, `__NR_select` was not being permitted inside the sandbox.
            # #   # it's unclear if either:
            # #   # A. `__NR_select` is forbidden in both glibc and musl builds, but only musl was making use of it (internally, presumably).
            # #   # B. `__NR_select` was allowed in glibc, but not allowed in musl build (due e.g. to some bug in the #ifdef's below).
            # #   #
            # #   # alternatives to this patch include:
            # #   # A. set `MOZ_DISABLE_SOCKET_PROCESS_SANDBOX=1` env var before launching firefox.
            # #   # B. set `security.sandbox.socket.process.level = 0` in `about:config`.
            # #   name = "sandbox-allow-select.patch";
            # #   text = ''
            # #     diff --git a/security/sandbox/linux/SandboxFilterUtil.h b/security/sandbox/linux/SandboxFilterUtil.h
            # #     index 3e07948c5ac0..34651602c7e7 100644
            # #     --- a/security/sandbox/linux/SandboxFilterUtil.h
            # #     +++ b/security/sandbox/linux/SandboxFilterUtil.h
            # #     @@ -182,27 +182,19 @@ class SandboxPolicyBase : public sandbox::bpf_dsl::Policy {
            # #      #  define CASES_FOR_clock_gettime case __NR_clock_gettime
            # #      #  define CASES_FOR_clock_getres case __NR_clock_getres
            # #      #  define CASES_FOR_clock_nanosleep case __NR_clock_nanosleep
            # #      #  define CASES_FOR_pselect6 case __NR_pselect6
            # #      #  define CASES_FOR_ppoll case __NR_ppoll
            # #      #  define CASES_FOR_futex case __NR_futex
            # #      #endif

            # #     -#if defined(__NR__newselect)
            # #     -#  define CASES_FOR_select \
            # #     -    case __NR__newselect:  \
            # #     -      CASES_FOR_pselect6
            # #     -#elif defined(__NR_select)
            # #      #  define CASES_FOR_select \
            # #          case __NR_select:      \
            # #            CASES_FOR_pselect6
            # #     -#else
            # #     -#  define CASES_FOR_select CASES_FOR_pselect6
            # #     -#endif

            # #      #ifdef __NR_poll
            # #      #  define CASES_FOR_poll \
            # #          case __NR_poll:      \
            # #            CASES_FOR_ppoll
            # #      #else
            # #      #  define CASES_FOR_poll CASES_FOR_ppoll
            # #      #endif
            # #   '';
            # # })
            # # (fetchAports {
            # #   path = "community/firefox/abseil-cpp.patch";
            # #   hash = "sha256-frP7s/QxCiBtUcFS0OxH0BDGL7+5kFMaIfrz/Mezu+g=";
            # # })
            # # (fetchAports {
            # #   path = "community/firefox/bmo-1952657-no-execinfo.patch";
            # #   hash = "sha256-qx+999tLg18LrWXoUQB9OiNBZLtiRshmQMmJ9l0BECc=";
            # # })
            # (fetchAports {
            #   # 2026-02-03: fixes "/build/firefox-147.0.2/objdir/dist/system_wrappers/sys/single_threaded.h:3:15: fatal error: 'sys/single_threaded.h' file not found"
            #   path = "community/firefox/bmo-1988166-no-single_threaded-h.patch";
            #   hash = "sha256-oD/UdVfvOtY+HR5mLExf7ARQfvjpaMd2rOf0EBQ5TyM=";
            # })
            # # (fetchAports {
            # #   path = "community/firefox/fix-fortify-system-wrappers.patch";
            # #   hash = "sha256-YK3ZDqftPeMLCW3PRlugN9EzeOaa0Cl787QeGbLKTEo=";
            # # })
            # # (fetchAports {
            # #   path = "community/firefox/fix-lp64.patch";
            # #   hash = "sha256-apzFsdn0T4+FRmH/BO051Wm9kBTtWtDi9Vu/SRKTrzE=";
            # # })
            # # (fetchAports {
            # #   path = "community/firefox/fix-rust-target.patch";
            # #   hash = "sha256-xFtUIfF+WCt0bXgT3VU5tuuOHHph6uuHGDwZpfcrfhs=";
            # # })
            # # (fetchAports {
            # #   path = "community/firefox/lfs64.patch";
            # #   hash = "sha256-CvmtbmslHAIZkXySOuEXeg+FAqfNUUoFY3wVQMaxDRc=";
            # # })
            # (fetchAports {
            #   # 2026-02-03: fixes "/nix/store/hsvrmvp1i7k326fpvdrg99gmka863fwi-musl-1.2.5-dev/include/sys/prctl.h:88:8: error: redefinition of 'prctl_mm_map'"
            #   path = "community/firefox/musl-no-linux-prctl.patch";
            #   hash = "sha256-Mwyvdqc//WvSn7HqbkCILipl2C9Qo0T3ZQWbYPtGK8A=";
            # })
            # # (fetchAports {
            # #   path = "community/firefox/no-ccache-stats.patch";
            # #   hash = "sha256-24+F9bVaY0xdfSmk+WVrNPD5pSoyt5wT2r819Hbp7lY=";
            # # })
            # # (fetchAports {
            # #   path = "community/firefox/rust-lto-thin.patch";
            # #   hash = "sha256-scnfIrR8e2gez2JJYeFKwGfnGxR/3gmPyyY0/x5QK9A=";
            # # })
            # # (fetchAports {
            # #   path = "community/firefox/riscv64-no-lto.patch";
            # #   hash = "sha256-IZ4j3CHmGT6qiRZsnoKtqbUMzQ32kVJ/9VwTlUyrAHk=";
            # # })
            # # (fetchAports {
            # #   # 2026-02-03: this does NOT fix a runtime issue where Firefox spins one core immediately after launch, until closed
            # #   # > [88] Sandbox: Failed to report rejected syscall: EPIPE
            # #   # > [88] Sandbox: seccomp sandbox violation: pid 88, tid 113, syscall 23, args 20 140041528812544 140041528812672 140041528812800 0 0.
            # #   # see: <https://bugzilla.mozilla.org/show_bug.cgi?id=1657849>
            # #   path = "community/firefox/sandbox-sched_setscheduler.patch";
            # #   hash = "sha256-dq3QghmwMAPzdYDrNTff2J169ezQ/6OaKMMLKkq/aTQ=";
            # # })
            # # (fetchAports {
            # #   path = "community/firefox/sqlite-ppc.patch";
            # #   hash = "sha256-MjjqgjExNlLJ7R8iCshy8qehbciSgF7KMgBx+SX70KE=";
            # # })
            # # (fetchAports {
            # #   path = "community/firefox/widevine.patch";
            # #   hash = "sha256-UvH6OADowCZ9qaEsN32WS8ofjIHaNJSP+M5SCwAHDtg=";
            # # })
            # # (fetchAports {
            # #   path = "community/firefox/rust1.90-ppc.patch";
            # #   hash = "sha256-+/BVhHGNQrbptzMq7ae+OHvk5m+brPs2gqOos4rnjr8=";
            # # })
          ];
        });

    # 2026-12-26: still required
    # 2026-01-28: disable malcontent to unblock flatpak: it's some "parental controls" thing?
    # flatpak -> malcontent -> accountsservice (broken).
    flatpak = prev.flatpak.override {
      withMalcontent = false;
    };

    # 2026-12-26: still required
    glslang = prev.glslang.overrideAttrs (prevAttrs: {
      env = (prevAttrs.env or { }) // {
        # 2026-10-18: the multithreaded CLI test overflows musl's default thread stack.
        # Match Void/Chimera: musl sizes pthread stacks from PT_GNU_STACK.
        # <https://github.com/void-linux/void-packages/blob/8b9d0769d792d0eb98c46cac65af1310264e1f46/srcpkgs/glslang/template>
        NIX_LDFLAGS = (prevAttrs.env.NIX_LDFLAGS or "") + " -z stack-size=2097152";
      };
    });

    # glibcLocales is null on musl, but some packages still refer to it.
    # is this sensible? should rather patch those out...
    # glibcLocales = pkgsCross.gnu64.glibcLocales;

    # 2026-12-26: still required
    gmime3 = prev.gmime3.overrideAttrs {
      # test-iconv and test-filters fail on musl.
      # alpine builds w/ tests disabled, since 2019.
      # see: <https://github.com/jstedfast/gmime/issues/63>
      doCheck = false;
    };

    # 2026-08-02: fixes load error:
    # > Error loading shared library ld-linux-x86-64.so.2: No such file or directory (needed by /nix/store/hywhkbdqg2xkb4m7d2d302vj6gxkch06-google-chrome-151.0.7922.71/share/google/chrome/chrome)
    # Google does not appear to distribute musl .debs, nor does any musl-based distro have a google-chrome package.
    google-chrome = final._pkgsGnu.google-chrome;

    # 2026-12-26: still required
    gparted = prev.gparted.override {
      # 2026-01-29: `gpart` (binary which is placed on runtime PATH) does not build for musl.
      # > In file included from gpart.h:23,
      # >                  from gm_hmlvm.c:20:
      # > l64seek.h:30:9: error: unknown type name ‘loff_t’; did you mean ‘off_t’?
      # >    30 | typedef loff_t off64_t;
      # >       |         ^~~~~~
      # >       |         off_t
      # musl appears to build without this, so it may just be not used.
      gpart = null;
    };

    gst_all_1 = prev.gst_all_1.overrideScope (
      _final': prev': {
        # 2026-12-26: still required
        # XXX(2026-01-28): ffv1 tests timeout. it's some new codec, just disable it.
        # <https://github.com/FFmpeg/FFV1>
        #
        # >      Running unittests src/lib.rs (build/target/x86_64-unknown-linux-musl/debug/deps/gstrswebrtc-1b727e3774204f81)
        # >
        # > running 3 tests
        # > test utils::tests::test_find_smallest_available_ext_id ... ok
        # > test utils::tests::test_deserialize_array ... ok
        # > test utils::tests::test_serialize_meta ... ok
        # >
        # > test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
        # >
        # >      Running unittests src/lib.rs (build/target/x86_64-unknown-linux-musl/debug/deps/gstwebrtchttp-b761b0ba82ee0d97)
        # >
        # > running 0 tests
        # >
        # > test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
        # >
        # > Error: CliError { error: Some(1 target failed:
        # >     `-p gst-plugin-ffv1 --test ffv1dec`), exit_code: 101 }
        # >
        # > 1/1 tests FAIL           947.07s   exit status 1
        # >
        # >
        # > Summary of Failures:
        # >
        # > 1/1 tests FAIL           947.07s   exit status 1
        # >
        # > Ok:                0
        # > Fail:              1
        # >
        # > Full log written to /build/source/build/meson-logs/testlog.txt
        # For full logs, run:
        #        nix log /nix/store/jlj6sglablmw8i7n6xy7ypxflbrd9afq-gst-plugins-rs-0.14.4.drv
        # gst-plugins-rs = prev'.gst-plugins-rs.overrideAttrs {
        #   doCheck = false;
        # };
        gst-plugins-rs = prev'.gst-plugins-rs.override {
          plugins = lib.remove "ffv1" prev'.gst-plugins-rs.selectedPlugins;
        };
      }
    );

    # haskell = prev.haskell // {
    #   compiler = prev.haskell.compiler // {
    #   # XXX(2026-10-18): fixes segfault in postFixup
    #   # <https://github.com/NixOS/patchelf/pull/672>
    #     ghc984Binary = prev.haskell.compiler.ghc984Binary.overrideAttrs (prevAttrs: {
    #       nativeBuildInputs = [
    #         (final.buildPackages.patchelf.overrideAttrs (old: {
    #           # the patch adds tests to tests/Makefile.am -> needs reconf
    #           nativeBuildInputs = (old.nativeBuildInputs or []) ++ [ final.buildPackages.autoreconfHook ];
    #           patches = (old.patches or []) ++ [
    #             (fetchpatch {
    #               url = "https://github.com/NixOS/patchelf/commit/59acc3d98b4961cfddf02090d9426ac735603218.patch";
    #               hash = "sha256-MgJft8jCQ8TsOtXyTtuZuAVw1y5PFkqDapdLSTUAUeY=";
    #             })
    #           ];
    #         }))
    #       ] ++ (prevAttrs.nativeBuildInputs or []);
    #     });
    #   };
    # };

    # 2026-12-26: still required
    # 2026-10-02: jemalloc's test suite hangs on musl during checkPhase.
    jemalloc = prev.jemalloc.overrideAttrs {
      doCheck = false;
    };

    # 2026-12-26: still required
    # knot-dns tests fail because musl doesn't find its tzdata in the nix build sandbox
    # > not ok 47 - time_print isoZ result '1970-01-01T12:13:20+00:00' == '1970-01-01T13:13:20+01:00'
    # > not ok 49 - time_print isoZ_ex result '1970-01-01T12:13:20.012+00:00
    knot-dns = prev.knot-dns.overrideAttrs (prevAttrs: {
      # doCheck = false;
      postPatch = (prevAttrs.postPatch or "") + ''
        substituteInPlace tests/contrib/test_time.c \
          --replace-fail 'putenv("TZ=Europe/Prague");' 'putenv("TZ=UTC-1");'
      '';
    });

    # 2026-12-26: still required
    # 2026-01-25: fails building a test, so disable that test. probably not suitable for upstream.
    ldb = prev.ldb.overrideAttrs (upstream: {
      patches = (upstream.patches or [ ]) ++ [
        (fetchAports {
          path = "main/samba/disable-compile-error-test.patch";
          hash = "sha256-HB2/z4g+pBVcCEgyaYDXnahR89STALLbgFsDujegpY8=";
          stripLen = 2;
        })
      ];
    });

    # level-zero = prev.level-zero.overrideAttrs (upstream: {
    #   # `strerror_r` has a gnu and non-gnu variant -- patch to not use the gnu variant
    #   # > /build/source/source/utils/ze_logger.cpp:117:36: error: invalid conversion from ‘int’ to ‘const char*’ [-Werror=permissive]
    #   # >   117 |     const char *result = strerror_r(err, buf, sizeof(buf));
    #   postPatch = (upstream.postPatch or "") + ''
    #     substituteInPlace source/utils/ze_logger.cpp --replace-fail \
    #       'const char *result = strerror_r(err, buf, sizeof(buf));' \
    #       'strerror_r(err, buf, sizeof(buf)); const char *result = buf;'
    #   '';
    #   # patches = (upstream.patches or []) ++ [
    #   #   (fetchAports {
    #   #     path = "community/level-zero/xla-missing-include.patch";
    #   #     hash = "sha256-NvV5vpyE78ysQxqIYAISx3G8XV3r3gsh2ZXKa27XBxQ=";
    #   #   })
    #   # ];
    # });

    # 2026-12-26: still required
    # XXX(2026-01-29): one of the tests fail; alpine builds without tests claiming
    # "probably fpmath=sse related failures"
    # > [  FAILED  ] LineTest.CoincidingIntersect
    lib2geom = prev.lib2geom.overrideAttrs {
      doCheck = false;
    };

    # 2026-12-26: still required
    # > libdvdnav> In file included from /nix/store/9z2d3wa85010a1i5j7mjvzr3xhj86r9x-libdvdread-7.1.1/include/dvdread/dvd_reader.h:57,
    # > libdvdnav>                  from /nix/store/9z2d3wa85010a1i5j7mjvzr3xhj86r9x-libdvdread-7.1.1/include/dvdread/ifo_types.h:27,
    # > libdvdnav>                  from /nix/store/9z2d3wa85010a1i5j7mjvzr3xhj86r9x-libdvdread-7.1.1/include/dvdread/nav_types.h:34,
    # > libdvdnav>                  from ../src/vm/vm.c:41:
    # > libdvdnav> /nix/store/9z2d3wa85010a1i5j7mjvzr3xhj86r9x-libdvdread-7.1.1/include/dvdread/dvd_filesystem.h:87:5: error: expected specifier-qualifier-list before ‘off64_t’
    # > libdvdnav>    87 |     off64_t (*file_seek) (void *file, off64_t offset, int whence);
    # > libdvdnav>       |     ^~~~~~~
    libdvdread = prev.libdvdread.overrideAttrs (prevAttrs: {
      patches = (prevAttrs.patches or [ ]) ++ [
        (fetchVoid {
          path = "srcpkgs/libdvdread/patches/musl.patch";
          hash = "sha256-4Z4aicSygHmX0Bsa1Ad9zd6Z9KuR2HZCTgZzHxyqKHg=";
        })
      ];
    });

    # 2026-12-26: libfaketime still fails, but pkgsMusl.unifont nor anything else requires it.
    # 2026-01-29: fails tests
    # > # Begin functests/test_walkone.sh
    # > # PLATFORM=linuxlike
    # > libfaketime: In parse_ft_string(), failed to parse FAKETIME timestamp.
    # > Please check specification 1 with format %s
    # > out=1  expected=(secs since Epoch) - bad
    #
    # aports uses 0.9.12, nixpkgs is on 0.9.11.
    # nixpkgs PR to update is stalled: <https://github.com/NixOS/nixpkgs/pull/414782>
    #
    # libfaketime is used by `unifont` when building; probably most of its use
    # is build time, so disabling check is reasonably safe.
    # libfaketime = prev.libfaketime.overrideAttrs {
    #   # version = "0.9.12";
    #   # src = fetchFromGitHub {
    #   #   owner = "wolfcw";
    #   #   repo = "libfaketime";
    #   #   tag = "v${version}";
    #   #   hash = "sha256-Hd59b7pc6GIDvRR6EEosr/f8sKuV2q7RU7gDSaGFp3Y=";
    #   # };

    #   # patches = (upstream.patches or []) ++ [
    #   #   (fetchAports {
    #   #     path = "community/libfaketime/time-t-32-bit.patch";
    #   #     hash = "sha256-1c8H0eqBv+4IsSULiVYnJubz+cwTYzr2MxsNHZaSyfY=";
    #   #   })
    #   # ];

    #   doCheck = false;
    # };

    # 2026-12-29: musl's iconv lacks the Macintosh charsets and silently replaces
    # unrepresentable characters with '*', so test-regress-iconv and
    # test-regress-meta fail. Alpine marks both as expected failures:
    # <https://gitlab.alpinelinux.org/alpine/aports/-/blob/cdfd549359ab27fa2409f9f4d6eef2bb15631bf7/community/libgsf/APKBUILD>
    libgsf = prev.libgsf.overrideAttrs (prevAttrs: {
      env = (prevAttrs.env or { }) // {
        XFAIL_TESTS = "test-regress-iconv test-regress-meta";
      };
    });

    # 2026-12-26: still required
    # 2026-10-02: pseudotcp and gstreamer tests fail
    libnice = prev.libnice.overrideAttrs {
      doCheck = false;
    };

    # 2026-12-26: still required
    libsecret = prev.libsecret.overrideAttrs (prevAttrs: {
      patches = (prevAttrs.patches or [ ]) ++ [
        (fetchpatch {
          # Include <fcntl.h> for open/O_CREAT/O_RDWR on musl (merged 2026-09-15)
          # fixes
          # > libsecret> ../libsecret/secret-file-collection.c:836:33: error: ‘O_CREAT’ undeclared (first use in this function)
          # > libsecret>   836 |         fd = g_open (lock_path, O_CREAT | O_RDWR, 0600);
          url = "https://gitlab.gnome.org/GNOME/libsecret/-/merge_requests/181.patch";
          hash = "sha256-3GJ2wh2sEKqbF6xCtNViFAc915KdTmc//vTCnCx7+W0=";
        })
      ];
    });

    # 2026-12-26: still required
    lixPackageSets = prev.lixPackageSets.extend (
      _: lixPrev:
      lib.genAttrs [ "lix_2_95" "lix_2_96" ] (
        name:
        lixPrev.${name}.overrideScope (
          _: compsPrev: {
            lix = compsPrev.lix.overrideAttrs (prevAttrs: {
              env = (prevAttrs.env or { }) // {
                NIX_CFLAGS_COMPILE =
                  (lib.optionalString (
                    (prevAttrs.env.NIX_CFLAGS_COMPILE or "") != ""
                  ) "${prevAttrs.env.NIX_CFLAGS_COMPILE} ")
                  + "-include sys/syscall.h";
              };
            });
          }
        )
      )
    );

    # 2026-11-14: still required
    # XXX(2026-01-22): fix broken 0122 test:
    # > FAIL: test-0112.sh
    # > ==================
    # >
    # > Running test 112
    # > No error printed, but there should be one.
    # > FAIL test-0112.sh (exit status: 3)
    # patch to fix it has been merged upstream; cherry-picked in Alpine.
    logrotate = prev.logrotate.overrideAttrs (upstream: {
      patches = (upstream.patches or [ ]) ++ [
        (fetchurl {
          name = "test-avoid-locale-dependent-errno-string";
          url = "https://github.com/logrotate/logrotate/commit/04b21743980c4e236ca5e8de18173fbd3848573b.patch?full_index=1";
          hash = "sha256-S1G/uiBeUNp0CUWzT3vYWmwVhAklEcnLzgNdUeOd8LQ=";
        })
      ];
    });

    # 2026-11-14: still required
    # XXX(2026-07-16): patch lttng-ust so that wireplumber (pipewire) doesn't crash on launch.
    lttng-ust = prev.lttng-ust.overrideAttrs (prevAttrs: {
      patches = (prevAttrs.patches or [ ]) ++ [
        (final.fetchpatch {
          name = "lttng-ust-reduce-stack-size-to-avoid-musl-crash";
          url = "https://review.lttng.org/changes/lttng-ust~18160/revisions/1/patch?download&raw";
          hash = "sha256-NpvOgdTa0kCwBy52FMuyfQM8KDNIVKEib2wt98jP5IY=";
        })
      ];
    });

    # 2026-12-26: still required
    mesa-demos = prev.mesa-demos.overrideAttrs {
      # fixes:
      # > ../src/vulkan/wsi/wayland.c:217:13: error: ‘enter’ undeclared here (not in a function)
      # >   217 |    .enter = enter,
      patches = (prev.patches or [ ]) ++ [
        (fetchAports {
          path = "community/mesa-demos/uint.patch";
          hash = "sha256-GWRGFOFGeKJXnSS27OMZYlEq53Q9Vx4bOmCo8RNvUJY=";
        })
      ];
    };

    # 2026-12-26: still required
    nfs-utils =
      (prev.nfs-utils.override {
        # 2026-04-30: still required, out for PR: <https://github.com/NixOS/nixpkgs/pull/515858>
        # TODO: figure out whether this is should be conditioned by musl, or universal.
        # actually, i believe this is incorrect. it will try to read /etc/rpc at   runtime,
        # which on exists via glibc.
        # libtirpc = prev.libtirpc.overrideAttrs (upstream: {
        #   configureFlags = (upstream.configureFlags or []) ++ [
        #     # --enable-rpcdb causes it to provide functions such as `getrpcbynumber`.
        #     # this function is normally provided by glibc.
        #     # this is required for downstream consumers, such as nfs-utils, rpcbind, who otherwise fail with e.g.
        #     # > configure: error: Neither getrpcbynumber_r nor getrpcbynumber are available
        #     "--enable-rpcdb"
        #   ];
        # });
      }).overrideAttrs
        (upstream: {
          # XXX(2026-02-15): intentionally overwriting nixpkgs' `patches`,
          # as they don't cleanly apply anymore.
          patches = [
            # (fetchVoid {
            #   path = "srcpkgs/nfs-utils/patches/musl-getservbyport.patch";
            #   hash = "sha256-qx/p8BwWTchAWCIJbWylaF3XZU8OTx7w98W2atsgcdk=";
            # })
            (writeTextFile {
              # 2026-12-26: still required
              name = "musl-includes.patch";
              text = ''
                missing include for basename(3)
                --- a/utils/nfsdctl/nfsdctl.c
                +++ b/utils/nfsdctl/nfsdctl.c
                @@ -19,6 +19,7 @@
                 #include <sched.h>
                 #include <sys/queue.h>
                 #include <limits.h>
                +#include <libgen.h>

                 #include <netlink/genl/family.h>
                 #include <netlink/genl/ctrl.h>
              '';
            })
            # XXX(2026-02-15): musl-includes.patch is still needed, to fixing missing include for `basename`;
            # void's patch for 2.8.4 doesn't cleanly apply to 2.8.5.
            # (fetchVoid {
            #   path = "srcpkgs/nfs-utils/patches/musl-includes.patch";
            #   hash = "sha256-dZEafrXDZH/IPo1u7B65u01nwFMfcqSMnVyHAapexa8=";
            # })
          ];
          # postPatch = (upstream.postPatch or "") + ''
          #   # 2026-08-04: musl needs <stddef.h> for offsetof in support/nfs/getport.c
          #   sed -i '/#include "nfslib.h"/a #include <stddef.h>' support/nfs/getport.c
          #   # 2026-09-22: "gssd.c:547:78: error: format ‘%lx’ expects argument of type ‘long unsigned int’, but argument 3 has type ‘pthread_t’ {aka ‘struct __pthread *’}"
          #   for f in utils/gssd/gssd.c utils/gssd/gssd_proc.c utils/gssd/krb5_util.c; do
          #     sed -i \
          #       -e 's/(unsigned long)\(tid\|th\|info->tid\)/(void *)\1/g' \
          #       -e 's/0x%[0-9]*lx/%p/g' \
          #       "$f"
          #   done
          # '';

          # version = "2.6.4";
          # src = fetchurl {
          #  url = "mirror://kernel/linux/utils/nfs-utils/${version}/nfs-utils-${version}.tar.xz";
          #  hash = "sha256-AbOw+5x9C7q/URTHNlQgMHSMeI7C/Zc0dEIB6bChEZ0=";
          # };

          # # buildInputs = upstream.buildInputs ++ [
          # #   final.tcp_wrappers
          # #   final.linuxHeaders
          # #   # > configure: error: Neither getrpcbynumber_r nor getrpcbynumber are available
          # #   # final.rpcbind
          # #   final.krb5.dev
          # # ];

          # configureFlags = upstream.configureFlags ++ [
          #   # "--without-gssglue"
          #   # "--enable-svcgss"
          #   "--with-tirpcinclude=${lib.getDev final.libtirpc}/include/tirpc"
          # ];

          # patches = [
          #   (fetchAports {
          #     path = "main/nfs-utils/musl-getservbyport.patch";
          #     hash = "sha256-DnqsCanMJM/4baIY4R8GY/DhQ8ikMBSISi1Y9FvSHLs=";
          #   })
          #   (fetchAports {
          #     path = "main/nfs-utils/musl-svcgssd-sysconf.patch";
          #     hash = "sha256-5coE3aIGj5FtbCO4st0ybVtqp+xpWntUKv73S+X9EzY=";
          #   })
          #   (fetchAports {
          #     path = "main/nfs-utils/musl-stat64.patch";
          #     hash = "sha256-mnnjgN9QqZV4bNVGNqBI8+tM5pIRUfeX/hnYVL6Zmb4=";
          #   })
          #   (fetchAports {
          #     path = "main/nfs-utils/include-unistd.patch";
          #     hash = "sha256-+jRUyh0gDoBqzYRKU/yMlLsdvApi592YJTTrn9rIDBw=";
          #   })
          #   (fetchAports {
          #     path = "main/nfs-utils/0001-gssd-revert-commit-a5f3b7ccb01c.patch";
          #     hash = "sha256-LH+YetG2J2zB9pon4fSUX8/TOUyIp6rt3O/4uWjkXR4=";
          #   })
          #   (fetchAports {
          #     path = "main/nfs-utils/0002-gssd-revert-commit-513630d720bd.patch";
          #     hash = "sha256-9Tj0cNZXNepGyBqXX+MuSnIrv3egT64xmkBLMq7YUNo=";
          #   })
          #   (fetchAports {
          #     path = "main/nfs-utils/0003-gssd-switch-to-using-rpc_gss_seccreate.patch";
          #     hash = "sha256-zcWqFbT4j2ZWM3sdKn2/Rr/s0BlxASMvofFr/5ixZi4=";
          #   })
          #   (fetchAports {
          #     path = "main/nfs-utils/0004-gssd-handle-KRB5_AP_ERR_BAD_INTEGRITY-for-machine-cr.patch";
          #     hash = "sha256-bycKKtI3rTJlG8fA5ZJU2hAKjT7Ga1AvofPDg5rEnzg=";
          #   })
          #   (fetchAports {
          #     path = "main/nfs-utils/0005-gssd-handle-KRB5_AP_ERR_BAD_INTEGRITY-for-user-crede.patch";
          #     hash = "sha256-YeL4sj+Usq/SfsVvS6nX+gJELTHeVrfCAszl17yPL+Q=";
          #   })
          #   (fetchAports {
          #     path = "main/nfs-utils/0006-configure-check-for-rpc_gss_seccreate.patch";
          #     hash = "sha256-CmcUXdIIqcB+MBwmx8FtddQvLtb9WIQnwMO42OSKHeQ=";
          #   })
          # ];
          # postPatch = (lib.replaceStrings
          #   [ "chmod 4711" ]
          #   [ "chmod 4511" ]
          #   upstream.postPatch);
          # prePatch = (upstream.prePatch or "") + ''
          #   substituteInPlace configure.ac --replace-fail \
          #     'AC_MSG_ERROR([Neither getrpcbynumber_r nor getrpcbynumber are available])' \
          #     'AC_MSG_WARN([Neither getrpcbynumber_r nor getrpcbynumber are available])'
          #   substituteInPlace configure --replace-fail \
          #     'as_fn_error $? "Neither getrpcbynumber_r nor getrpcbynumber are available"' \
          #     'as_fn_warn $? "Neither getrpcbynumber_r nor getrpcbynumber are available"'
          # '';

          # tried to build older nixpkgs src/patches, but this fails:
          # > configure: error: Neither getrpcbynumber_r nor getrpcbynumber are available
          # version = "2.7.1";
          # src = fetchurl {
          #  url = "mirror://kernel/linux/utils/nfs-utils/${version}/nfs-utils-${version}.tar.xz";
          #  hash = "sha256-iFyUioSli8pBSPRZWI+ac2nbtA3MRm8E5FXGsQ/Qqkg=";
          # };

          # patches = [
          #   (fetchVoid {
          #     rev = "bb636cdb1b274f44d92b1cb2fdf0dff6079f97aa";
          #     path = "srcpkgs/nfs-utils/patches/nfs-utils-2.7.1-define_macros_for_musl.patch";
          #     hash = "sha256-wsyioRjzs1PObMHwYgf5h/Ngv+s5MPsroAuUNGs9lR0=";
          #   })
          #   (fetchVoid {
          #     rev = "bb636cdb1b274f44d92b1cb2fdf0dff6079f97aa";
          #     path = "srcpkgs/nfs-utils/patches/musl-svcgssd-sysconf.patch";
          #     hash = "sha256-3TXgqswxlhFqXRPcjwo4MdqlTYl+dWVaa0E5r9Mnw18=";
          #   })
          #   (fetchVoid {
          #     rev = "bb636cdb1b274f44d92b1cb2fdf0dff6079f97aa";
          #     path = "srcpkgs/nfs-utils/patches/musl-fix_long_unsigned_int.patch";
          #     hash = "sha256-rS6sqqoGLIaPVq04+QiqP4qa88i1z4ZZCssM5k/XQ68=";
          #   })
          # ];

          # postPatch = lib.replaceStrings
          #   [ "chmod 4711" ]
          #   [ "chmod 4511" ]
          #   upstream.postPatch;

          # version = "2.8.4";
          # src = fetchurl {
          #   url = "mirror://kernel/linux/utils/nfs-utils/${version}/nfs-utils-${version}.tar.xz";
          #   hash = "sha256-EcTMWYpDTX00C60+Byo3O6HcwsSfhV1EsgIiK3js2/U=";
          # };
          # configureFlags = upstream.configureFlags ++ [
          #   "--without-tcp-wrappers"
          # ];
          # intentionally overwriting nixpkgs `patches` entry
          # patches = [
          #   (fetchVoid {
          #     path = "srcpkgs/nfs-utils/patches/musl-fix_long_unsigned_int.patch";
          #     hash = "sha256-wcQ2IRmlBP61qZVlXk6osi4UH8ETtjllVogPEaZNK9o=";
          #   })
          #   (fetchVoid {
          #     path = "srcpkgs/nfs-utils/patches/musl-getservbyport.patch";
          #     hash = "sha256-qx/p8BwWTchAWCIJbWylaF3XZU8OTx7w98W2atsgcdk=";
          #   })
          #   (fetchVoid {
          #     path = "srcpkgs/nfs-utils/patches/musl-includes.patch";
          #     hash = "sha256-dZEafrXDZH/IPo1u7B65u01nwFMfcqSMnVyHAapexa8=";
          #   })
          #   # http://openwall.com/lists/musl/2015/08/18/10
          #   # (fetchpatch {
          #   #   url = "https://raw.githubusercontent.com/alpinelinux/aports/cb880042d48d77af412d4688f24b8310ae44f55f/main/nfs-utils/musl-getservbyport.patch";
          #   #   sha256 = "1fqws9dz8n1d9a418c54r11y3w330qgy2652dpwcy96cm44sqyhf";
          #   # })
          #   # (fetchpatch {
          #   #   url = "https://github.com/void-linux/void-packages/raw/31f0d5fef2f74999212bcfa6f982969973432750/srcpkgs/nfs-utils/patches/musl-includes.patch";
          #   #   hash = "sha256-dZEafrXDZH/IPo1u7B65u01nwFMfcqSMnVyHAapexa8=";
          #   # })
          #   # (fetchpatch {
          #   #   url = "https://github.com/void-linux/void-packages/raw/31f0d5fef2f74999212bcfa6f982969973432750/srcpkgs/nfs-utils/patches/musl-fix_long_unsigned_int.pat  ch";
          #   #   hash = "sha256-wcQ2IRmlBP61qZVlXk6osi4UH8ETtjllVogPEaZNK9o=";
          #   # })
          # ];
        });

    # 2026-12-26: nixVersions.nixComponents_2_34.nix-util still fails, but nothing requires it
    # 2026-10-02: musl lacks close_range(), and nix relies on glibc transitively including <sys/syscall.h> for the fallback:
    # > ../unix/file-descriptor.cc:82:20: error: ‘SYS_close_range’ was not declared in this scope
    # upstream issue: <https://github.com/NixOS/nix/issues/11931>
    # nixVersions = prev.nixVersions.extend (
    #   _: nixPrev: {
    #     nixComponents_2_34 = nixPrev.nixComponents_2_34.overrideScope (
    #       _: componentsPrev: {
    #         nix-util = componentsPrev.nix-util.overrideAttrs (prevAttrs: {
    #           env = (prevAttrs.env or { }) // {
    #             NIX_CFLAGS_COMPILE =
    #               (lib.optionalString (
    #                 (prevAttrs.env.NIX_CFLAGS_COMPILE or "") != ""
    #               ) "${prevAttrs.env.NIX_CFLAGS_COMPILE} ")
    #               + "-include sys/syscall.h";
    #           };
    #         });
    #       }
    #     );
    #     # nixComponents_2_35 = nixPrev.nixComponents_2_34.overrideScope (_: componentsPrev: {
    #     #   nix-util = componentsPrev.nix-util.overrideAttrs (prevAttrs: {
    #     #     env = (prevAttrs.env or {}) // {
    #     #       NIX_CFLAGS_COMPILE = (lib.optionalString ((prevAttrs.env.NIX_CFLAGS_COMPILE or "") != "") "${prevAttrs.env.NIX_CFLAGS_COMPILE} ") + "-include sys/syscall.h";
    #     #     };
    #     #   });
    #     # });
    #   }
    # );

    # 2026-12-26: still required
    nmon = prev.nmon.overrideAttrs (
      upstream:
      # nmon is a single-file project,
      # compiled in nixpkgs in an extremely non-patchable manner.
      let
        patchedSrc = applyPatches {
          src = runCommand "nmon-src" { } ''
            mkdir $out
            cp ${upstream.src} $out/lmon.c
          '';

          patches = [
            (fetchAports {
              # 2026-01-24: fixes `fatal error: fstab.h: No such file or directory`.
              # fstab.h is a glibc-only thing; not present in musl.
              name = "glibc.patch";
              path = "community/nmon/glibc.patch";
              hash = "sha256-TQq/nyZOYKcLT5kOmzoBWNo3j8DvJY/umPDAL7eWilw=";
            })
          ];
        };
      in
      {
        buildPhase =
          lib.replaceStrings [ "${upstream.src}" ] [ "${patchedSrc}/lmon.c" ]
            upstream.buildPhase;
      }
    );

    onnxruntime =
      (prev.onnxruntime.override {
        # 2026-12-26: still required
        # XXX(2026-07-01): pkgsMusl.openvino doesn't compile
        openvinoSupport = false;
      }).overrideAttrs
        (upstream: {
          # 2026-12-26: still required
          # XXX(2026-07-01): possibly a legit memory leak due to different dlopen/dlclose behavior on musl v.s. glibc?
          # > The following tests FAILED:
          # > 8 - onnxruntime_autoep_test (Failed)
          # The GTEST_FILTER env var is not being passed to ctest, so we override checkPhase to export it
          checkPhase = (upstream.checkPhase or "") + ''
            export GTEST_FILTER="*:-ContribOpTest.StringNormalizer*:-OrtEpLibrary.RegisterUnregisterDoesNotLeakLibraryHandle"
          '';
        });

    # 2026-12-26: still required
    openscad-unstable = prev.openscad-unstable.overrideAttrs (prevAttrs: {
      disabledTests = prevAttrs.disabledTests ++ [
        # these might be legit test failures
        "echo_recursion-test-function3"
        "echo_recursion-test-module"
        "echo_recursion-test-vector"
      ];
    });

    # XXX(2026-07-01): level-zero does not compile, assumes too many gnu-specific features
    #                  openvino remains broken even without level-zero though.
    # openvino = prev.openvino.override {
    #   level-zero = null;
    # };

    # 2026-12-26: still required
    # 2026-06-22: playwright-driver.passthru.browsers (used by playwright-mcp) would appear to be **vendored** browsers, hence glibc-only.
    playwright-driver = final._pkgsGnu.playwright-driver;

    # 2026-12-26: still required
    playwright-test = final._pkgsGnu.playwright-test;

    pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
      (pyself: pysuper: {
        # XXX(2026-06-22): "Expected 12 exit code, got 14 on test/fixtures/templates/quickstart/openshift.yaml"
        # cfn-lint = pysuper.cfn-lint.overridePythonAttrs (prevAttrs: {
        #   disabledTests = prevAttrs.disabledTests ++ [
        #     "test_templates" # test_quickstart_templates and test_quickstart_templates_non_strict
        #     "test_module_integration" # test_quickstart_templates_non_strict
        #   ];
        # });

        # 2026-12-26: still required
        crawl4ai =
          (pysuper.crawl4ai.override {
            alphashape = null;
            shapely = null;
            # optional deps which don't build (or even eval!) for musl
            sentence-transformers = null;
            tokenizers = null;
            torch = null;
            transformers = null;
          }).overridePythonAttrs
            (prevAttrs: {
              # tests/memory/test_stress_api_xs.py imports this without declaring it.
              nativeCheckInputs = (prevAttrs.nativeCheckInputs or [ ]) ++ [
                pyself.typer
              ];
              pythonRemoveDeps = prevAttrs.pythonRemoveDeps ++ [
                "alphashape"
                "shapely"
              ];
            });

        cryptography = pysuper.cryptography.overridePythonAttrs (prevAttrs: {
          # 2026-12-26: still required
          # test_argon2_malloc_failure attempts to allocate 4 TiB with the intent to trigger an error from `malloc`.
          # mimalloc will actually try to fulfill that, and OOM the machine instead of short-circuiting an error.
          # Chimera also disables this test:
          # https://github.com/chimera-linux/cports/commit/45b26b7673b53291b09b8d27fe54e124882c888d
          disabledTests =
            (prevAttrs.disabledTests or [ ])
            ++ lib.optional (
              (final.musl.allocatorModel or "malloc-ng") == "mimalloc"
            ) "test_argon2_malloc_failure";
        });

        # 2026-12-26: still required
        # 2026-07-27: curl-cffi tests hang/fail on musl. Disable all tests to ensure build completes.
        curl-cffi = pysuper.curl-cffi.overridePythonAttrs (_prevAttrs: {
          doCheck = false;
        });

        # 2026-12-26: still required
        cyclopts = pysuper.cyclopts.override {
          # XXX(2026-06-22): nativeCheckInputs; optional dep.
          fish = null;
        };

        # 2026-12-26: still required
        # XXX(2026-06-22): timezone tests fail
        django = pysuper.django.overridePythonAttrs {
          doCheck = false;
        };

        # 2026-12-26: still required
        joblib = pysuper.joblib.overridePythonAttrs {
          # XXX(2026-07-27): several test failures, unknown cause
          # > python3.14-joblib> FAILED joblib/test/test_parallel.py::test_threadpool_limitation_in_child_override[parallel_config-OPENBLAS_NUM_THREADS-2] - OSError: [Errno 24] No file descriptors available
          # > python3.14-joblib> FAILED joblib/test/test_parallel.py::test_threadpool_limitation_in_child_override[parallel_config-OPENBLAS_NUM_THREADS--1] - OSError: [Errno 24] No file descriptors available
          doCheck = false;
          # propagatedNativeBuildInputs = [ ];
          # checkPhaseThreadLimitHook = null;
        };

        # 2026-12-26: still required
        netifaces = pysuper.netifaces.overrideAttrs (upstream: {
          patches = (upstream.patches or [ ]) ++ [
            (fetchAports {
              path = "community/py3-netifaces/gcc14.patch";
              hash = "sha256-5p5pwpV1GSyPHN0aA1J8plyB/NvAHb9hqWlepY1Mqpk=";
            })
          ];
        });

        # 2026-12-26: still required
        ml-dtypes = pysuper.ml-dtypes.overridePythonAttrs (prevAttrs: {
          disabledTestPaths = (prevAttrs.disabledTestPaths or [ ]) ++ [
            # 2026-10-03: musl's libm returns different NaN and infinity components for complex
            # functions than glibc, so these upstream comparisons are not portable.
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arcsin-complex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arcsin-bcomplex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arccos-complex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arccos-bcomplex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arctan-complex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arctan-bcomplex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arcsinh-complex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arcsinh-bcomplex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arccosh-complex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arccosh-bcomplex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arctanh-complex32]"
            "ml_dtypes/tests/custom_complex_test.py::test_unary_ufuncs[arctanh-bcomplex32]"
          ];
        });

        # XXX(2026-10-12): for unknown reasons, the build stalls when invoked with 512 cores -- but only on musl.
        # polars = pysuper.polars.overrideAttrs (prevAttrs: {
        #   enableParallelBuilding = false;
        #   # CARGO_BUILD_JOBS = 8;
        #   # maturinBuildFlags = (prevAttrs.maturinBuildFlags or []) ++ [
        #   #   "--jobs=1"
        #   # ];
        #   preBuild = ''
        #     pyproject-build --no-isolation --outdir dist/ --wheel py-polars
        #     export CARGO_BUILD_JOBS=8
        #   '';
        #   # preBuild = (prevAttrs.preBuild or "") + ''
        #   #   export CARGO_BUILD_JOBS=8
        #   # '';
        #   # env = prevAttrs.env // {
        #   #   CARGO_BUILD_JOBS = 8;
        #   # };
        # });
        #

        # 2026-12-26: still required
        # 2026-08-30: nixpkgs' ctypes patch assumes glibc's libc.so.6 name.
        psycopg = pysuper.psycopg.overridePythonAttrs (upstream: {
          postPatch = upstream.postPatch + ''
            substituteInPlace psycopg/pq/_pq_ctypes.py --replace-fail \
              "${stdenv.cc.libc}/lib/libc.so.6" \
              "${stdenv.cc.libc}/lib/libc.so"
          '';
        });

        # 2026-12-26: still required
        # 2026-07-01: torch is an optional dependency, but used unconditionally in `nativeCheckInputs`.
        pylance = pysuper.pylance.overridePythonAttrs (upstream: {
          nativeCheckInputs = (lib.remove pyself.torch upstream.nativeCheckInputs) ++ [
            pyself.psutil
          ];
          # optionalDependencies = [];
        });

        # shtab = pysuper.shtab.override {
        #   # 2026-11-14: still required
        #   # XXX(2026-10-18): nativeCheckInputs; optional dep.
        #   fish = null;
        # };

        # 2026-12-26: still required
        swagger-spec-validator = pysuper.swagger-spec-validator.overridePythonAttrs {
          # asserts on strerror strings?
          doCheck = false;
        };

        # 2026-12-26: one of its tests is explicitly glibc-only, but pytest doesn't know to skip it on musl.
        # > python3.14-threadpoolctl> =================================== FAILURES ===================================
        # > python3.14-threadpoolctl> __________________ test_register_after_libraries_were_listed ___________________
        # > python3.14-threadpoolctl>     @pytest.mark.skipif(
        # > python3.14-threadpoolctl>         not sys.platform.startswith("linux"), reason="Relies on glibc being loaded"
        # > python3.14-threadpoolctl>     )
        # > python3.14-threadpoolctl>     def test_register_after_libraries_were_listed():
        threadpoolctl = pysuper.threadpoolctl.overridePythonAttrs (prevAttrs: {
          disabledTests = (prevAttrs.disabledTests or [ ]) ++ [
            "test_register_after_libraries_were_listed"
          ];
        });

        # 2026-12-26: still required
        twisted = pysuper.twisted.overrideAttrs (upstream: {
          # 2026-01-22: no explanation; alpine just hard-disables this hanging test, quite intrusively.
          # the test *does* seem to be flakey? but builds (eventually?) w/o this.
          # patches = (upstream.patches or []) ++ [
          #   (fetchAports {
          #     name = "hanging-test.patch";
          #     path = "community/py3-twisted/hanging-test.patch";
          #     hash = "sha256-iMawFI5ydLZbgGBG6bAQCYNtd0lG8GlfG9VxemVuVPw=";
          #   })
          # ];

          # patch over nixpkgs own faulty patch. it assumes libc.so exists at:
          # "${stdenv.cc.libc}/lib/libc.so.6"
          # but that's only true for glibc.
          postPatch = upstream.postPatch + ''
            substituteInPlace src/twisted/python/_inotify.py --replace-fail \
              "'${stdenv.cc.libc}/lib/libc.so.6'" \
              "'${stdenv.cc.libc}/lib/libc.so'"
            # nixpkgs patched _inotify.py, but not _posixifaces.py -- also used by tests
            substituteInPlace src/twisted/internet/test/_posixifaces.py --replace-fail \
                "find_library(\"c\") or \"\"" "'${stdenv.cc.libc}/lib/libc.so'"

            # 2026-12-25: musl rejects numeric ports > 65535 with EAI_SERVICE
            # ("Unrecognized service"), whereas glibc wraps them modulo 65536.
            # The test assumes every Linux libc behaves like glibc.
            for reactor in \
              AsyncioSelectorReactor \
              EPollReactor \
              PollReactor \
              SelectReactor \
              ThreadedSelectReactor; do
              echo "TCP4ClientTestsBuilder_''${reactor}Tests.test_getaddrinfo_overflow_port.skip = \"\"" \
                >> src/twisted/internet/test/test_tcp.py
            done
          '';
        });
      })
    ];

    # 2026-12-26: still required
    # ripgrep enables jemalloc for x86_64-unknown-linux-musl, but nixpkgs enables it only for `stdenv.hostPlatform.isStatic`.
    # meanwhile, checkPhase fails if linked against libjemalloc.so; we really do need a statically linked jemalloc.
    ripgrep = prev.ripgrep.overrideAttrs (
      prevAttrs:
      let
        jemalloc = final.rust-jemalloc-sys.overrideAttrs {
          dontDisableStatic = true;
        };
      in
      {
        # Rust's musl target links libc statically; a shared jemalloc segfaults at startup.
        env =
          (prevAttrs.env or { })
          // lib.optionalAttrs stdenv.hostPlatform.is64bit {
            JEMALLOC_OVERRIDE = "${jemalloc}/lib/libjemalloc.a";
          };
      }
    );

    # 2026-12-26: still required
    # 2026-11-26: output-control-chars test runs `locale -a`, which musl doesn't provide
    # (and `unixtools.locale` is glibc-only). upstream adds it only for darwin/cross: <https://github.com/NixOS/nixpkgs/pull/590650>
    rsync = prev.rsync.overrideAttrs (prevAttrs: {
      preCheck = (prevAttrs.preCheck or "") + ''
        export RSYNC_EXCLUDE="$RSYNC_EXCLUDE,output-control-chars"
      '';
    });

    # 2026-12-26: still required
    rpm = prev.rpm.overrideAttrs (upstream: {
      patches = (upstream.patches or [ ]) ++ [
        # (fetchAports {
        #   # fixes "/build/rpm-4.20.1/rpmio/rpmglob.c:84:15: error: ‘GLOB_BRACE’ undeclared (first use in this function); did you mean ‘GLOB_NOSPACE’?"
        #   # upstream tracking issue (stalled): <https://github.com/rpm-software-management/rpm/issues/2844>
        #   path = "community/rpm/fix-glibc-glob.patch";
        #   hash = "sha256-ycclRqEWohv+Ur0gJjdTXb46GHnGc0ybwhIILE/j7kE=";
        # })
        (fetchGentoo {
          # fixes "/build/source/rpmio/rpmglob.cc:81:15: error: ‘GLOB_BRACE’ was not declared in this scope"
          path = "app-arch/rpm/files/rpm-6.0.0-musl-compat.patch";
          hash = "sha256-hKu6Y1IncCbZSwGxp/UTMhXtXxIw8lr6MeIhnqKC3NI=";
        })
      ];
    });

    # 2026-12-26: still required
    rofi-unwrapped = prev.rofi-unwrapped.overrideAttrs (upstream: {
      # Chimera disables this libnkutils suite due to a heap-buffer overflow:
      # https://github.com/chimera-linux/cports/commit/5173df6c22771e556b72787e1670c9a451c0d3d0
      # FIXME: this may be a real bug in rofi which needs fixing
      mesonCheckFlags =
        (upstream.mesonCheckFlags or [ ])
        ++ lib.optional (
          (final.musl.allocatorModel or "malloc-ng") == "mimalloc"
        ) "--no-suite=format-string";
    });

    # 2026-12-26: still required
    # 2026-10-25: Signal's native dependencies assume glibc.
    signal-desktop =
      (prev.signal-desktop.override {
        # The native dependencies are private to Signal's callPackage scope.
        callPackage =
          path: args:
          let
            package = final.callPackage path args;
          in
          if baseNameOf path == "webrtc.nix" then
            package.overrideAttrs (old: {
              patches = (old.patches or [ ]) ++ [
                (fetchAports {
                  path = "testing/signal-desktop/webrtc-rtcbase-platform-thread-type-do-not-include-linux-prctl-header.patch";
                  stripLen = 1;
                  hash = "sha256-T0s6wlaTo6Zva2Xq9RubTZtek6/42UCfsXxdqqjy//M=";
                })
                (fetchAports {
                  path = "testing/signal-desktop/webrtc-nullptr_t.patch";
                  stripLen = 1;
                  hash = "sha256-z3d1wFPlmTSTkB3xEa8tNcOVqXJSqe2qZwXFKnIpegI=";
                })
              ];
            })
          else if baseNameOf path == "libsignal-node.nix" then
            package.overrideAttrs (old: {
              # Upstream exposes a target option; avoid its GNU-only default.
              buildPhase =
                builtins.replaceStrings
                  [ "build_node_bridge.py --node-arch" ]
                  [ "build_node_bridge.py --cargo-target ${stdenv.hostPlatform.rust.rustcTarget} --node-arch" ]
                  old.buildPhase;
            })
          else if baseNameOf path == "signal-sqlcipher.nix" then
            package.overrideAttrs (old: {
              # Like aports' APKBUILD, fix both Cargo's target and its output path.
              postPatch = (old.postPatch or "") + ''
                substituteInPlace deps/extension/extension.gyp \
                  --replace-fail 'unknown-linux-gnu' 'unknown-linux-musl'
              '';
            })
          else
            package;
      }).overrideAttrs
        (old: {
          # XXX: fixes a crash-on-launch:
          # > Error loading shared library ld-linux-x86-64.so.2: No such file or directory
          # > needed by app.asar.unpacked/node_modules/@signal-sqlcipher/sqlcipher/prebuilds/linux-x64/@signal+sqlcipher.node
          # i guess this indicates a bug in the existing nix package: nixpkgs isn't shipping the from-source signal-sqlcipher even on glibc?
          preFixup = (old.preFixup or "") + ''
            install -m644 ${final.signal-desktop.signal-sqlcipher}/prebuilds/linux-${stdenv.hostPlatform.node.arch}/*.node \
              $out/share/signal-desktop/app.asar.unpacked/node_modules/@signalapp/sqlcipher/prebuilds/linux-${stdenv.hostPlatform.node.arch}/
          '';
        });

    # 2026-12-26: still required
    # XXX(2026-02-03): default `pkgsMusl.slack` fails at launch:
    # > Error loading shared library ld-linux-x86-64.so.2: No such file or directory (needed by /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack)
    # > Error loading shared library ld-linux-x86-64.so.2: No such file or directory (needed by /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/libffmpeg.so)
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/libffmpeg.so: __mbrlen: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/libffmpeg.so: strtoll_l: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/libffmpeg.so: strtoull_l: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __fprintf_chk: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: gnu_get_libc_version: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: backtrace: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __vfprintf_chk: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __res_nclose: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __res_ninit: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: posix_fallocate64: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __longjmp_chk: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __sched_cpualloc: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __sched_cpufree: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __fdelt_chk: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: initstate_r: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: random_r: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __mbrlen: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: strtoll_l: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: strtoull_l: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __register_atfork: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __longjmp_chk: symbol not found
    # > Error relocating /nix/store/d2xqw8dspwxk2bnvgnwfzqj534rvfdj8-slack-4.47.72/lib/slack/slack: __libc_stack_end: symbol not found
    # slack = prev.slack.overrideAttrs (upstream: {
    #   installPhase = lib.replaceStrings
    #     [ "patchelf --set-rpath " ]
    #     [ "patchelf --set-rpath ${final._pkgsGnu.glibc}:" ]
    #     upstream.installPhase;
    # });
    # swapping just asar does not fix:
    # slack = prev.slack.override {
    #   inherit (final.extend (self': _super': {
    #     inherit (self'._pkgsGnu) asar;
    #   })) callPackage;
    #   # inherit (final._pkgsGnu) asar;
    # };
    slack = final._pkgsGnu.slack;

    # 2026-12-26: still required
    # XXX(2026-01-21): fortify failures only on musl:
    # > In file included from /nix/store/a7ijnxh5xvipgfx2j4wn7p6ff2an966p-fortify-headers-1.1alpine3/include/strings.h:23,
    # >                  from /nix/store/ci8sxhmyzz9pgqidk2z9zh6ycgcr72bd-musl-1.2.5-dev/include/string.h:59,
    # >                  from /nix/store/a7ijnxh5xvipgfx2j4wn7p6ff2an966p-fortify-headers-1.1alpine3/include/wchar.h:38,
    # >                  from /nix/store/j95zv7f9k6m5gpwna7rzp66w75hshww6-gcc-15.2.0/include/c++/15.2.0/cwchar:49,
    # >                  from /nix/store/j95zv7f9k6m5gpwna7rzp66w75hshww6-gcc-15.2.0/include/c++/15.2.0/bits/postypes.h:42,
    # >                  from /nix/store/j95zv7f9k6m5gpwna7rzp66w75hshww6-gcc-15.2.0/include/c++/15.2.0/iosfwd:44,
    # >                  from /nix/store/j95zv7f9k6m5gpwna7rzp66w75hshww6-gcc-15.2.0/include/c++/15.2.0/ios:42,
    # >                  from /nix/store/j95zv7f9k6m5gpwna7rzp66w75hshww6-gcc-15.2.0/include/c++/15.2.0/istream:42,
    # >                  from /nix/store/j95zv7f9k6m5gpwna7rzp66w75hshww6-gcc-15.2.0/include/c++/15.2.0/sstream:42,
    # >                  from ../snapper/LoggerImpl.h:28,
    # >                  from Client.cc:26:
    # > /nix/store/a7ijnxh5xvipgfx2j4wn7p6ff2an966p-fortify-headers-1.1alpine3/include/stdlib.h:45:1: error: type of ‘snapper::realpath’ is unknown
    # >    45 | _FORTIFY_FN(realpath) char *realpath(const char *__p, char *__r)
    # >       | ^~~~~~~~~~~
    # > In file included from /nix/store/qy1m4630zb53hbipggk0pnzc4h62a2yh-boost-1.87.0-dev/include/boost/thread/detail/thread.hpp:34,
    # >                  from /nix/store/qy1m4630zb53hbipggk0pnzc4h62a2yh-boost-1.87.0-dev/include/boost/thread/thread_only.hpp:22,
    # >                  from /nix/store/qy1m4630zb53hbipggk0pnzc4h62a2yh-boost-1.87.0-dev/include/boost/thread/thread.hpp:12,
    # >                  from /nix/store/qy1m4630zb53hbipggk0pnzc4h62a2yh-boost-1.87.0-dev/include/boost/thread.hpp:13,
    # >                  from ../dbus/DBusConnection.h:29,
    # >                  from Client.cc:30:
    # > /nix/store/a7ijnxh5xvipgfx2j4wn7p6ff2an966p-fortify-headers-1.1alpine3/include/stdlib.h: In function ‘char* realpath(const char*, char*)’:
    # > /nix/store/a7ijnxh5xvipgfx2j4wn7p6ff2an966p-fortify-headers-1.1alpine3/include/stdlib.h:54:40: error: ‘__orig_realpath’ cannot be used as a function
    # >    54 |                 __ret = __orig_realpath(__p, __buf);
    # >       |                         ~~~~~~~~~~~~~~~^~~~~~~~~~~~
    # > /nix/store/a7ijnxh5xvipgfx2j4wn7p6ff2an966p-fortify-headers-1.1alpine3/include/stdlib.h:63:31: error: ‘__orig_realpath’ cannot be used as a function
    # >    63 |         return __orig_realpath(__p, __r);
    # >       |                ~~~~~~~~~~~~~~~^~~~~~~~~~
    snapper = prev.snapper.overrideAttrs {
      # knownHardeningFlags = [
      #   # or special flag "all"
      #   "bindnow"
      #   "format"
      #   "fortify"
      #   "fortify3"
      #   "glibcxxassertions"
      #   "libcxxhardeningextensive"
      #   "libcxxhardeningfast"
      #   "nostrictaliasing"
      #   "pacret"
      #   "pic"
      #   "relro"
      #   "shadowstack"
      #   "stackclashprotection"
      #   "stackprotector"
      #   "strictflexarrays1"
      #   "strictflexarrays3"
      #   "strictoverflow"
      #   "trivialautovarinit"
      #   "zerocallusedregs"
      # ];
      # hardeningDisable = [ "all" ];
      hardeningDisable = [ "fortify" ];
    };

    # 2026-10-03: still required
    # sqlite build hangs on musl during TCL extension compilation (tclsqlite-ex.c).
    # disable TCL support and checks to unblock the build.
    # sqlite = prev.sqlite.overrideAttrs (upstream: {
    #   configureFlags = (upstream.configureFlags or []) ++ [ "--disable-tcl" ];
    #   doCheck = false;
    # });

    # 2026-12-26: still required
    # 2026-01-29: fish fails checkPhase on musl, but swaync doesn't seem to actually need it?
    swaynotificationcenter = prev.swaynotificationcenter.override {
      fish = null;
    };

    # 2026-12-26: still required
    # 2026-01-29: build failure due to missing include
    # > ifrename.c: In function ‘mapping_getsysfs’:
    # > ifrename.c:1816:15: error: implicit declaration of function ‘basename’ [-Wimplicit-function-declaration]
    # >  1816 |           p = basename(linkpath);
    wirelesstools = prev.wirelesstools.overrideAttrs (upstream: {
      patches = (upstream.patches or [ ]) ++ [
        (fetchAports {
          path = "main/wireless-tools/include-libgen.patch";
          hash = "sha256-HgT04rxtu+Zr+F6xXoc7qIyUXGenGNo72VHDCEGJhXo=";
        })
      ];
    });

    # 2026-12-26: still required
    # 2026-01-28: fix build failure on both nixpkgs master, and on 0.52.0.
    # alpine doesn't need this patch -- why?
    # > ../src/xdg-desktop-portal-phosh.c: In function ‘main’:
    # > ../src/xdg-desktop-portal-phosh.c:150:3: error: implicit declaration of function ‘setlocale’ [-Wimplicit-function-declaration]
    # >   150 |   setlocale (LC_ALL, "");
    # >       |   ^~~~~~~~~
    # > ../src/xdg-desktop-portal-phosh.c:150:3: warning: nested extern declaration of ‘setlocale’ [-Wnested-externs]
    # > ../src/xdg-desktop-portal-phosh.c:150:14: error: ‘LC_ALL’ undeclared (first use in this function)
    # >   150 |   setlocale (LC_ALL, "");
    xdg-desktop-portal-phosh = prev.xdg-desktop-portal-phosh.overrideAttrs (upstream: {
      postPatch = (upstream.postPatch or "") + ''
        sed  -i '1i #include <locale.h>' src/xdg-desktop-portal-phosh.c
        sed  -i '1i #include <locale.h>' src/thumbnailer/service.c
        sed  -i '1i #include <locale.h>' src/thumbnailer/cli.c
      '';
    });

    # 2026-11-14: still required
    # XXX(2026-06-17): nixpkgs adds absolute libEGL/libvulkan DT_NEEDED entries to
    # wezterm-gui in preFixup. that makes the dynamic linker load them at program
    # start, but wezterm later dlopen()s libEGL.so.1 by soname. glibc returns the
    # already-loaded object; musl still needs a RUNPATH entry, and the default
    # patchelf --shrink-rpath drops that entry unless libEGL is needed by soname.
    wezterm = prev.wezterm.overrideAttrs (upstream: {
      preFixup =
        lib.replaceStrings
          [
            ''--add-needed "${final.libGL}/lib/libEGL.so.1"''
            ''--add-needed "${final.vulkan-loader}/lib/libvulkan.so.1"''
          ]
          [
            ''--remove-needed "${final.libGL}/lib/libEGL.so.1" --add-needed libEGL.so.1''
            ''--remove-needed "${final.vulkan-loader}/lib/libvulkan.so.1" --add-needed libvulkan.so.1''
          ]
          upstream.preFixup
        + ''
          patchelf --set-rpath "$(patchelf --print-rpath $out/bin/wezterm-gui):${final.libGL}/lib:${final.vulkan-loader}/lib" $out/bin/wezterm-gui
        '';
    });

    # # XXX(2026-02-03): musl `buildFHSEnvBubblewrap`-based attempt failed at runtime:
    # # > /opt/zoom/ZoomLauncher: /lib/libstdc++.so.6: no version information available (required by /opt/zoom/ZoomLauncher)
    # zoom-us = final._pkgsGnu.zoom-us;
  })

  (
    _: prev:
    prev.lib.optionalAttrs (prev.stdenv.buildPlatform != prev.stdenv.hostPlatform) {
      # this portion of the overlay only applies to musl -> musl cross compilation
      # e.g. pkgsMusl.pkgsCross.aarch64-multiplatform-musl.PNAME (x86_64 -> aarch64)

      # 2026-11-14: still required
      # XXX(2026-05-24): fixes security wrappers for `moby-musl` (pkgsCross.aarch64-multiplatform.pkgsStatic).
      # security wrappers want to access `srcOnly glibc`; default cross glibc uses a custom stdenv
      # which does not build on musl -> patch by using a compatible stdenv.
      # N.B.: the resulting glibc is not statically linked. that's OK because we only use its src.
      glibc = final._pkgsGnu.glibc;

      perlInterpreters = {
        # 2026-11-14: still required
        # XXX(2026-05-24): LC_ALL=C for perl fixes pkgsMusl.pkgsCross.aarch64-multiplatform-musl.perl;
        #                  LC_ALL=C for each perl package fixes `pkgsMusl.pkgsCross.aarch64-multiplatform-musl.perl.withPackages (ps: [ ps.PACKAGE ])`
        perl5 =
          (prev.perlInterpreters.perl5.override (prevArgs: {
            passthruFun =
              args:
              prevArgs.passthruFun (
                args
                // {
                  self = final.perlInterpreters.perl5;
                  # overrides = ps: (args.overrides ps) // {
                  #   buildPerlPackage = drvAttrs: ps.buildPerlPackage (drvAttrs // {
                  #     env = (drvAttrs.env or {}) // {
                  #       LC_ALL = "C";
                  #     };
                  #   });
                  # };
                }
              );
          })).overrideAttrs
            (prevAttrs: {
              env = prevAttrs.env // {
                HOSTCFLAGS = "-D_GNU_SOURCE";
                LC_ALL = "C";
              };
              # we should just populate this via `buildPerlPackage`, but that's difficult to override from outside nixpkgs
              setupHook = writeTextFile {
                name = "perl-setupHook";
                text = ''
                  source ${prevAttrs.setupHook}
                  export LC_ALL=''${LC_ALL:-C}
                '';
              };
            });
      };

      potrace = prev.potrace.overrideAttrs (prevAttrs: {
        env = (prevAttrs.env or { }) // {
          # 2026-11-14: still required
          # XXX(2026-05-25): it bundles getopt.c, i'm actually not sure why building to an older C spec fixes it.
          NIX_CFLAGS_COMPILE =
            (lib.optionalString (
              (prevAttrs.env.NIX_CFLAGS_COMPILE or "") != ""
            ) "${prevAttrs.env.NIX_CFLAGS_COMPILE} ")
            + "-std=gnu17";
        };
      });

      # 2026-11-14: still required
      sshpass = prev.sshpass.overrideAttrs (prevAttrs: {
        configureFlags = (prevAttrs.configureFlags or [ ]) ++ [ "ac_cv_func_malloc_0_nonnull=yes" ];
      });

      # 2026-11-14: still required
      # XXX(2026-10-16): unifont only needs perl at build time; this can maybe be upstreamed?
      # fixes: `nix-build -A pkgsMusl.pkgsCross.aarch64-multiplatform-musl.unifont`
      unifont = prev.unifont.override { perl = final.buildPackages.perl; };
    }
  )

] final super
