{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  buildPackages,
}:
# All presets in both sizes. See font.nix for fonts with other characters.
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "psfnova";
  version = "0-unstable-2026-12-30";

  src = fetchFromGitHub {
    owner = "kugland";
    repo = "psfnova";
    rev = "1f078af05cabe5247650a0d613e28b3275f1a8b9";
    hash = "sha256-RmyaJk8cJgvZ5q1J1zdEAcIiyvRB8Nq37LsOUt+5Ybs=";
  };

  nativeBuildInputs = [ finalAttrs.passthru.python ];

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild

    export PYTHONPATH=$PWD
    for preset in ${lib.escapeShellArgs finalAttrs.passthru.presets}; do
      for size in 8x16 16x32; do
        python ${./build.py} --preset "$preset" --size "$size" \
          --output "psfnova-$preset-$size.psfu"
      done
    done

    runHook postBuild
  '';

  # The lists below have to match the source.
  doCheck = true;
  checkPhase = ''
    runHook preCheck

    python ${./check-names.py} \
      --presets ${lib.escapeShellArgs finalAttrs.passthru.presets} \
      --charsets ${lib.escapeShellArgs finalAttrs.passthru.charsets}

    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    install -Dm444 -t $out/share/consolefonts psfnova-*.psfu

    runHook postInstall
  '';

  passthru = {
    python = buildPackages.python3.withPackages (ps: [ ps.pillow ]);

    # These are here, and not read from the source, so that the module can
    # check its options without downloading it during evaluation.
    presets = [
      "cp437"
      "cp737"
      "cp775"
      "cp850"
      "cp852"
      "cp857"
      "cp858"
      "cp860"
      "cp861"
      "cp863"
      "cp865"
      "cp866"
      "cp869"
      "ruscii"
      "koi8_r"
      "koi8_u"
      "pan_latin"
      "greek+eastern_european"
    ];

    # Without the ones for which the font does not have all glyphs.
    charsets = [
      "ascii"
      "bios-graphics"
      "block-elements"
      "cp437"
      "cp737"
      "cp775"
      "cp850"
      "cp852"
      "cp855"
      "cp857"
      "cp858"
      "cp860"
      "cp861"
      "cp863"
      "cp865"
      "cp866"
      "cp869"
      "dec-special-graphics"
      "general-punctuation"
      "iso-8859-1"
      "iso-8859-10"
      "iso-8859-13"
      "iso-8859-14"
      "iso-8859-15"
      "iso-8859-16"
      "iso-8859-2"
      "iso-8859-3"
      "iso-8859-4"
      "iso-8859-5"
      "iso-8859-7"
      "iso-8859-9"
      "koi8_r"
      "koi8_u"
      "mac-cyrillic"
      "mac-greek"
      "mac-iceland"
      "mac-latin2"
      "mac-roman"
      "mac-turkish"
      "powerline"
      "ruscii"
      "windows-1250"
      "windows-1251"
      "windows-1252"
      "windows-1253"
      "windows-1254"
      "windows-1257"
    ];
  };

  meta = {
    description = "Bitmap font for the Linux console";
    homepage = "https://github.com/kugland/psfnova";
    license = lib.licenses.gpl2Plus;
    maintainers = [ lib.maintainers.kugland ];
    platforms = lib.platforms.linux;
  };
})
