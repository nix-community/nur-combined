{
  # keep-sorted start
  callPackage,
  fetchurl,
  go-toml,
  iosevka,
  lib,
  nerd-font-patcher,
  python3,
  runCommand,
  stdenvNoCC,
  # keep-sorted end
}: let
  inherit (builtins) replaceStrings;
  inherit (lib) escapeShellArg;

  # The Ioskeley Mono release whose build plan this font customises.
  version = "2.2.0";

  set = "IoskeleyMonoCustomTerm";
  family = "Ioskeley Mono Custom Term";
  # nixpkgs' iosevka builds the plan named after its pname, "Iosevka${set}".
  planName = "Iosevka${set}";

  # A github.com URL, so nix-update can find the release and bump it.
  upstreamPlan = fetchurl {
    url = "https://github.com/ahatem/IoskeleyMono/raw/refs/tags/v${version}/private-build-plans.toml";
    hash = "sha256-q1pLfZK28yR5wegt6YeivsXtf6SLVum23iEj94WAQfw=";
  };

  buildPlan =
    runCommand "ioskeley-mono-custom-build-plan.toml" {
      nativeBuildInputs = [go-toml python3];
    } ''
      python ${./build-plan.py} ${upstreamPlan} \
        --plan-name ${escapeShellArg planName} \
        --family ${escapeShellArg family} \
        | jsontoml -use-json-number > "$out"
    '';

  customFont =
    (iosevka.override {
      inherit set;
      # A store path, which iosevka copies in as private-build-plans.toml.
      privateBuildPlan = "${buildPlan}";
    }).overrideAttrs (old: {
      # nixpkgs passed --targets to npm itself, which newer npm rejects as an
      # unknown flag. A no-op once the channels carry NixOS/nixpkgs#607305.
      buildPhase =
        replaceStrings
        [''--targets ttf::"$pname" --'']
        [''-- ttf::"$pname"'']
        old.buildPhase;
    });

  nerdFont = stdenvNoCC.mkDerivation {
    pname = "ioskeley-mono-custom-term-nf";
    inherit (customFont) version meta;

    src = customFont;
    dontUnpack = true;
    dontBuild = true;

    nativeBuildInputs = [nerd-font-patcher];

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/share/fonts/truetype"
      for font in "$src"/share/fonts/truetype/*.ttf; do
        nerd-font-patcher "$font" --complete --careful --mono --outputdir "$out/share/fonts/truetype"
      done
      runHook postInstall
    '';
  };

  noLigatures = callPackage ../ioskeley-mono-term-nl-nf {
    ioskeley-mono.term-nf = nerdFont;
    familyName = set;
    spacedFamilyName = family;
  };
in
  stdenvNoCC.mkDerivation {
    pname = "ioskeley-mono-custom-term-nl-nf";
    inherit version;

    # Only nix-update reads this; the font itself is built from noLigatures.
    src = upstreamPlan;
    dontUnpack = true;
    dontBuild = true;

    nativeBuildInputs = [(python3.withPackages (ps: [ps.fonttools]))];

    installPhase = ''
      runHook preInstall
      python ${./connect-meter.py} ${noLigatures} "$out"
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      python ${./connect-meter.py} --check ${noLigatures} "$out"
      runHook postInstallCheck
    '';

    passthru = {inherit buildPlan;};

    meta =
      noLigatures.meta
      // {
        description = "Ioskeley Mono Custom Term Nerd Font without ligatures, tuned for rounder brackets, a lower caret, tighter operator centring and continuous meter squares";
      };
  }
