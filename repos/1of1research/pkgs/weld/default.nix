{ lib
, stdenv
, fetchurl
, python3
, makeWrapper
}:

stdenv.mkDerivation rec {
  pname = "weld";
  version = "1.0.0";

  src = fetchurl {
    url = "https://github.com/1OF1Research/weld/archive/refs/tags/v${version}.tar.gz";
    hash = "sha256-Ao6lGRhwdQXrwhpAE0oCBLnL/2tEPB3U9pYTRLD2Jjk=";
  };

  nativeBuildInputs = [ makeWrapper ];

  # weld is pure Python, standard library only, with no build system
  # in the source tree (no setup.py or pyproject.toml). There is
  # nothing to compile: the install phase places the package in this
  # output's site-packages and adds a `weld` command that runs it as
  # a module, so both `weld ...` and `python3 -m weld ...` work.
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    site=$out/${python3.sitePackages}
    mkdir -p $site
    cp -r weld $site/weld
    ${python3}/bin/python3 -m compileall -q $site/weld

    mkdir -p $out/bin
    makeWrapper ${python3}/bin/python3 $out/bin/weld \
      --add-flags "-m weld" \
      --prefix PYTHONPATH : $site

    runHook postInstall
  '';

  # The source tree ships its own planted-fixture test suite
  # (standard-library unittest, no network, no machine state).
  doCheck = true;

  checkPhase = ''
    runHook preCheck
    # One fixture builds its "roomy disk" case under the home
    # directory; the build sandbox's HOME is the nonexistent
    # /homeless-shelter, so give the suite a real one.
    export HOME=$TMPDIR
    ${python3}/bin/python3 -m unittest discover -s tests -v
    runHook postCheck
  '';

  doInstallCheck = true;

  installCheckPhase = ''
    runHook preInstallCheck

    export WELD_HOME=$TMPDIR/weld-install-check
    $out/bin/weld > $TMPDIR/usage.txt
    grep -q "weld run" $TMPDIR/usage.txt
    $out/bin/weld run
    $out/bin/weld summary | grep -q "host:"

    runHook postInstallCheck
  '';

  meta = with lib; {
    description = "A small, deterministic caretaker for small Linux fleets";
    homepage = "https://github.com/1OF1Research/weld";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "weld";
  };
}
