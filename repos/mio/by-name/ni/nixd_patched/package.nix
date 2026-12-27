{ nixd, testers }:

nixd.overrideAttrs (
  finalAttrs: old: {
    pname = "nixd_patched";
    # LLVM 23 added a vfs::FileSystem* parameter before the env-var name in
    # llvm::cl::ParseCommandLineOptions, which breaks nixd 2.9.4's call sites.
    patches = (old.patches or [ ]) ++ [ ./llvm-23-parse-command-line.patch ];

    # nixpkgs' testVersion closes over the unpatched nixd, so test this build
    # (its --version runs through the patched ParseCommandLineOptions call).
    passthru = (old.passthru or { }) // {
      tests = (old.passthru.tests or { }) // {
        version = testers.testVersion { package = finalAttrs.finalPackage; };
      };
    };
  }
)
