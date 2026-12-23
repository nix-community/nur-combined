{
  lib,
  melpaBuild,
  fetchFromGitHub,
}:

melpaBuild {
  pname = "on-demand-scroll-bar";
  version = "0.1-unstable-2026-12-22";

  src = fetchFromGitHub {
    owner = "nagy";
    repo = "on-demand-scroll-bar";
    rev = "7f06252ea68cfba248dbd47f03b43615e3bfaf81";
    hash = "sha256-qtHOBDolwlJC3TjVbV91DcpxgF6Qzd1bdOq4JXP6Xi8=";
  };

  turnCompilationWarningToError = true;

  meta = {
    homepage = "https://github.com/florommel/on-demand-scroll-bar";
    description = "Show native scroll bars only when the buffer is not fully visible";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ nagy ];
  };
}
