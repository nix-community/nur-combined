{
  lib,
  runCommand,
  python3,
  tmux,
  mosh,
  ncurses,
  kdePackages,
  fuzz ? 20,
}:
let
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      (lib.fileset.fileFilter (f: f.hasExt "py") ./.)
      ./tmux.conf
    ];
  };
  # what Konsole receives when the scenarios run directly, under tmux, under mosh and under both
  captures =
    runCommand "osc8-links-captures"
      {
        nativeBuildInputs = [
          python3
          tmux
          mosh
        ];
      }
      ''
        export HOME=$TMPDIR TERMINFO_DIRS=${ncurses}/share/terminfo
        python3 ${src}/harness.py $out --fuzz ${toString fuzz}
      '';
  tests = kdePackages.konsole.osc8tests;
in
runCommand "osc8-links" { passthru = { inherit captures; }; } ''
  export HOME=$TMPDIR QT_QPA_PLATFORM=offscreen OSC8_REPLAY_DIR=${captures}
  export QT_PLUGIN_PATH=${kdePackages.qtbase}/${kdePackages.qtbase.qtPluginPrefix}
  ${tests}/bin/Osc8StreamTest
  ${tests}/bin/Osc8ReplayTest
  mkdir $out
  ln -s ${captures} $out/captures
''
