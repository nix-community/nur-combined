{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
  pkg-config,
  openssl,
  makeBinaryWrapper,
  mpv,
  yt-dlp,
}:
rustPlatform.buildRustPackage rec {
  pname = "bilibili-tui";
  version = "1.1.0";
  src = fetchFromGitHub {
    owner = "MareDevi";
    repo = "bilibili-tui";
    tag = "v${version}";
    hash = "sha256-K9l+ScWACmlaWaQS1dDs9ia5lHVLZ/GssqttTyla91Q=";
  };

  doCheck = false; # testing requires network

  nativeBuildInputs = [
    pkg-config
    makeBinaryWrapper
  ];
  buildInputs = [ openssl ];

  postInstall = ''
    wrapProgram $(realpath "$out/bin/bilibili-tui") \
      --prefix PATH : ${
        lib.makeBinPath [
          mpv
          yt-dlp
        ]
      }
  '';
  cargoHash = "sha256-F5zxa4euSZUnLBNvtyct3aHKNyWTig9k7diNG52zEw0=";

  passthru.updateScript = nix-update-script { };

  meta = {
    changelog = "https://github.com/MareDevi/bilibili-tui/releases/tag/v${version}";
    description = "TUI client for bilibili";
    homepage = "https://github.com/MareDevi/bilibili-tui";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}
