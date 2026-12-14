# Upstream source of Kalico, kept as a separate attribute so that nix-update can
# bump the release tag and hash: it inspects the `version` and `src` attributes
# of the attribute it is pointed at, while the `kalico` package itself exposes a
# *prepared* source tree (see default.nix).
{ fetchFromGitHub }:

rec {
  name = "kalico-${version}";
  version = "2026.11.00";

  src = fetchFromGitHub {
    owner = "KalicoCrew";
    repo = "kalico";
    rev = "v${version}";
    hash = "sha256-idDVNr6fHMRbRtJIQYcFNiiSpTrMk7ccFMYmSnPQ0TQ=";
  };
}
