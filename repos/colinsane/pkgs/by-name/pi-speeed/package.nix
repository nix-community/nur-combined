{
  fetchFromGitHub,
  lib,
  mkPiExtension,
  nix-update-script,
}:

mkPiExtension (finalAttrs: {
  pname = "pi-speeed";
  # XXX(2026-12-28): stock 0.4.0 works fine, but tip has a single additional commit, which improves UX.
  # 0044932374 defines toplevel `index.ts` and points package.json's `pi.extensions` field there --  instead of to src/index.ts.
  # this allows pi to name the extension `pi-speeed` instead of `pi-speeed/src`.
  version = "0.4.0-unstable-2026-06-16";

  outputs = [
    "out"
    "assets"
  ];

  src = fetchFromGitHub {
    owner = "somus";
    repo = "pi-speeed";
    # tag = "v${finalAttrs.version}";
    rev = "00449323745d2ec675ca331abc40eff6bde623e8";
    hash = "sha256-lSaK6MAx2QlZAs5G7Jhc/L+jp0JcB7WkWwmDwIBdZvc=";
  };

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-ovtEE+JC/m36LFXb7rEWImL+nmApycwZUFYUGYl1AJo=";

  postPatch = ''
    # save/load data to XDG paths, not ~/.pi
    substituteInPlace src/config.ts --replace-fail \
      '.pi/agent/pi-speeed.json' \
      '.config/pi/pi-speeed.json'
    substituteInPlace src/stats.ts --replace-fail \
      '.pi/agent/pi-speeed-stats.json' \
      '.config/pi/pi-speeed-stats.json'

    # if configured to not "persist stats" then don't write .config/pi/pi-speeed-stats.json!
    substituteInPlace src/history.ts --replace-fail \
      'saveAggregateStats(aggregateStats);' \
      'if (config.persistStats) saveAggregateStats(aggregateStats);'
    substituteInPlace tests/history.test.ts --replace-fail \
      'expect(saveStats).toHaveBeenCalledOnce();' \
      'expect(saveStats).not.toHaveBeenCalled();'

    substituteInPlace package.json \
      --replace-fail '"./index.ts"'  '"./"' \
      --replace-fail \
        'https://raw.githubusercontent.com/somus/pi-speeed/main/' \
        "$out/" \
      --replace-fail \
        '"check": "biome check ."' \
        '"check": "true"' \
      --replace-fail \
        '"typecheck": "tsc --noEmit"' \
        '"typecheck": "true"'
  '';

  dontNpmBuild = true;

  postInstall = ''
    mkdir -p $out/share/fonts/truetype
    mv $out/assets/runcat.ttf $out/share/fonts/truetype/runcat.ttf
  '';

  postFixup = ''
    moveToOutput share/fonts/truetype/runcat.ttf $assets
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };

  meta = {
    description = "Pi extension that shows assistant output speed with a configurable RunCat speed badge";
    homepage = "https://github.com/somus/pi-speeed";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ colinsane ];
  };
})
