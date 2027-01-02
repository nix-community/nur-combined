# adblock

Options: `networking.adblock`

Blocks hosts using [StevenBlack's hosts](https://github.com/StevenBlack/hosts)
lists. The entries can go to `/etc/hosts`, to the `unbound` config, or both.

## Options

| Option              | Default                          | Description                                                                           |
| ------------------- | -------------------------------- | ------------------------------------------------------------------------------------- |
| `enable`            | `false`                          | Enable ad-blocking.                                                                   |
| `recipe`            | `[ "ads" ]`                      | Lists to combine: any of `ads`, `fakenews`, `gambling`, `porn` and `social`.          |
| `blocklistPackage`  | `pkgs.stevenblack-blocklist`     | Package that provides the lists.                                                      |
| `allowedHosts`      | `[ ]`                            | Hosts to keep reachable even if a list blocks them. Their subdomains are allowed too. |
| `extraHosts.enable` | `true`                           | Add the entries to `/etc/hosts` (through `networking.hostFiles`).                     |
| `unbound.enable`    | `config.services.unbound.enable` | Add the entries to `unbound` (through `services.unbound.settings.server.include`).    |

## How it works

The chosen lists are merged and filtered when a derivation is built, not
during evaluation, so the hundreds of thousands of lines never pass through
the Nix evaluator. The build:

1. keeps the `0.0.0.0 <host>` lines of each list and strips trailing comments;
2. drops every host that is in `allowedHosts`, or is a subdomain of one of
   them;
3. writes `hosts`, with one `0.0.0.0 <host>` line per host, and
   `unbound.conf`, with one `local-zone: "<host>." always_refuse` line per
   host, except for subdomains of another blocked host.

In `/etc/hosts` each entry blocks only that exact name. In `unbound`, a
`local-zone` also covers every subdomain of the blocked host, so separate
zones for those would only use more memory.

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.adblock ];
  networking.adblock = {
    enable = true;
    recipe = [ "ads" "gambling" ];
    allowedHosts = [ "shopify.com" ];
  };
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`).
