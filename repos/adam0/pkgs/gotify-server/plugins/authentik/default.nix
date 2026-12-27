{
  # keep-sorted start
  fetchFromGitHub,
  gotify-server,
  lib,
  mkGotifyPlugin,
  # keep-sorted end
}:
mkGotifyPlugin rec {
  pname = "authentik";
  version = "3.1.1";

  src = fetchFromGitHub {
    owner = "ckocyigit";
    repo = "gotify-authentik-plugin";
    rev = "v${version}";
    hash = "sha256-Y7x/PSLobsYecLVtSBcrbzhyxHCrTgekwKbvCi3/MTo=";
  };

  dependencyHash = "sha256-PTgQx/NFsYHYFfbeWksWe7yrP7l409OtWsDLM9pHV/Y=";
  vendorHash = "sha256-f+kFyu+BbRotZtpRsBB3RBwzbJrXpDECQXiL0aHrbsM=";

  meta = {
    # dependencyHash covers go.mod capped to gotify-server 3.2; 3.1 (nixos-26.11) caps differently.
    broken = lib.versionOlder gotify-server.version "3.2";
    # keep-sorted start
    description = "Gotify plugin that enables receiving and processing webhooks from Authentik";
    homepage = "https://github.com/ckocyigit/gotify-authentik-plugin";
    license = lib.licenses.mit;
    # keep-sorted end
  };
}
