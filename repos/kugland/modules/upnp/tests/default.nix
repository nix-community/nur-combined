# systemd ignores settings that it does not know or cannot parse, so only
# systemd itself can tell whether the units do what they say.
{ pkgs }:
let
  inherit (pkgs) lib;

  # systemd reads the dash in an instance name as an escaped slash.
  ifaces = [
    "eth0"
    "br-lan"
  ];

  inherit
    (import "${pkgs.path}/nixos/lib/eval-config.nix" {
      system = null;
      modules = [
        ../.
        {
          nixpkgs.pkgs = pkgs;
          system.stateVersion = lib.trivial.release;
          networking.upnp.forward = {
            inherit ifaces;
            tcpPorts = [ 22000 ];
            udpPorts = [ 21027 ];
          };
        }
      ];
    })
    config
    ;
in
{
  upnp-units =
    pkgs.runCommand "upnp-units-check"
      {
        nativeBuildInputs = [ pkgs.systemd ];
        SYSTEMD_UNIT_PATH = config.environment.etc."systemd/system".source;
      }
      ''
        fail() { echo "FAIL: $*" >&2; exit 1; }
        # The system manager needs /run/systemd, which the sandbox does not have.
        # The user manager parses the units just the same.
        export HOME=$TMPDIR XDG_RUNTIME_DIR=$TMPDIR

        for iface in ${lib.escapeShellArgs ifaces}; do
          unit="upnpc@$iface"
          systemd-analyze --user verify --man=no "$unit.service" "$unit.timer" > log 2>&1 || {
            cat log >&2
            fail "$unit does not load"
          }
          # Other units may have problems of their own in the sandbox.
          if grep -F upnpc log >&2; then fail "systemd complains about $unit"; fi

          grep -qxF "RestrictNetworkInterfaces=$iface" "$SYSTEMD_UNIT_PATH/$unit.service.d/"*.conf ||
            fail "$unit is not restricted to $iface"
        done

        # %I would turn br-lan into br/lan.
        grep -q '^ExecStart=.* %i$' "$SYSTEMD_UNIT_PATH/upnpc@.service" ||
          fail "the script does not get the interface name as it is"
        touch $out
      '';
}
