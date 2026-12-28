# NUR

My personal [NUR](https://github.com/nix-community/NUR) repository.

**All packages here are pre-built binaries.** Because I don't like to compile by myself.

Only tested on x86_64-linux. Packages may work on aarch64 systems, but I'm not sure about that.

## How to use

1. Add the following to your flake inputs:
   ```nix
   nur = {
     url = "github:nix-community/NUR";
     inputs.nixpkgs.follows = "nixpkgs";
   };
   ```
2. Add overlays to pkgs as you like (for me, I use the following config):
   ```nix
   let
     pkgs = import nixpkgs {
       inherit system;
       overlays = [
         nur.overlays.default
       ];
     };
   in
   lib.nixosSystem {
     inherit pkgs;
     # ......
   }
   ```
3. use packages in your config:
   ```nix
   {
     environment.systemPackages = [
       pkgs.nur.repos.lxl66566.git-simple-encrypt       # gnu by default
       pkgs.nur.repos.lxl66566.git-simple-encrypt.musl  # if you want musl and the package suppport musl
     ];
   }
   ```
4. use modules in your config:
   ```nix
   # import the module in flake.nix
   {
     lib.nixosSystem {
       ...
       modules = [
         pkgs.nur.repos.lxl66566.nixosModules
       ];
       ...
     };
   }
   ```
   Currently only contains nixosModules. If you want to use darwin/home-manager module, please open an issue for that.

## packages

<!-- prettier-ignore -->
| Name | Outputs | Description |
| --- | --- | --- |
| [audio-loudness-batch-normalize](https://github.com/lxl66566/audio-loudness-batch-normalize) | null, musl | Easy to use audio loudness batch normalization tool based on EBU R128, written in Rust |
| [easytier](https://github.com/EasyTier/EasyTier) | null | Simple, decentralized mesh VPN with WireGuard support. (PreRelease here) Use with the nixpkgs module via `services.easytier.package`. |
| [fail2ban-rs](https://github.com/aejimmi/fail2ban-rs) | null | A pure-Rust fail2ban replacement. Single static binary, fast two-phase matching, nftables/iptables/ipset firewall backends. |
| [fungi](https://github.com/enbop/fungi) | null | p2p tool cross platform |
| [galgamemanager](https://github.com/lxl66566/GalgameManager) | null | Galgame manager with playtime statistics, config and save sync (Tauri, wraps the release deb with GTK/WebKitGTK runtime deps) |
| [git-simple-encrypt](https://github.com/lxl66566/git-simple-encrypt) | null, musl | Encrypt/decrypt files in git repo using one password |
| [git-sync-backup](https://github.com/lxl66566/git-sync-backup) | null, musl | Synchronize and backup files/folders using Git, cross-device & configurable |
| [git-touchfish-commit](https://github.com/lxl66566/git-touchfish-commit) | null, musl | make your commit time safe |
| [nextppp](https://github.com/lxl66566/nextppp) | null, musl | proxy to bypass GFW |
| [openppp2](https://github.com/liulilittle/openppp2) | null, tc | Next-generation security network access technology, providing high-performance Virtual Ethernet tunneling service. |
| [ramline](https://github.com/lxl66566/ramline) | null, musl | Memory monitor for a command and every process it spawns |
| [reader-server-rs](https://github.com/lxl66566/reader-server-rs) | null, musl | A self-hosted reading server for txt/epub books with multi-user progress sync |
| [selector4nix](https://github.com/StarryReverie/selector4nix) | null, musl | Nix substituter proxy with parallel cache queries and latency-aware selection |
| [system76-scheduler-niri](https://github.com/lxl66566/system76-scheduler-niri) | null, musl | Niri integration for system76-scheduler |
| [todograph](https://github.com/lxl66566/todograph) | null, musl | Mini local-first todo dependency graph (DAG) manager for AI agents |
| [urldecoder](https://github.com/lxl66566/urldecoder) | null, musl | Batch find and decode URLs in your text/files. very fast. |
| [user-startup-rs](https://github.com/lxl66566/user-startup-rs) | null, musl | Simple cross-platform tool to make your command auto run on startup |
| [xp3-pack-unpack](https://github.com/lxl66566/xp3-pack-unpack) | null | kirikiri xp3 format cli packer & unpacker |
| [zdu](https://github.com/lxl66566/zdu) | null, musl | A fast disk usage analyzer, competitive with dust and pdu. |
| [zhfmt](https://github.com/lxl66566/zhfmt) | null, musl | High performance formatter that adds spaces between CJK and Latin characters |

## modules

### system76-scheduler-niri

```nix
{
  services.system76-scheduler-niri.enable = true;
}
```

### selector4nix

reference to [StarryReverie/selector4nix](https://github.com/StarryReverie/selector4nix) for example config.

```nix
{
  services.selector4nix = {
    enable = true;
    settings = {
      server = {
        ip = "127.0.0.1";
        port = 5496;
      };
      substituters = [
        {
          url = "https://cache.nixos.org/";
        }
      ];
    };
  };
}
```

### nextppp

```nix
# server: one port serves both plain tunnels and bond links
{
  services.nextppp = {
    enable = true;
    mode = "server";
    settings = {
      listen = "0.0.0.0:6666";
      password = "CHANGE_ME";
      # bond_enabled = true; # accept bond links (default in nextppp >= 0.3.0)
      # connect_timeout = 10;
      # handshake_timeout = 15;
      # obfuscation = { ... };
    };
  };
}

# client: optional bonded inbound (bandwidth path); links dial the
# server's regular address
{
  services.nextppp = {
    enable = true;
    mode = "client";
    settings = {
      listen = "127.0.0.1:1080";
      password = "CHANGE_ME";
      server = {
        address = "your.server.example:6666";
      };
      # bond = {
      #   listen = "127.0.0.1:1081";
      #   links = 3;
      #   # pool_size = 1;
      #   # max_streams = 64;
      # };
    };
  };
}
```

### fail2ban-rs

reference to [aejimmi/fail2ban-rs](https://github.com/aejimmi/fail2ban-rs) for all config options.

Firewall tools (`nftables`/`iptables`/`ipset`), `curl` (webhooks) and `journalctl` (`log_backend = "systemd"`) are already on the daemon PATH; trim `services.fail2ban-rs.path` if you want less.

```nix
{
  services.fail2ban-rs = {
    enable = true;
    settings = {
      jail.sshd = {
        log_path = "/var/log/auth.log";
        date_format = "syslog";
        filter = [
          ''sshd\[\d+\]: Failed password for .* from <HOST>''
          ''sshd\[\d+\]: Invalid user .* from <HOST>''
        ];
        port = [ "22" ];
        protocol = "tcp";
        max_retry = 5;
        find_time = "10m";
        ban_time = "1h";
        backend = "nftables";
        bantime_increment = true;
        ignoreip = [ "127.0.0.1/8" "::1/128" ];
      };
    };
  };
}
```

### fungi

not support attrSet config, since I don't use _fungi_ now... (currently using easytier.)

<details><summary>expand to view</summary>

```nix
{
  services.fungi = {
    enable = true;
    # package = pkgs.nur.repos.lxl66566.fungi;  # this is the default package, you can also use your own package
    configFile = pkgs.writeText "test-config.toml" ''
      [rpc]
      listen_address = "127.0.0.1:5405"

      [network]
      listen_tcp_port = 0
      listen_udp_port = 0
      incoming_allowed_peers = [
        "16Uiu2HAmN7utr2gU28MizZqpL3tHtFK3nnPfxedzYVCLBxxCDWAP",
      ]
      disable_relay = false
      custom_relay_addresses = []

      [tcp_tunneling.forwarding]
      enabled = true
      rules = []

      [tcp_tunneling.listening]
      enabled = true
      rules = [
        { host = "127.0.0.1", port = 22 }, # Expose SSH to remote devices
      ]
    '';
    # or configFile = ./config.toml;
  };
}
```

</details>

### reader-server-rs

reference to [lxl66566/reader-server-rs](https://github.com/lxl66566/reader-server-rs) for all config options.

The server reads `config.json` from its working directory; the module generates it from `settings` into `/var/lib/reader-server-rs`. State (db, books, logs) defaults to that directory. The JWT secret must be non-empty: pass it via `secretFile` (loaded at service start, recommended) or set `settings.jwt.secret` directly (world-readable in the nix store).

```nix
{
  services.reader-server-rs = {
    enable = true;
    secretFile = "/run/secrets/reader-server-jwt";
    settings = {
      server.port = 3000;
      rate_limit.trust_proxy_headers = true; # only behind a reverse proxy
    };
  };
}
```

### galgamemanager

```nix
{
  programs.galgamemanager.enable = true;
}
```

## development

how to test packages/modules in this NUR:

```nix
nix-build -A openppp2               # build a package
nix-build tests/fungi-test.nix      # test a module
```

### auto update

`source-info.json` supports the following optional metadata consumed by `manager.py update`:

- `"autoupdate": false`: exclude the package from the CI auto update. update it manually with `uv run python manager.py update <pkg> --force`. e.g. [fail2ban-rs](pkgs/fail2ban-rs) is excluded because its release assets don't follow the tag naming the updater assumes.
- `"prerelease": true`: track pre-releases. the updater lists `/releases` instead of `/releases/latest` (which never returns pre-releases) and picks the first non-draft release. e.g. [easytier](pkgs/easytier) uses it because upstream marks every release as pre-release.
- `"versionPattern"`: regex a release tag must match during pre-release tracking, e.g. `"^v\\d"` skips moving tags such as `nightly` that get republished in place. no filtering by default.
