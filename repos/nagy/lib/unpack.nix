{
  pkgs,
}:

{
  unpackFile =
    { src }:
    pkgs.stdenv.mkDerivation {
      name = "unpacked";
      inherit src;
      nativeBuildInputs = [ pkgs.unzip ];
      sourceRoot = ".";
      buildPhase = ''
        runHook preBuild

        mkdir -- $out
        mv -v -- ./* $out/

        runHook postBuild
      '';

      preferLocalBuild = true;
      allowSubstitutes = false;
    };

  # Opt-in parallel extraction with ripunzip. Not the default because it is
  # not a faithful drop-in for unzip yet:
  # - symlinks are extracted as plain files containing the target path
  #   (https://github.com/GoogleChrome/ripunzip/pull/113)
  # - directory entries without owner-execute bits can fail extraction
  # - archive mtimes are not preserved
  # - upstream has spurious concurrency failures in CI
  #   (https://github.com/GoogleChrome/ripunzip/issues/74)
  unpackFileRipunzip =
    { src }:
    pkgs.stdenv.mkDerivation {
      name = "unpacked";
      inherit src;
      nativeBuildInputs = [ pkgs.ripunzip ];
      sourceRoot = ".";
      buildPhase = ''
        runHook preBuild

        mkdir -- $out
        mv -v -- ./* $out/

        runHook postBuild
      '';

      preferLocalBuild = true;
      allowSubstitutes = false;
    };
}
