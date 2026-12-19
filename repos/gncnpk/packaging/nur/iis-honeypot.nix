{ lib
, stdenvNoCC
, fetchurl
, python3
, runtimeShell
}:

stdenvNoCC.mkDerivation rec {
  pname = "iis-honeypot";
  version = "1.0.3";

  # NUR package expression, evaluated via the root default.nix wrapper.
  # installPhase mirrors flake.nix; keep the two in sync when install
  # layout changes. Version and hash are rotated on release by
  # scripts/update-hashes.py.
  # fetchurl on the release archive so the hash is the tarball file hash
  # in SRI form. fetchFromGitHub would hash the unpacked tree instead.
  src = fetchurl {
    url = "https://github.com/gncnpk/nemesiis-honeypot/archive/refs/tags/v${version}.tar.gz";
    hash = "sha256-5H7E8tRxbTk1AsjHcfYxK/DnQxH5wwE64qeB2Ozn7fA=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 iis-honeypot.py $out/bin/iis-honeypot.py
    install -Dm644 iis_fixtures.py $out/bin/iis_fixtures.py
    install -Dm644 iisstart.png $out/share/iis-honeypot/iisstart.png
    install -Dm644 iisstart.png $out/bin/iisstart.png
    install -Dm644 iis-honeypot.conf.example $out/share/iis-honeypot/iis-honeypot.conf.example
    install -Dm644 README.md $out/share/doc/iis-honeypot/README.md
    install -Dm644 SECURITY.md $out/share/doc/iis-honeypot/SECURITY.md
    install -Dm644 LICENSE $out/share/licenses/iis-honeypot/LICENSE
    if [ -f iis-honeypot.1 ]; then
      install -Dm644 iis-honeypot.1 $out/share/man/man1/iis-honeypot.1
    fi
    cat > $out/bin/iis-honeypot <<WRAPPER
    #!${runtimeShell}
    exec ${python3}/bin/python3 $out/bin/iis-honeypot.py "\$@"
    WRAPPER
    chmod +x $out/bin/iis-honeypot
    runHook postInstall
  '';

  meta = {
    description = "Low-interaction IIS honeypot for defensive research and detection";
    homepage = "https://github.com/gncnpk/nemesiis-honeypot";
    license = lib.licenses.mit;
    mainProgram = "iis-honeypot";
    platforms = lib.platforms.unix;
  };
}
