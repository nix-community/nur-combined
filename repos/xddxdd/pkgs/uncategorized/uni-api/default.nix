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
  version = "1.7.276-unstable-2026-12-10";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "aed16d99b8a707066c011ac7a94aae5cbd05405f";
    hash = "sha256-1K1OOvapaqP03EIRqKTP4HfzUjwejrj+C0dj4DBvX7E=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-1xW50BFTGGTR6CWpaVmjxcQOtikgMTtNdpK6Krl1zYE=";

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
