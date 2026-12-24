{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:
rustPlatform.buildRustPackage rec {
  pname = "herdr-annotate-native";
  version = "0.24.0";

  src = fetchFromGitHub {
    owner = "plannotator";
    repo = "herdr-annotate";
    rev = "fc658b97dba44a19057b00a9dd2d10a9147e6522";
    hash = "sha256-7w+K37KDUEOS2mPinOa2NdJjWlMJN7LcJCaYAjbxG84=";
  };

  sourceRoot = "source/rust";
  cargoHash = "sha256-zWXvnpw83Uhra0PrZWuPHvM+nYu0V5UhZbtCgL3HjqM=";

  postInstall = ''
    mv $out/bin/herdr-annotate $out/bin/herdr-annotate.exe
  '';

  meta = {
    description = "Native Herdr terminal annotation runtime";
    homepage = "https://github.com/plannotator/herdr-annotate";
    license = lib.licenses.mit;
    mainProgram = "herdr-annotate.exe";
    platforms = lib.platforms.linux;
  };
}
