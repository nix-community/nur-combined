# XXX(2026-10-18): this largely exists to support the x86_86 `steam` package.
# steam requires OS-supplied 32-bit libraries (in addition to 64-bit libs).
#
# a large number of pkgsi686Linux failures are attributable to /nix/var/nix/b having inodes > 2**32; an impurity not reproducible for cache.nixos.org.
# - see: <https://github.com/NixOS/nixpkgs/pull/578642>
#   - previously: <https://github.com/NixOS/nixpkgs/pull/420063>
# - see: <https://github.com/NixOS/nixpkgs/issues/24016>
_self: super: {
  stdenv = super.overrideMkDerivationArgs (args: {
    env = (args.env or { }) // {
      # -D_FILE_OFFSET_BITS=64 is the important one here.
      # -D_LARGEFILE_SOURCE may or may not make any difference.
      NIX_CFLAGS_COMPILE_BEFORE =
        (args.env.NIX_CFLAGS_COMPILE_BEFORE or "")
        # + " -D_LARGEFILE_SOURCE"
        + " -D_FILE_OFFSET_BITS=64";
    };
  }) super.stdenv;
  # stdenv = super.withCFlags [ "-D_FILE_OFFSET_BITS=64" ] super.stdenv;

  # git = super.git.overrideAttrs {
  #   doCheck = false;
  # };
  git = super.git.override {
    doInstallCheck = false;
  };

  # gitMinimal = super.gitMinimal.overrideAttrs {
  #   doCheck = false;
  # };

  # glibc = super.glibc.override { inherit (super) stdenv; };

  ispc = super.ispc.overrideAttrs {
    doCheck = false;
  };

  # libcap_ng = super.libcap_ng.overrideAttrs {
  #   doCheck = false;
  # };

  # libxml2 = super.libxml2.overrideAttrs {
  #   doCheck = false;
  # };

  # openssl = super.openssl.overrideAttrs {
  #   doCheck = false;
  # };

  pythonPackagesExtensions = super.pythonPackagesExtensions ++ [
    (_pyself: pysuper: {
      mypy = pysuper.mypy.overrideAttrs {
        doInstallCheck = false;
      };

      psutil = pysuper.psutil.overrideAttrs {
        doInstallCheck = false;
      };

      pytest-xdist = pysuper.pytest-xdist.overridePythonAttrs {
        doCheck = false;
      };

      requests = pysuper.requests.overrideAttrs {
        doInstallCheck = false;
      };

      sphinx = pysuper.sphinx.overrideAttrs {
        doInstallCheck = false;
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

  rust_1_99 = super.rust_1_99 // {
    packages = super.rust_1_99.packages // {
      stable = super.rust_1_99.packages.stable.overrideScope (
        _: rustSuper: {
          rustc-unwrapped = rustSuper.rustc-unwrapped.overrideAttrs (prevAttrs: {
            # Rustdoc's I/O pool uses the CPU count, not the build job limit.
            # On high-core hosts its worker stacks can exhaust 32-bit address space.
            postPatch = (prevAttrs.postPatch or "") + ''
              substituteInPlace src/librustdoc/docfs.rs \
                --replace-fail 'max(nb.get(), MINIMUM_NB_THREADS)' \
                               'max(nb.get().min(16), MINIMUM_NB_THREADS)'
            '';
          });
        }
      );
    };
  };

  tcl = super.tcl.overrideAttrs (prevAttrs: {
    # required for pkgsi686Linux.sqlite to pass checkPhase
    configureFlags = (prevAttrs.configureFlags or [ ]) ++ [
      "tcl_cv_api_fts=no"
    ];
  });

  util-linux = super.util-linux.override {
    translateManpages = false;
  };

  w3m = super.w3m.overrideAttrs (prevAttrs: {
    env = (prevAttrs.env or { }) // {
      # Prevent gettext's msgmerge from exhausting the 32-bit address space.
      OMP_NUM_THREADS = "1";
    };
  });

  zstd = super.zstd.overrideAttrs (prevAttrs: {
    # playTests runs `zstd -T0`, which auto-detects every host core.  On a
    # high-core builder (256 physical cores here) the per-thread compression
    # contexts exhaust the 32-bit address space:
    #   zstd: error 11 : Allocation error : not enough memory
    # Use a fixed worker count instead, as suggested upstream:
    # <https://github.com/meta/zstd/issues/2528>
    postPatch = (prevAttrs.postPatch or "") + ''
      substituteInPlace tests/playTests.sh \
        --replace-fail '-T0' '-T4'
    '';
  });
}
