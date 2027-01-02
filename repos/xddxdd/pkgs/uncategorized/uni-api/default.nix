{
  fetchFromGitHub,
  lib,
  nix-update-script,
  pkg-config,
  rustPlatform,
  sqlite,
  zstd,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "uni-api";
  version = "1.7.276-unstable-2027-01-01";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "1e2602772415b02996254c4c4293040d459c8fdd";
    hash = "sha256-PCqv4m+FbYs3gZqAAqwvfDV8a3pyrb++t/TkqqTYMlk=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-FI4RM5grToFF7sjfHJcgZn1oCF4phy6O4LwU2HYYxM8=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [
    sqlite
    zstd
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };
  meta = {
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Unifies the management of LLM APIs across multiple backend services";
    homepage = "https://github.com/yym68686/uni-api";
    license = lib.licenses.unfree;
    mainProgram = "uni-api-front";
  };
})
