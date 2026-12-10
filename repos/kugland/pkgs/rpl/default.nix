{
  lib,
  stdenv,
  perl,
  glibcLocales,
  fetchFromGitHub,
}:
let
  perlEnv = perl.withPackages (p: [
    p.GetoptLong
    p.TextUnidecode
    p.UnicodeNormalize
  ]);
  perlTestEnv = perl.withPackages (p: [
    p.GetoptLong
    p.TextUnidecode
    p.UnicodeNormalize
    p.TestMore
    p.TestException
    p.FileTemp
  ]);
in
stdenv.mkDerivation rec {
  pname = "rpl";
  version = "3.3.0";
  src = fetchFromGitHub {
    owner = "kugland";
    repo = "rpl";
    tag = "v${version}";
    hash = "sha256-JZKVzPqKIge8DGdCv8L5qWcKnfo13CfR/DzSmxRiiwU=";
  };
  dontBuild = true;
  buildInputs = [ perlEnv ];
  nativeCheckInputs = [
    perlTestEnv
    glibcLocales
  ];
  checkPhase = ''
    runHook preCheck

    # Use the Perl environment with test dependencies
    export PATH="${perlTestEnv}/bin:$PATH"
    export PERL5LIB="${perlTestEnv}/lib/perl5/site_perl/${perl.version}:${perlTestEnv}/lib/perl5/${perl.version}"

    prove -v rpl.t

    runHook postCheck
  '';
  doCheck = true;
  installPhase = ''
    runHook preInstall

    install -D -m 755 rpl $out/bin/rpl
    substituteInPlace $out/bin/rpl --replace-fail "#!/usr/bin/env perl" "#!${perlEnv}/bin/perl"
    install -D -m 644 README.md $out/share/doc/README.md

    runHook postInstall
  '';
  meta = with lib; {
    description = "Rename files using Perl expressions";
    homepage = "https://github.com/kugland/rpl";
    license = licenses.mit;
    maintainers = [ maintainers.kugland ];
    platforms = platforms.unix;
    mainProgram = "rpl";
  };
}
