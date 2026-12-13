{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  gettext,
  desktop-file-utils,
  appstream,
  wrapGAppsHook4,
  glib,
  gtk4,
  libadwaita,
  python3Packages,
  runCommand,
  writeText,
  nix-update-script,
}:

stdenv.mkDerivation (
  finalAttrs:
  let
    mimeIts = writeText "mime-info.its" ''
      <?xml version="1.0"?>
      <its:rules xmlns:its="http://www.w3.org/2005/11/its" version="2.0">
        <its:translateRule selector="/mime-info" translate="no"/>
        <its:translateRule selector="//comment" translate="yes"/>
      </its:rules>
    '';

    mimeLoc = writeText "mime-info.loc" ''
      <?xml version="1.0"?>
      <locatingRules>
        <locatingRule name="mime-info" pattern="*.Mime.xml">
          <documentRule localName="mime-info" target="mime-info.its"/>
        </locatingRule>
      </locatingRules>
    '';

    gettextDatadir = runCommand "savedesktop-gettext-its" { } ''
      mkdir -p $out/its
      cp ${mimeIts} $out/its/mime-info.its
      cp ${mimeLoc} $out/its/mime-info.loc
    '';
  in
  {
    pname = "savedesktop";
    version = "4.2";

    src = fetchFromGitHub {
      owner = "vikdevelop";
      repo = "SaveDesktop";
      tag = finalAttrs.version;
      hash = "sha256-U+DHST2DWkhruBbWNMyF6QPQ4hMe9sfoOsQorT13l+I=";
    };

    nativeBuildInputs = [
      meson
      ninja
      pkg-config
      gettext
      desktop-file-utils
      appstream
      wrapGAppsHook4
      python3Packages.wrapPython
    ];

    buildInputs = [
      glib
      gtk4
      libadwaita
      python3Packages.pygobject3
    ];

    pythonPath = [ python3Packages.pygobject3 ];

    preBuild = ''
      export GETTEXTDATADIRS=${gettextDatadir}
    '';

    postFixup = ''
      wrapProgram $out/bin/savedesktop \
        --prefix PYTHONPATH : "${python3Packages.pygobject3}/${python3Packages.python.sitePackages}"
    '';

    passthru.updateScript = nix-update-script { };

    meta = {
      description = "Save and restore your Linux desktop configuration";
      homepage = "https://github.com/vikdevelop/SaveDesktop";
      changelog = "https://github.com/vikdevelop/SaveDesktop/releases/tag/${finalAttrs.version}";
      license = lib.licenses.gpl3Only;
      mainProgram = "savedesktop";
      platforms = lib.platforms.linux;
      sourceProvenance = with lib.sourceTypes; [ fromSource ];
      maintainers = with lib.maintainers; [ MCSeekeri ];
    };
  }
)
