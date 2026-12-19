{ pkgs }:

# NUR builds the package set in two very different modes:
#
#   * as a package set (`nur.legacyPackages.<system>.repos.laishulu.<pkg>`, the
#     overlay, `nix-build -A <pkg>`) -- `pkgs` is a real package set;
#   * as a module source (`nur.repos.laishulu.modules.nixos.<name>`), where the
#     NUR flake imports every repository with `pkgs = null` and lib/evalRepo.nix
#     turns that into a `throw`.  Nothing in the repository is supposed to need
#     a package set in that mode.
#
# Every attribute name below is decided by `pkgs` (platform and the GTK2 stack),
# so with the throwing `pkgs` there is nothing to expose -- but the file still
# has to *return* something.  Throwing here would abort the whole repository
# import and make the modules unreachable, which is exactly the bug that broke
# `nur.repos.laishulu.modules.nixos.cmcc-jtydn-usb`.
#
# So: one guarded probe decides whether there is a package set at all, and the
# original `lib.optionalAttrs` logic below stays untouched inside the else
# branch.  Only the probe is guarded -- with a real package set every condition
# is evaluated normally, so genuine evaluation errors still fail loudly instead
# of silently emptying the repository.
if !(builtins.tryEval pkgs.stdenv).success then
  { }
else
  let
    inherit (pkgs) lib;

    # Unfree packages must stay in the attribute set even when `pkgs` forbids
    # them.  NUR evaluates every repository with a strict `pkgs`
    # (`allowUnfree = false`) and only indexes the attributes that exist, so
    # hiding them makes them disappear from the official NUR index.  Returning
    # the derivation is safe under a strict `pkgs`: it evaluates to an
    # unmaterialisable package (`meta.available = false`, `drvPath` throws), is
    # filtered out of this repository's CI by `ci.nix`, and building it still
    # requires the consumer to set `allowUnfree = true`.

    # The vendor binaries are Debian amd64 (glibc) builds wrapped in a fixed FHS
    # sandbox, so they only make sense on x86_64 *Linux*.  Testing `isx86_64`
    # alone also exposed them on x86_64-freebsd, where nixpkgs refuses to
    # evaluate the package ("not available on the requested hostPlatform") and
    # `nix flake check --all-systems` fails.
    isVendorHost = pkgs.stdenv.hostPlatform.system == "x86_64-linux";

    # The GTK2 C++ stack, whose attribute names moved to versioned forms
    # (`glibmm_2_4`, ...) in 2026; older channels do not have them.
    hasGtk2Stack = lib.all (n: lib.hasAttr n pkgs) [
      "gtk2"
      "glibmm_2_4"
      "cairomm_1_0"
      "pangomm_1_4"
      "atkmm"
      "libsigcxx_2_0"
    ];
  in
  {
    font-sarasa-nerd = pkgs.callPackage ./font-sarasa-nerd { };
  }
  // lib.optionalAttrs isVendorHost {
    # The client is a vendored 64-bit Debian/Electron binary; on other hosts
    # there is nothing that could be built, so the attribute is simply absent
    # there instead of being a derivation that always fails.
    cmcc-jtydn = pkgs.callPackage ./cmcc-jtydn { };
  }
  // lib.optionalAttrs (isVendorHost && hasGtk2Stack) {
    # Same situation: a prebuilt amd64 Electron client from a vendor .deb.  On
    # top of that it needs the GTK2 C++ stack, so on a channel that lacks those
    # attribute names the attribute is absent instead of making the whole
    # repository fail to evaluate.
    baidunetdisk = pkgs.callPackage ./baidunetdisk { };
  }
