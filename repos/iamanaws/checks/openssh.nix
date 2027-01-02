{ pkgs, self }:
let
  inherit (pkgs) lib;
  inherit (self.nixosConfigurations)
    goliath
    alpha
    berk
    ;
  client = goliath.config;
  clientConfig = pkgs.writeText "ssh-client-config" client.environment.etc."ssh/ssh_config".text;
  proxy = "${client.systemd.package}/lib/systemd/ssh_config.d/20-systemd-ssh-proxy.conf";
  server = alpha.extendModules { modules = [ { services.openssh.package = pkgs.openssh; } ]; };
  serverConfig = server.config.environment.etc."ssh/sshd_config".source;
  policy = import ../os/modules/ssh/algorithms.nix;
  csv = lib.concatStringsSep ",";
  keyOnly =
    host:
    let
      ssh = host.config.services.openssh.settings;
    in
    ssh.AuthenticationMethods == "publickey"
    && ssh.PermitRootLogin == "no"
    && !ssh.PasswordAuthentication
    && !ssh.KbdInteractiveAuthentication
    && host.config.users.users.iamanaws.openssh.authorizedKeys.keys != [ ];
in
assert lib.all keyOnly [
  alpha
  berk
];
assert berk.config.services.openssh.settings.AllowUsers == [ "iamanaws" ];
assert !lib.elem "fish" berk.config.users.groups.wheel.members;
assert berk.config.services.openssh.settings.KexAlgorithms == policy.kexAlgorithms;
pkgs.runCommand "openssh" { nativeBuildInputs = [ pkgs.openssh ]; } ''
  cp ${clientConfig} ssh_config
  ${lib.optionalString client.programs.ssh.systemd-ssh-proxy.enable ''
    # OpenSSH checks ownership of included files, including in the sandbox.
    cp ${proxy} systemd-ssh-proxy.conf
    chmod u+w ssh_config
    substituteInPlace ssh_config --replace-fail ${proxy} "$PWD/systemd-ssh-proxy.conf"
  ''}
  ssh -G -T -F ssh_config policy-check.invalid > client
  ssh-keygen -q -t ed25519 -N "" -f host_key
  sshd -T -f ${serverConfig} -h "$PWD/host_key" > sshd-config
  # ssh -G lowercases option names, sshd -T preserves their case.
  awk '{$1 = tolower($1); print}' sshd-config > server

  # Check the effective allowlists after includes, defaults and algorithm expansion.
  for config in client server; do
    grep -Fx "kexalgorithms ${csv policy.kexAlgorithms}" "$config"
    grep -Fx "ciphers ${csv policy.ciphers}" "$config"
    grep -Fx "macs ${csv policy.macs}" "$config"
    grep -Fx "hostkeyalgorithms ${csv policy.keyAlgorithms}" "$config"
    grep -Fx "pubkeyacceptedalgorithms ${csv policy.keyAlgorithms}" "$config"
  done
  grep -Fx 'port 3939' server
  grep -Fx 'authenticationmethods publickey' server
  grep -Fx 'permitrootlogin no' server
  grep -Fx 'passwordauthentication no' server
  grep -Fx 'kbdinteractiveauthentication no' server
  touch "$out"
''
