# XXX(2026-10-18): this largely exists to support the x86_86 `steam` package.
# steam requires OS-supplied 32-bit libraries (in addition to 64-bit libs).
#
# a large number of pkgsi686Linux failures are attributable to /nix/var/nix/b having inodes > 2**32; an impurity not reproducible for cache.nixos.org.
# - see: <https://github.com/NixOS/nixpkgs/pull/578642>
#   - previously: <https://github.com/NixOS/nixpkgs/pull/420063>
# - see: <https://github.com/NixOS/nixpkgs/issues/24016>
_self: super:
let
  mkFileOffsetBits64Args =
    args:
    let
      already64 = super.lib.hasInfix "-D_FILE_OFFSET_BITS=64" "${args.env.NIX_CFLAGS_COMPILE or ""} ${
        args.env.NIX_CFLAGS_COMPILE_BEFORE or ""
      }";
    in
    {
      env = (args.env or { }) // {
        NIX_CFLAGS_COMPILE_BEFORE = super.lib.concatStringsSep " " (
          super.lib.toList (args.env.NIX_CFLAGS_COMPILE_BEFORE or [ ])
          ++ (super.lib.optionals (!already64) [ "-D_FILE_OFFSET_BITS=64" ])
        );
      };
    };
  mkFileOffsetBits64 = drv: drv.overrideAttrs mkFileOffsetBits64Args;
in
{
  # can either patch stdenv to enable `-D_FILE_OFFSET_BITS=64` globally, or patch just the packages which fail without it.
  # prior to 2026-12-22, i patched stdenv globally.
  # stdenv = super.overrideMkDerivationArgs mkFileOffsetBits64Args super.stdenv;
  # stdenv = super.overrideMkDerivationArgs (args: {
  #   env = (args.env or { }) // {
  #     # -D_FILE_OFFSET_BITS=64 is the important one here.
  #     # -D_LARGEFILE_SOURCE may or may not make any difference.
  #     NIX_CFLAGS_COMPILE_BEFORE =
  #       (args.env.NIX_CFLAGS_COMPILE_BEFORE or "")
  #       # + " -D_LARGEFILE_SOURCE"
  #       + " -D_FILE_OFFSET_BITS=64";
  #   };
  # }) super.stdenv;
  # stdenv = super.withCFlags [ "-D_FILE_OFFSET_BITS=64" ] super.stdenv;

  # minimal set of packages which need -D_FILE_OFFSET_BITS=64 for `pkgs.steam` to build.
  # this is an alternative to the `stdenv`-global patch above
  byacc = mkFileOffsetBits64 super.byacc;
  fmt = mkFileOffsetBits64 super.fmt;
  libcap_ng = mkFileOffsetBits64 super.libcap_ng;
  libffi = mkFileOffsetBits64 super.libffi;
  libgit2 = mkFileOffsetBits64 super.libgit2;
  libjpeg_turbo = mkFileOffsetBits64 super.libjpeg_turbo;
  libxml2 = mkFileOffsetBits64 super.libxml2;
  openssl_3_5 = (mkFileOffsetBits64 super.openssl_3_5).overrideAttrs (prevAttrs: {
    # >   Failed tests:  2-3, 9-11, 13-21, 25, 27-29, 31-33, 35-39
    # >                 41-42, 44-45, 47, 49-52, 54-56, 58-61, 63-76
    # >                 78-104, 107, 109-113
    # >   Non-zero exit status: 89
    # > 90-test_threads.t                     (Wstat: 256 (exited 1) Tests: 3 Failed: 1)
    # >   Failed test:  1
    # >   Non-zero exit status: 1
    # > 80-test_ssl_old.t                     (Wstat: 1536 (exited 6) Tests: 7 Failed: 6)
    # >   Failed tests:  1-3, 5-7
    # >   Non-zero exit status: 6
    # > 80-test_cms.t                         (Wstat: 6912 (exited 27) Tests: 38 Failed: 27)
    # >   Failed tests:  2-6, 9, 12, 14-21, 24, 27-37
    # >   Non-zero exit status: 27
    # > 15-test_ecparam.t                     (Wstat: 1536 (exited 6) Tests: 14 Failed: 6)
    # >   Failed tests:  1-2, 4-5, 10, 12
    # >   Non-zero exit status: 6
    # > 15-test_gendsa.t                      (Wstat: 256 (exited 1) Tests: 18 Failed: 1)
    # >   Failed test:  12
    # >   Non-zero exit status: 1
    # > 15-test_dsaparam.t                    (Wstat: 256 (exited 1) Tests: 31 Failed: 1)
    # >   Failed test:  30
    # >   Non-zero exit status: 1
    # > Files=349, Tests=3714, 307 wallclock secs ( 5.73 usr  0.48 sys + 907.70 cusr 824.97 csys = 1738.88 CPU)
    # > Result: FAIL
    # tests fail under high parallelism.
    # - 512 = fails
    # - 128 = fails
    # - 64 = works
    # - 16 = works
    preCheck = (prevAttrs.preCheck or "") + ''
      if (( HARNESS_JOBS > 64 )); then
        export HARNESS_JOBS=64
      fi
    '';
  });
  rhash = mkFileOffsetBits64 super.rhash;
  spdlog = mkFileOffsetBits64 super.spdlog;
  sqlite = mkFileOffsetBits64 super.sqlite;

  # 2026-12-22: still required
  git = super.git.override {
    # several tests fail like:
    # > t6135-pathspec-with-attrs.sh ....................... Dubious, test returned 1 (wstat 256, 0x100)
    # > Failed 5/37 subtests
    # >    (less 2 skipped subtests: 30 okay)
    # > t6132-pathspec-exclude.sh .......................... Dubious, test returned 1 (wstat 256, 0x100)
    # > Failed 5/33 subtests
    doInstallCheck = false;
  };

  # gitMinimal = super.gitMinimal.overrideAttrs {
  #   doCheck = false;
  # };

  # glibc = super.glibc.override { inherit (super) stdenv; };

  # ispc = super.ispc.overrideAttrs {
  #   doCheck = false;
  # };

  # libcap_ng = super.libcap_ng.overrideAttrs {
  #   doCheck = false;
  # };

  # libxml2 = super.libxml2.overrideAttrs {
  #   doCheck = false;
  # };

  # openssl = super.openssl.overrideAttrs {
  #   doCheck = false;
  # };

  # XXX(2026-12-22): all these python patches seem to be that pytest-xdist requests more parallelism than it supports.
  # pytest-xdist hook simply adds `--numprocesses=$NIX_BUILD_CORES` to pytestFlags.
  # can likely set `dontUsePytestXdist = true` on all of them, to fix, or lower NIX_BUILD_CORES.
  pythonPackagesExtensions = super.pythonPackagesExtensions ++ [
    (_pyself: pysuper: {
      # 2026-12-22: still required
      mypy = pysuper.mypy.overridePythonAttrs (prevAttrs: {
        # > python3.14-mypy> ============================= test session starts ==============================
        # > python3.14-mypy> platform linux -- Python 3.14.10, pytest-9.1.1, pluggy-1.7.0
        # > python3.14-mypy> rootdir: /build/source
        # > python3.14-mypy> configfile: pyproject.toml
        # > python3.14-mypy> testpaths: mypy/test, mypyc/test
        # > python3.14-mypy> plugins: xdist-3.8.0
        # > python3.14-mypy> initialized: 367/512 workers!!!!!!!!!!!!!!!!!!!! <ExceptionInfo MemoryError() tblen=2>
        # > python3.14-mypy> INTERNALERROR> Traceback (most recent call last):
        # > python3.14-mypy> INTERNALERROR>   File "/nix/store/kryf2jl2zgc5w3sb2rrcvsi5gyrg63ar-python3.14-pytest-xdist-3.8.0/lib/python3.14/site-packages/xdist/workermanage.py", line 433, in process_from_remote
        # > python3.14-mypy> INTERNALERROR>     self.notify_inproc(eventname, node=self, ids=kwargs["ids"])
        # > python3.14-mypy> INTERNALERROR>     ~~~~~~~~~~~~~~~~~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
        # > python3.14-mypy> INTERNALERROR>   File "/nix/store/kryf2jl2zgc5w3sb2rrcvsi5gyrg63ar-python3.14-pytest-xdist-3.8.0/lib/python3.14/site-packages/xdist/workermanage.py", line 389, in notify_inproc
        # > python3.14-mypy> INTERNALERROR>     self.log(f"queuing {eventname}(**{kwargs})")
        # > python3.14-mypy> INTERNALERROR>                                      ^^^^^^^^
        # > python3.14-mypy> INTERNALERROR> MemoryError
        # > python3.14-mypy> !!!!!!!!!!!!!!!!!!!! <ExceptionInfo MemoryError() tblen=2>
        # > ...
        # > python3.14-mypy> INTERNALERROR> RuntimeError: can't start new thread
        # doInstallCheck = false;
        dontUsePytestXdist = true;
        # mypy's default parallelism even without the xdist hook is `nprocs`: reduce.
        # 256 = too much
        # 255 = too much
        # 128 = works
        preCheck = (prevAttrs.preCheck or "") + ''
          appendToVar pytestFlags "--numprocesses=$((NIX_BUILD_CORES > 128 ? 128 : NIX_BUILD_CORES))"
        '';
      });

      # 2026-12-22: still required
      psutil = pysuper.psutil.overrideAttrs {
        # > python3.14-psutil> ============================= test session starts ==============================
        # > python3.14-psutil> initialized: 395/512 workersINTERNALERROR> Traceback (most recent call last):
        # ...
        # > python3.14-psutil> INTERNALERROR> RuntimeError: can't start new thread
        dontUsePytestXdist = true;
      };

      # 2026-12-22: still required
      pytest-xdist = pysuper.pytest-xdist.overridePythonAttrs (prevAttrs: {
        # > python3.14-pytest-xdist> ============================= test session starts ==============================
        # > python3.14-pytest-xdist> platform linux -- Python 3.14.10, pytest-9.1.1, pluggy-1.7.0
        # > python3.14-pytest-xdist> rootdir: /build/source
        # > python3.14-pytest-xdist> configfile: pyproject.toml
        # > python3.14-pytest-xdist> testpaths: testing
        # > python3.14-pytest-xdist> plugins: xdist-3.8.0
        # > python3.14-pytest-xdist> initialized: 395/512 workersINTERNALERROR> Traceback (most recent call last):
        # ...
        # > python3.14-pytest-xdist> INTERNALERROR> RuntimeError: can't start new thread
        # doCheck = false;
        # NIX_BUILD_CORES=255: builds, but ~25% flake rate
        preCheck = ''
          if (( NIX_BUILD_CORES > 128 )); then
            export NIX_BUILD_CORES=128
          fi
          ${prevAttrs.preCheck or ""}
        '';
      });

      # 2026-12-22: still required
      requests = pysuper.requests.overrideAttrs {
        # > python3.14-requests> ============================= test session starts ==============================
        # > python3.14-requests> platform linux -- Python 3.14.10, pytest-9.1.1, pluggy-1.7.0
        # > python3.14-requests> rootdir: /build/source
        # > python3.14-requests> configfile: pyproject.toml
        # > python3.14-requests> testpaths: tests
        # > python3.14-requests> plugins: mock-3.17.0, xdist-3.8.0
        # > python3.14-requests> initialized: 394/512 workersINTERNALERROR> Traceback (most recent call last):
        # ...
        # > python3.14-requests> INTERNALERROR> RuntimeError: can't start new thread
        dontUsePytestXdist = true;
      };

      # 2026-12-22: still required
      sphinx = pysuper.sphinx.overridePythonAttrs {
        # > python3.14-sphinx> ============================= test session starts ==============================
        # > python3.14-sphinx> platform linux -- Python 3.14.10, pytest-9.1.1, pluggy-1.7.0
        # > python3.14-sphinx> libraries: Sphinx-9.1.0, docutils-0.23
        # > python3.14-sphinx> GIL enabled?: True
        # > python3.14-sphinx> test roots directory: /build/source/tests/roots
        # > python3.14-sphinx> base tmp_path: /build/pytest-of-nixbld/pytest-0
        # > python3.14-sphinx> rootdir: /build/source
        # > python3.14-sphinx> configfile: .pytest.toml
        # > python3.14-sphinx> testpaths: tests
        # > python3.14-sphinx> plugins: xdist-3.8.0
        # > python3.14-sphinx> initialized: 394/512 workersINTERNALERROR> Traceback (most recent call last):
        # > ...
        # > python3.14-sphinx> RuntimeError: can't start new thread
        dontUsePytestXdist = true;
      };
    })
  ];

  # rhash = super.rhash.overrideAttrs {
  #   doCheck = false;
  # };

  # sqlite = super.sqlite.overrideAttrs (prevAttrs: {
  #   # doCheck = false;
  #   env = prevAttrs.env // {
  #     NIX_CFLAGS_COMPILE = prevAttrs.env.NIX_CFLAGS_COMPILE + " -D_FILE_OFFSET_BITS=64";
  #   };
  #   # preCheck = (prevAttrs.preCheck or "") + ''
  #   #   substituteInPlace test/testrunner.tcl --replace-fail \
  #   #     'return "testdir$ii"' \
  #   #     'return "'"$(mktemp -d /dev/shm/sqlite-tests.XXXXXXXXXX)"'testdir$ii"'
  #   # '';
  #   doCheck = self.stdenv.buildPlatform.is32bit;
  # });

  rust_1_100 = super.rust_1_100 // {
    packages = super.rust_1_100.packages // {
      stable = super.rust_1_100.packages.stable.overrideScope (
        _: rustSuper: {
          rustc-unwrapped = rustSuper.rustc-unwrapped.overrideAttrs (prevAttrs: {
            # Rustdoc's I/O pool uses the CPU count, not the build job limit.
            # On high-core hosts its worker stacks can exhaust 32-bit address space.
            # > rustc> thread 'rustc' (30662) panicked at /rust/deps/threadpool-1.8.1/src/lib.rs:777:10:
            # > rustc> called `Result::unwrap()` on an `Err` value: Os { code: 11, kind: WouldBlock, message: "Resource temporarily unavailable" }
            # ...
            # > rustc> query stack during panic:
            # > rustc> end of query stack
            # > rustc> error: could not document `core`
            # > rustc> warning: build failed, waiting for other jobs to finish...
            # > rustc> error: could not document `alloc`
            # > rustc> Command `/nix/store/vhnwnq7d4jwgbmlrgxjr1w3bvw929fpg-cargo-bootstrap-1.99.1/bin/cargo doc --target wasm32-unknown-unknown -Zbinary-dep-depinfo -j 512 -Zroot-dir=/build/rustc-1.99.1-src -Zembed-metadata=no --frozen --profile=dist -p alloc -p compiler_builtins -p core -p panic_abort -p panic_unwind -p proc_macro -p profiler_builtins -p rustc-std-workspace-core -p std -p std_detect -p sysroot -p test -p unwind --features 'backtrace panic-unwind profiler' --manifest-path /build/rustc-1.99.1-src/library/sysroot/Cargo.toml --no-deps --target-dir /build/rustc-1.99.1-src/build/i686-unknown-linux-gnu/stage1-std/wasm32-unknown-unknown/doc -Zskip-rustdoc-fingerprint -Zrustdoc-map [workdir=/build/rustc-1.99.1-src]` failed with exit code 101
            # > rustc> Created at: src/bootstrap/src/core/build_steps/doc.rs:828:21
            # > rustc> Executed at: src/bootstrap/src/core/build_steps/doc.rs:759:30
            # > rustc> Command has failed. Rerun with -v to see more details.
            # 16 = works
            # 128 = works
            # 255 = fails
            postPatch = (prevAttrs.postPatch or "") + ''
              substituteInPlace src/librustdoc/docfs.rs \
                --replace-fail 'max(nb.get(), MINIMUM_NB_THREADS)' \
                               'max(nb.get().min(128), MINIMUM_NB_THREADS)'
            '';
          });
        }
      );
    };
  };

  # 2026-12-22: still required
  tcl = super.tcl.overrideAttrs (prevAttrs: {
    # required for pkgsi686Linux.sqlite to pass checkPhase
    configureFlags = (prevAttrs.configureFlags or [ ]) ++ [
      "tcl_cv_api_fts=no"
    ];
  });

  # 2026-12-22: still required
  util-linux = super.util-linux.override {
    # avoid dependency on broken `po4a` perl package
    translateManpages = false;
  };

  w3m = super.w3m.overrideAttrs (prevAttrs: {
    env = (prevAttrs.env or { }) // {
      # Prevent gettext's msgmerge from exhausting the 32-bit address space.
      # OMP_NUM_THREADS = "1"; # builds
      # OMP_NUM_THREADS = "128"; # builds
      OMP_NUM_THREADS = "256"; # builds
      # OMP_NUM_THREADS = "257"; # builds
      # OMP_NUM_THREADS = "384"; # builds
      # # OMP_NUM_THREADS = "511"; # errors
      # # OMP_NUM_THREADS = "512"; # errors
    };
  });

  # 2026-12-22: still required
  zstd = super.zstd.overrideAttrs (prevAttrs: {
    # default parallelism (`-T0`) gives error:
    # > zstd> + /build/source/build_/programs/zstd -T0 --ultra -v '--zstd=strat=6,wlog=23,clog=23,hlog=22,slog=6'
    # > zstd> + /build/source/build_/programs/zstd -d '--zstd=strat=6,wlog=23,clog=23,hlog=22,slog=6'
    # > zstd> + md5sum
    # > zstd> *** Zstandard CLI (32-bit) v1.6.0, by Yann Collet ***
    # > zstd> zstd: error 11 : Allocation error : not enough memory
    # <https://github.com/meta/zstd/issues/2528>
    # -T128: error
    # -T64:  error
    # -T32:  works
    # -T4:   works
    postPatch = (prevAttrs.postPatch or "") + ''
      substituteInPlace tests/playTests.sh \
        --replace-fail '-T0' '-T32'
    '';
  });
}
