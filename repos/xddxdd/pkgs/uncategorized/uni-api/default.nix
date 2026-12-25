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
  version = "1.7.276-unstable-2026-12-24";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "b8610531f624d2508c0025e3819166410d392aa1";
    hash = "sha256-kVYzYOxihEltkVtU+tFFIxNapZ+IF1m1c0GkdSjAzP8=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-VnaMpfcKIaFHZK9KLeUrD4PAxfTZzBD2HHSwbYut3U8=";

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
