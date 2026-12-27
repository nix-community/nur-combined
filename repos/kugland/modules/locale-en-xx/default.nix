# Adds Xyne's en_XX.UTF-8@POSIX to the system's locale archive.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.i18n.locale-en-xx;
  inherit (config.i18n) supportedLocales;

  name = "en_XX.UTF-8@POSIX";
  source = pkgs.callPackage ../../pkgs/locale-en-xx { };

  # glibcLocales only builds the locales that glibc itself lists, and fails if
  # asked for any other. NixOS adds i18n.defaultLocale and the like to
  # supportedLocales, so en_XX has to be taken out of there.
  base = pkgs.glibcLocales.override {
    allLocales = lib.elem "all" supportedLocales;
    locales = lib.remove "${name}/UTF-8" supportedLocales;
  };

  inherit (pkgs.buildPackages) glibc;

  # Home Manager reads the version to choose the name of LOCALE_ARCHIVE_*.
  glibcLocales =
    pkgs.runCommand "glibc-locales-en-xx-${base.version}"
      {
        inherit (base) version meta;
        nativeBuildInputs = [ (lib.getBin glibc) ];
      }
      ''
        # localedef always writes to <prefix>/<its own glibc>/lib/locale.
        dir=$TMPDIR/prefix${glibc.out}/lib/locale
        install -Dm644 ${base}/lib/locale/locale-archive "$dir/locale-archive"

        # The locale copies parts of en_US and i18n, which are in glibc.
        I18NPATH=${glibc.out}/share/i18n localedef --prefix="$TMPDIR/prefix" \
          -i ${source}/share/i18n/locales/en_XX@POSIX -f UTF-8 ${name}

        install -Dm444 -t $out/lib/locale "$dir/locale-archive"

        # A locale that cannot be loaded silently becomes C.
        export LOCALE_ARCHIVE=$out/lib/locale/locale-archive
        test "$(LC_ALL=${name} locale d_fmt charmap)" = $'%F\nUTF-8'
      '';
in
{
  options.i18n.locale-en-xx.enable = lib.mkEnableOption "the ${name} locale";

  config = lib.mkIf cfg.enable {
    i18n = { inherit glibcLocales; };
  };
}
