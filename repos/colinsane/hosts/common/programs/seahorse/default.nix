{ ... }:
{
  sane.programs.seahorse = {
    # seahorse: dump gnome-keyring secrets.
    buildCost = 1;
    # N.B. it can lso manage ~/.ssh keys, but i explicitly don't add those to the sandbox for now.
    sandbox.whitelistDbus.user = true; # TODO: reduce
    sandbox.whitelistWayland = true;
  };
}
