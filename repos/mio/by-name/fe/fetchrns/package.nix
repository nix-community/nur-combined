# Fetcher for git repositories served over Reticulum (rngit / git-remote-rns).
#
# Smuggled into this repository as a nixpkgs-style fixed-output fetcher: Nixpkgs
# has no Reticulum fetcher, and Nix's built-in fetchers cannot speak rns://.
# It uses the `git-remote-rns` remote helper shipped by the `rns` Python package.
#
# The Reticulum network has no built-in routing table. By default the fetcher
# starts with a temporary config that lists public TCP bootstrap nodes. Pass
# `reticulumConfig` to use a specific Reticulum config file or directory
# instead. `rev` must be a git ref understood by the remote (a tag, branch or
# `refs/...`); rngit does not accept a bare commit hash in fetch requests.
{
  lib,
  stdenvNoCC,
  git,
  cacert,
  coreutils,
  gnutar,
  python3Packages,
}:

let
  defaultInterfaces = [
    {
      name = "RMAP";
      host = "rmap.world";
      port = 4242;
    }
    {
      name = "SimplyEquipped";
      host = "rns.simplyequipped.com";
      port = 4242;
    }
    {
      name = "WD6";
      host = "rns.wd6.net";
      port = 4242;
    }
    {
      name = "MichMesh";
      host = "rns.michmesh.net";
      port = 7822;
    }
    {
      name = "Septal";
      host = "rns.septal.net";
      port = 4242;
    }
    {
      name = "RatspeakRuby";
      host = "1.ratspeak.org";
      port = 4141;
    }
    {
      name = "RatspeakEmerald";
      host = "2.ratspeak.org";
      port = 4242;
    }
    {
      name = "RatspeakDiamond";
      host = "3.ratspeak.org";
      port = 4343;
    }
  ];

  interfacesToConfig =
    interfaces:
    lib.concatMapStringsSep "\n" (
      iface:
      "  [[${iface.name}]]\n"
      + "    type = TCPClientInterface\n"
      + "    enabled = yes\n"
      + "    target_host = ${iface.host}\n"
      + "    target_port = ${toString iface.port}"
    ) interfaces;

  configHeader =
    "[reticulum]\n"
    + "  enable_transport = False\n"
    + "  share_instance = No\n\n"
    + "[logging]\n"
    + "  loglevel = 4\n\n"
    + "[interfaces]";

  configTextFor = interfaces: configHeader + "\n" + interfacesToConfig interfaces;
in
lib.extendMkDerivation {
  constructDrv = stdenvNoCC.mkDerivation;
  excludeDrvArgNames = [
    "sha256"
    "derivationArgs"
  ];
  inheritFunctionArgs = false;

  extendDrvArgs =
    finalAttrs:
    lib.fetchers.withNormalizedHash { } (
      {
        url,
        rev ? "HEAD",
        tag ? null,
        name ? "source",
        outputHash ? lib.fakeHash,
        outputHashAlgo ? null,
        reticulumConfig ? null,
        interfaces ? defaultInterfaces,
        attempts ? 10,
        timeout ? 900,
        preferLocalBuild ? true,
        postFetch ? "",
        passthru ? { },
        meta ? { },
        derivationArgs ? { },
        ...
      }@args:

      if tag != null && rev != "HEAD" then
        throw "fetchrns requires either `rev` or `tag`, not both"
      else if !(lib.hasPrefix "rns://" url) then
        throw "fetchrns supports only rns:// URLs, got: ${url}"
      else
        derivationArgs
        // {
          __structuredAttrs = true;
          inherit name;

          builder = ./builder.sh;
          nativeBuildInputs = [
            git
            cacert
            coreutils
            gnutar
            python3Packages.rns
          ];

          strictDeps = true;
          inherit preferLocalBuild;

          inherit
            url
            postFetch
            ;

          rev = if tag != null then "refs/tags/${tag}" else rev;

          fetchAttempts = toString attempts;
          fetchTimeout = toString timeout;
          certFile = "${cacert}/etc/ssl/certs/ca-bundle.crt";

          reticulumConfigPath = if reticulumConfig == null then "" else toString reticulumConfig;
          reticulumConfigText = configTextFor interfaces;

          outputHash = outputHash;
          outputHashAlgo = outputHashAlgo;
          outputHashMode = "recursive";

          impureEnvVars = lib.fetchers.proxyImpureEnvVars;
          inherit meta passthru;
        }
    );
}
