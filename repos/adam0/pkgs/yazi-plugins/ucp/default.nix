{
  # keep-sorted start
  fetchFromGitHub,
  lib,
  mkYaziPlugin,
  # keep-sorted end
}:
mkYaziPlugin rec {
  pname = "ucp.yazi";
  version = "0-unstable-2026-12-13";

  src = fetchFromGitHub {
    owner = "simla33";
    repo = pname;
    rev = "cfa47a3e71057d96d35409734088e6d076e21517";
    hash = "sha256-iShJxrWxScC0DYfuOOI3Kvb8duQG7GnMST+T6YAnYkc=";
  };

  meta = {
    # keep-sorted start
    description = "Integrates yazi copy/paste with system clipboard similar to GUI file managers";
    homepage = "https://github.com/simla33/ucp.yazi";
    license = lib.licenses.mit;
    # keep-sorted end
  };
}
