{
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:
mkPiExtension (finalAttrs: {
  pname = "pi-web-access";
  version = "0.49.0";

  src = fetchFromGitHub {
    owner = "nicobailon";
    repo = "pi-web-access";
    tag = "v${finalAttrs.version}";
    hash = "sha256-9ObBLnQFzfvq/3s27RGeW+VXwaK5x5Sz9wI8ihLWpRw=";
  };

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-AwJEcCBIUnJqOQ2D7YfrmB2F+V4hxFRyR9/LC4KWtJc=";

  # allegedly, pi loads index.ts and jit's it _at runtime_. or, i can patch it to load the compiled (dist) version.
  # postPatch = ''
  #   substituteInPlace package.json \
  #     --replace-fail '"./index.ts"' '"./dist"'
  # '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Pi extension for web search, URL fetching, GitHub repo cloning, PDF extraction, and YouTube video understanding";
    homepage = "https://github.com/nicobailon/pi-web-access";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
    platforms = lib.platforms.linux;
  };
})
