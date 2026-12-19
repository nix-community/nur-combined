# bindMounts

Options: `systemd.bindMounts`

Declares bind mounts as systemd mount units from a simple attribute set.

## Options

`systemd.bindMounts` (default `{ }`) maps each mount point (`where`) to the directory to mount
there (`what`).

Each entry becomes a `systemd.mounts` unit with `options = "bind"`, wanted by
`multi-user.target`. systemd names the unit after the mount point, so `/var/lib/docker` becomes
`var-lib-docker.mount`.

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.bindMounts ];
  systemd.bindMounts = {
    "/var/lib/docker" = "/mnt/docker";
  };
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`).
