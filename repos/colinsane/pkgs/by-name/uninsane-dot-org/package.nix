{
  callPackage,
  fetchFromGitea,
  unstableGitUpdater,
}:
let
  src = fetchFromGitea {
    domain = "git.uninsane.org";
    owner = "colin";
    repo = "uninsane";
    rev = "4f2339a8a420a13c53164d324d6fb31d42651e98";
    hash = "sha256-T36yNfRDyzFAgaoXGbum1g3u7V18Srnc8V/ozt8pS5E=";
  };
  pkg = callPackage "${src}/default.nix" { };
in
pkg.overrideAttrs (base: {
  inherit src;
  pname = "uninsane-dot-org";
  version = "0-unstable-2026-12-10";
  passthru = (base.passthru or { }) // {
    updateScript = unstableGitUpdater {
      shallowClone = false; # shallowClone doesn't work with anubis
    };
  };
})
