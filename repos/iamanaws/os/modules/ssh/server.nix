let
  algorithms = import ./algorithms.nix;
in
{
  services.openssh.settings = {
    PermitRootLogin = "no";
    PasswordAuthentication = false;
    KbdInteractiveAuthentication = false;
    X11Forwarding = false;

    AllowTcpForwarding = "yes";
    AllowAgentForwarding = "no";
    AllowStreamLocalForwarding = "no";
    AuthenticationMethods = "publickey";

    Ciphers = algorithms.ciphers;
    KexAlgorithms = algorithms.kexAlgorithms;
    Macs = algorithms.macs;
    HostKeyAlgorithms = builtins.concatStringsSep "," algorithms.keyAlgorithms;
    PubkeyAcceptedAlgorithms = builtins.concatStringsSep "," algorithms.keyAlgorithms;
  };
}
