{
  lib,
  fetchFromGitHub,
  hyprlandPlugins,
  hyprland,
  cmake,
  speechd,
}:

hyprlandPlugins.mkHyprlandPlugin {
  pluginName = "hypr-access-announcer";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "hypr-access";
    rev = "e571c3fb75f19dd430dd8f55cb5fb8ec343c92ba";
    hash = "sha256-dKZ96QVAZsEbkaqPhtpflSlPDriUaIX/jnmsxr1GArA=";
  };

  nativeBuildInputs = [ cmake ];

  # speechd is speech-dispatcher: provides libspeechd for the
  # announcer's persistent-connection backend and spd-say for the
  # spawn backend. The build works without it too (the CMake step
  # treats libspeechd as optional); it is included so the package
  # exercises the full feature set, mirroring the hypr-access flake.
  buildInputs = [ speechd ];

  # The repo's test tools (loader harness + header-hash probe) are
  # wired into CTest upstream; run them as the package check.
  doCheck = true;

  meta = {
    description = "Hyprland plugin that speaks window focus changes and workspace switches through speech-dispatcher";
    homepage = "https://github.com/Boo15mario/hypr-access";
    license = lib.licenses.bsd3;
    platforms = lib.platforms.linux;
    # The plugin targets the Hyprland 0.57.2 headers exactly (the
    # loader's header hash makes anything else unloadable, and the
    # sources use 0.57-era headers such as src/event/EventBus.hpp).
    # This repo's own flake.lock still pins a nixpkgs with Hyprland
    # 0.53.1, so in that context the package is marked broken rather
    # than failing to compile; consumers on the current stack
    # (nix-config, whose nixpkgs carries 0.57.2) build it normally.
    broken = !(lib.versionAtLeast hyprland.version "0.57");
  };
}
