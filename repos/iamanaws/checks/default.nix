{
  pkgs,
  inputs,
  hostRegistry,
}:
let
  inherit (pkgs) lib;
  inherit (pkgs.stdenv) hostPlatform;
  inherit (inputs) self;
  hosts = lib.filter (host: host.device.system == hostPlatform.system) hostRegistry.all;
  launchers = self.apps.${hostPlatform.system};

  # Evaluate systems and standalone homes without building their closures.
  checkHost =
    host:
    let
      system =
        if host.hostConfig.isDarwin then
          self.darwinConfigurations.${host.name}
        else
          self.nixosConfigurations.${host.name};
      toplevel = if host.hostConfig.isDarwin then system.system else system.config.system.build.toplevel;
      identity = config: { inherit (config.home) username homeDirectory; };
      checkHome =
        user:
        let
          name = "${user.name}@${host.name}";
          standalone = self.homeConfigurations.${name};
          integrated = system.config.home-manager.users.${user.name};
        in
        assert lib.assertMsg (
          identity standalone.config == identity integrated
        ) "Standalone and integrated Home Manager identities differ for ${name}";
        assert
          !host.hostConfig.hyprland
          || integrated.programs.bash.profileExtra == standalone.config.programs.bash.profileExtra;
        standalone;
      homes = map checkHome (lib.filter (user: user.homeManager.enable) host.users);
      login =
        home:
        let
          profile = home.config.programs.bash.profileExtra;
          expected = if home.config.wayland.windowManager.hyprland.enable then "hyprland" else "shell";
        in
        "bash ${./hyprland-login.sh} ${pkgs.writeText "login.sh" profile} ${expected}";
    in
    lib.nameValuePair "hosts-${host.name}" (
      assert builtins.deepSeq (
        [ toplevel.drvPath ] ++ map (home: home.activationPackage.drvPath) homes
      ) true;
      pkgs.runCommand "hosts-${host.name}" { } ''
        ${lib.optionalString host.hostConfig.hyprland (lib.concatMapStringsSep "\n" login homes)}
        touch "$out"
      ''
    );
in
lib.listToAttrs (map checkHost hosts)
// {
  home-cursor-agent = import ./cursor-agent.nix { inherit inputs lib pkgs; };
}
// lib.optionalAttrs (launchers != { }) {
  # Evaluate the actual launchers, once on each supported host platform.
  vm-launchers =
    assert builtins.deepSeq launchers true;
    pkgs.runCommand "vm-launchers" { } "touch $out";
}
// lib.optionalAttrs hostPlatform.isLinux {
  linux = import ./linux.nix { inherit pkgs self; };
  openssh = import ./openssh.nix { inherit pkgs self; };
  dunst = import ./dunst.nix { inherit pkgs self; };
}
