# autossh-tunnels

Options: `services.autosshTunnels`

Keeps persistent SSH sessions alive with `autossh`, each one carrying a set of
local (`-L`) or reverse (`-R`) port forwards. It is built on top of the NixOS
`services.autossh` module.

There is no `enable` option: the module is active whenever `sessions` is not
empty.

## Options

`services.autosshTunnels.sessions` is an attribute set of sessions. The
attribute name is the session name.

| Option      | Default | Description                           |
| ----------- | ------- | ------------------------------------- |
| `user`      |         | User to log in as on the remote host. |
| `host`      |         | Remote host to connect to.            |
| `port`      | `22`    | SSH port of the remote host.          |
| `secretKey` |         | Path to the private key to use.       |
| `tunnels`   | `[ ]`   | Port forwards, see below.             |

Each entry of `tunnels` has:

| Option          | Default | Description                                      |
| --------------- | ------- | ------------------------------------------------ |
| `localAddress`  | `null`  | Address to bind to; `null` uses ssh’s default.   |
| `localPort`     |         | Port to bind to.                                 |
| `remoteAddress` | `null`  | Address to forward to; `null` means `127.0.0.1`. |
| `remotePort`    |         | Port to forward to.                              |
| `reverse`       | `false` | Make this a reverse (`-R`) forward.              |

Each entry becomes `-L [localAddress:]localPort:remoteAddress:remotePort`, or
`-R` with the same fields when `reverse` is `true`. For a reverse forward the
roles swap, as they do in ssh: `localAddress:localPort` is where the _remote_
host listens, and `remoteAddress:remotePort` is the destination reached from
_this_ machine.

## What it does

- Creates the system user and group `autossh`. All sessions run as this user,
  so it must be able to read each `secretKey`.
- Adds one `services.autossh.sessions` entry per session, which runs `ssh -N`
  with `ExitOnForwardFailure=yes`, `ServerAliveInterval=60`,
  `TCPKeepAlive=yes`, no compression and no connection sharing. The autossh
  monitoring port is disabled; ssh’s keepalives detect dead connections
  instead.
- Hardens the resulting `autossh-<name>` systemd services: most
  `Protect*`/`Private*` sandboxing options, only `CAP_NET_BIND_SERVICE`, only
  `AF_UNIX`, `AF_INET` and `AF_INET6` sockets, a 10% CPU quota, and
  `graphene-hardened-malloc` preloaded.
- Lets a session listen on local ports below 1024. Only sessions with such a
  port are given `CAP_NET_BIND_SERVICE`, and they run without `PrivateUsers`,
  which would make it useless.

The `autossh` user has no home directory to keep a `known_hosts` file in, and
the connection is not interactive, so ssh can’t ask you to accept an unknown
host key. Add each remote host’s key to `programs.ssh.knownHosts` beforehand.

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.autossh-tunnels ];
  programs.ssh.knownHosts."somehost.example.com".publicKey = "ssh-ed25519 AAAA...";
  services.autosshTunnels.sessions.somehost = {
    user = "user";
    host = "somehost.example.com";
    port = 2222;
    secretKey = "/etc/secrets/my-secret-key";
    tunnels = [
      # somehost:8080 -> this machine’s 127.0.0.1:3000
      { localPort = 8080; remotePort = 3000; reverse = true; }
      # this machine’s 127.1.1.1:8080 -> somehost’s 127.0.0.1:3001
      { localAddress = "127.1.1.1"; localPort = 8080; remotePort = 3001; }
    ];
  };
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`).
