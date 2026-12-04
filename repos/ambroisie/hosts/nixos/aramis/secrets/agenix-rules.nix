# Host-specific secrets
let
  keys = import ../../../../keys;

  all = [
    # Host key
    keys.hosts.aramis
    # Allow me to modify the secrets anywhere
    keys.users.ambroisie
  ];
in
{
  "wireguard/private-key.age".publicKeys = all;
}
