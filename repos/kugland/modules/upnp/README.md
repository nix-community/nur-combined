# upnp

Options: `networking.upnp`

Forwards TCP and UDP ports on your router via UPnP, using `upnpc` from
`miniupnpc`, and lets UPnP discovery replies through an nftables firewall so
other programs can use UPnP too.

## Options

| Option                   | Default                                                      | Description                                           |
| ------------------------ | ------------------------------------------------------------ | ----------------------------------------------------- |
| `enable`                 | `true`                                                       | Master switch: when `false`, the module does nothing. |
| `nftables.enable`        | `true` if `enable` and `networking.nftables.enable` are set  | Add the nftables rules for SSDP replies, see below.   |
| `forward.enable`         | `true` if `enable` is set and there are interfaces and ports | Turn on port forwarding.                              |
| `forward.ifaces`         | `[ ]`                                                        | Interfaces to forward ports on.                       |
| `forward.tcpPorts`       | `[ ]`                                                        | TCP ports to forward.                                 |
| `forward.udpPorts`       | `[ ]`                                                        | UDP ports to forward.                                 |
| `forward.updateInterval` | `"15m"`                                                      | How often to refresh the mappings.                    |

## What it does

- Adds a template service, `upnpc@<iface>.service`. When the interface is up,
  it removes any existing mappings for the ports, then maps them again to this
  machine with `upnpc -r`. The service can only use that interface, and only
  `AF_INET` and `AF_NETLINK` sockets, so it works over IPv4 only.
- Adds a timer, `upnpc@<iface>.timer`, for each interface. It runs the service
  1 minute after boot and then every `updateInterval`.
- Warns if forwarding is enabled with no ports or no interfaces.
- If `nftables.enable` is set, adds rules to the `inet nixos-fw` table that
  let the router’s replies to SSDP discovery through the firewall, whichever
  program sent the request, so it doesn’t depend on `forward.enable`. Each
  source port used for a discovery request to `239.255.255.250:1900` is
  remembered for 5 seconds, and UDP packets to that port are accepted. This
  requires `networking.nftables.enable`; with the iptables-based firewall, or
  if you turn this option off, you have to allow these replies yourself.

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.upnp ];
  networking.upnp.forward = {
    ifaces = [ "eth0" ];
    tcpPorts = [ 22000 ];
    udpPorts = [ 22000 21027 ];
  };
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`).
