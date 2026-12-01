{
  inputs,
  hostRegistry,
  sshAlgorithms,
  ...
}:
let
  berk = inputs.self.nixosConfigurations.berk.config;
  inherit (berk.users) users groups;
  ssh = berk.services.openssh.settings;
in
assert berk.device == hostRegistry.byBackend.openbsd.berk.device;
assert berk.networking.hostName == "berk";
assert berk.programs.ssh.kexAlgorithms == sshAlgorithms.kexAlgorithms;
assert ssh.KexAlgorithms == sshAlgorithms.kexAlgorithms;
assert ssh.AuthenticationMethods == "publickey";
assert ssh.AllowAgentForwarding == "no";
assert ssh.AllowUsers == [ "iamanaws" ];
assert !ssh.PasswordAuthentication && !ssh.KbdInteractiveAuthentication;
assert ssh.PermitRootLogin == "no";
assert users.iamanaws.openssh.authorizedKeys.keys != [ ];
assert
  builtins.elem "iamanaws" groups.wheel.members && !(builtins.elem "bestie" groups.wheel.members);
assert !(builtins.elem "fish" ssh.AllowUsers || builtins.elem "fish" groups.wheel.members);
assert users.fish.isNormalUser && users.fish.home == "/home/fish";
assert users.root.initialHashedPassword == "*";
assert users.root.hashedPasswordFile != null;
assert !berk.users.mutableUsers && !(users ? bestie);
true
