{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  zip,
  nodejs,
  nix-update,
  writeShellApplication,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "unhook-firefox";
  version = "1.6";

  extid = "@unhookng";

  src = fetchFromGitHub {
    owner = "TheArchons";
    repo = "unhookng";
    tag = "v${finalAttrs.version}";
    hash = "sha256-uNWki72RTjGUD+KUR+aF1umOYxZhDZpe6E7DUCEqZF4=";
  };

  patches = [
    ./0001-avoid-home-feed-flash.patch
  ];

  nativeBuildInputs = [ zip ];

  buildPhase = ''
    runHook preBuild
    bash ./release.sh
    runHook postBuild
  '';

  doCheck = true;
  nativeCheckInputs = [ nodejs ];

  checkPhase = ''
    runHook preCheck
    node ${./test-early-hide.cjs}
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    install -Dm644 unhook.zip "$out/${finalAttrs.extid}.xpi"
    ln -s "${finalAttrs.extid}.xpi" "$out/unhook.xpi"

    runHook postInstall
  '';

  passthru = {
    inherit (finalAttrs) extid;
    updateScript = writeShellApplication {
      name = "update-unhook-firefox";
      runtimeInputs = [ nix-update ];
      text = ''
        exec nix-update --flake unhook-firefox "$@"
      '';
    };
  };

  meta = {
    changelog = "https://github.com/TheArchons/unhookng/releases/tag/v${finalAttrs.version}";
    description = "Unhook NG Firefox add-on — remove YouTube distractions";
    homepage = "https://github.com/TheArchons/unhookng";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.all;
  };
})
