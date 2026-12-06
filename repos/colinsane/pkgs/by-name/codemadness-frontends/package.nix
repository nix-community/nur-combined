{
  gitUpdater,
  lib,
  stdenv,
  fetchgit,
  libressl,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "codemadness-frontends";
  version = "0.9.1";

  src = fetchgit {
    url = "git://git.codemadness.org/frontends";
    rev = finalAttrs.version;
    hash = "sha256-cvpd/2EXuOwHpIeZ3NXycCdnZDdI3sgHeIgKx+OR3V0=";
  };

  postPatch = ''
    # link dynamically
    substituteInPlace Makefile --replace-fail \
      'LIBTLS_LDFLAGS_STATIC = -ltls -lssl -lcrypto -static' \
      'LIBTLS_LDFLAGS_STATIC = -ltls -lssl -lcrypto'
  '';

  buildInputs = [
    libressl
  ];

  makeFlags = [
    "RANLIB:=$(RANLIB)"
  ];

  installPhase = ''
    runHook preInstall

    install -Dm755 youtube/cgi $out/bin/youtube-cgi
    install -Dm755 youtube/gopher $out/bin/youtube-gopher
    install -Dm755 youtube/cli $out/bin/youtube-cli

    runHook postInstall
  '';

  passthru = {
    v0_6 = finalAttrs.finalPackage.overrideAttrs (
      final': _prev: {
        version = "0.6";
        src = fetchgit {
          url = "git://git.codemadness.org/frontends";
          rev = final'.version;
          hash = "sha256-VDHUY9xb6WyVQ/PcEJuo1HQTW1oox9yvVq0Xd7OGAt0=";
        };
      }
    );
  };

  passthru.updateScript = gitUpdater { };

  meta = {
    platforms = lib.platforms.linux;
    description = "A less resource-heavy Youtube interface";
    maintainers = with lib.maintainers; [ colinsane ];
    homepage = "https://codemadness.org/idiotbox.html";
    license = lib.licenses.isc;
  };
})
