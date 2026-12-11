{ lib
, appimageTools
, fetchurl
}:

let
  pname = "snapmaker-orca";
  version = "2.4.2";
  src = fetchurl {
    url = "https://github.com/Snapmaker/OrcaSlicer/releases/download/v${version}/Snapmaker_Orca_Linux_ubuntu_2404_V${version}.AppImage";
    hash = "sha256-qgoP1gP4BwkR7dY0ba/DiNr3Xh0/4Iz/j4yRDjbwe1g=";
  };
  # Same arguments wrapType2 extracts with, so both share one store path.
  contents = appimageTools.extract { inherit pname version src; };
in

appimageTools.wrapType2 {
  inherit pname version src;

  # Everything else the binary links against is in appimageTools' default
  # FHS environment already.
  extraPkgs = pkgs: [
    pkgs.glib-networking
    pkgs.webkitgtk_4_1
  ];

  # glib looks for gio modules under its own store path, which leaves
  # glib-networking's TLS backend invisible to the embedded webview.
  profile = "export GIO_EXTRA_MODULES=/usr/lib/gio/modules";

  extraInstallCommands = ''
    install -Dm444 ${contents}/Snapmaker_Orca.desktop -t $out/share/applications
    cp -r ${contents}/usr/share/icons $out/share/
    substituteInPlace $out/share/applications/Snapmaker_Orca.desktop \
      --replace-fail 'Exec=AppRun' 'Exec=${pname}'
  '';

  meta = with lib; {
    description = "Snapmaker's OrcaSlicer fork, the slicer for the Snapmaker U1";
    homepage = "https://github.com/Snapmaker/OrcaSlicer";
    license = licenses.agpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
  };
}
