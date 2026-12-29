{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  aws-lc,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "telemt";
  version = "3.5.18";

  src = fetchFromGitHub {
    owner = "telemt";
    repo = "telemt";
    rev = finalAttrs.version;
    hash = "sha256-rrAwiJ3nBdUbDIZYhGtpKMwlgem/4JjvErtnDCDoO4U=";
  };

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [ aws-lc ];

  cargoHash = "sha256-MlD4rVP6U741edk7PAZeRJ4zw8lqQyvwIso/yD1RL/E=";

  doCheck = false;

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "MTProxy for Telegram on Rust + Tokio";
    homepage = "https://github.com/telemt/telemt";
    license = licenses.unfree;
    mainProgram = "telemt";
    maintainers = with maintainers; [ ataraxiasjel ];
    platforms = platforms.linux;
  };
})
