{ inputs, hostRegistry, ... }:
let
  berk = inputs.self.nixosConfigurations.berk.config;
  inherit (berk.users) users groups;
  ssh = berk.services.openssh.settings;
in
assert berk.device == hostRegistry.byBackend.openbsd.berk.device;
assert berk.networking.hostName == "berk";
assert builtins.elem "iamanaws" ssh.AllowUsers && builtins.elem "bestie" ssh.AllowUsers;
assert ssh.PasswordAuthentication && ssh.PermitRootLogin == "no";
assert users.iamanaws.openssh.authorizedKeys.keys != [ ];
assert builtins.elem "iamanaws" groups.wheel.members && builtins.elem "bestie" groups.wheel.members;
assert !(builtins.elem "fish" ssh.AllowUsers || builtins.elem "fish" groups.wheel.members);
assert users.fish.isNormalUser && users.fish.home == "/home/fish";
assert users.root.initialHashedPassword == "*";
assert users.root.hashedPasswordFile != null;
assert users.bestie.initialHashedPassword == "*" && users.bestie.hashedPasswordFile == null;
true
