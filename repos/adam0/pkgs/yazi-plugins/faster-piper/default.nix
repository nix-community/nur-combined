{
  # keep-sorted start
  fetchFromGitHub,
  lib,
  mkYaziPlugin,
  # keep-sorted end
}:
mkYaziPlugin rec {
  pname = "faster-piper.yazi";
  version = "1.1.2-unstable-2026-12-03";

  src = fetchFromGitHub {
    owner = "alberti42";
    repo = pname;
    rev = "64adcc28fb17643f9c6ad36c366780a11da43105";
    hash = "sha256-oTISgTkX2RjAN5CYiK/YRaXKd5+/9fGobxtMsOR1Vqg=";
  };

  meta = {
    # keep-sorted start
    description = "Pipe any shell command as a cached previewer";
    homepage = "https://github.com/alberti42/faster-piper.yazi";
    license = lib.licenses.mit;
    # keep-sorted end
  };
}
