{
  lib,
  buildNimPackage,
  fetchFromGitHub,
  openssl,
  mpv,
  nix-update-script,
}:

buildNimPackage (finalAttrs: {
  pname = "pnimrp";
  version = "0.3.1";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "antonl-dev";
    repo = "pnimrp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-d5nyqECLJGQIlemGKtrBw6NBsN40SwdFHycdJKkD6Kc=";
  };

  # fix: Error: unhandled exception: Failed to load quotes: $out/bin/assets/config/qoute.json [FileNotFoundError]
  # getAppDir() == "$out/bin"
  postPatch = ''
    assetsDir="share/pnimrp/assets"
    substituteInPlace src/utils/assetsfs.nim \
      --replace \
        'getAppDir() / "assets"' \
        '"'$out/$assetsDir'"'
  '';

  postInstall = ''
    mkdir -p $(dirname $out/$assetsDir)
    cp -r assets $out/$assetsDir
  '';

  buildInputs = [
    openssl
    mpv
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Poor Man's Radio Player: Scalably stream your fav radios at the comfort of your terminal. no bloat allowed";
    homepage = "https://github.com/antonl-dev/pnimrp";
    changelog = "https://github.com/antonl-dev/pnimrp/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mpl20;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "pnimrp";
    platforms = lib.platforms.all;
  };
})
