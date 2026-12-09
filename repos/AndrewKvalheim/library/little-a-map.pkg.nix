{ fetchFromCodeberg
, lib
, nix-update-script
, rustPlatform
, versionCheckHook

  # Dependencies
, cmake
, pkg-config
, zstd
}:

let
  inherit (lib) licenses;
in
rustPlatform.buildRustPackage (little-a-map: {
  pname = "little-a-map";
  version = "0.13.13";
  meta = {
    description = "Compositor of player-created Minecraft map items";
    homepage = "https://codeberg.org/AndrewKvalheim/little-a-map";
    license = licenses.gpl3;
    mainProgram = "little-a-map";
  };

  passthru.updateScript = nix-update-script { };

  src = fetchFromCodeberg {
    owner = "AndrewKvalheim";
    repo = "little-a-map";
    rev = "refs/tags/v${little-a-map.version}";
    hash = "sha256-Lc+pQi6jQxPBwUZ3/942vqjZsJHhm8i5TD8GdyjVXsU=";
  };

  cargoHash = "sha256-eWDLWOqHhI5wnOYUlmljU96WrHIff+5kpYrqc//y3K8=";

  nativeBuildInputs = [ cmake pkg-config ];
  buildInputs = [ zstd ];

  preCheck = ''
    export TEST_OUTPUT_PATH="$TMPDIR"
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];
})
