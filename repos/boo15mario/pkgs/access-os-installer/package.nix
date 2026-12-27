{ lib
, rustPlatform
, fetchFromGitHub
, pkg-config
, gtk4
}:

rustPlatform.buildRustPackage rec {
  pname = "access-os-installer";
  version = "1.0.0";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "access-os-installer";
    rev = "b67951d86b6517c97b5d461cba595565e4e771dd";
    hash = "sha256-8NMsil7KDkwuTPWcPBr8ga8Szl2cWP2pattThaIQ+MM=";
  };

  cargoHash = "sha256-VRjMOgLqqEM4vqCh+Yj0zRggVwAE+ULZYLNjHzhhCXY=";

  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [
    gtk4
  ];

  meta = with lib; {
    description = "An accessible GTK4 based installer for access-OS";
    homepage = "https://github.com/Boo15mario/access-os-installer";
    license = licenses.mit;
    mainProgram = "access-os-installer";
  };
}
