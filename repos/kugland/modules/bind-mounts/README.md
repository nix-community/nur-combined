# bindMounts

Options: `systemd.bindMounts`

Declares bind mounts as systemd mount units from a simple attribute set. They
can be idmapped, so that files owned by one user appear owned by another in
the mount.

## Options

`systemd.bindMounts` (default `{ }`) maps each mount point to the directory to
mount there. An entry is either that directory, as a string, or a set with
these options:

- `what`: directory to mount.
- `options` (default `[ ]`): mount options, such as `ro`, besides `bind`.
- `idmap.users` and `idmap.groups` (default `{ }`): map names of users and
  groups on disk to the names that appear in their place in the mount. See
  [Idmapped mounts](#idmapped-mounts).
- `unit` (default `{ }`): settings for the mount unit, as in an entry of
  `systemd.mounts`. Lists add to what this module sets, except `wantedBy`,
  which replaces it. With `wantedBy = [ ]`, the mount is only started by the
  units that need it.

Each entry becomes a `systemd.mounts` unit, wanted by `multi-user.target`.
systemd names the unit after the mount point, so `/var/lib/docker` becomes
`var-lib-docker.mount`.

Switching to a new configuration remounts a mount whose options changed, which
adds options but may not remove them: after removing `ro`, for example,
restart the mount unit. Idmapped mounts do not have this problem, as they are
always unmounted first.

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.bindMounts ];
  systemd.bindMounts = {
    "/var/lib/docker" = "/mnt/docker";
    "/srv/media" = {
      what = "/home/alice/Media";
      options = [ "ro" "nosuid" ];
      # Files of alice:users appear as media:media.
      idmap.users.alice = "media";
      idmap.groups.users = "media";
      # Mounted and unmounted along with the service.
      unit = {
        wantedBy = [ ];
        requiredBy = [ "my-server.service" ];
        before = [ "my-server.service" ];
        partOf = [ "my-server.service" ];
      };
    };
  };
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`).

## Idmapped mounts

An idmapped mount changes who owns the files in it, without changing anything
on disk. A service can then read files that only their owner can, or create
files that belong to that owner.

- The mapping is one to one, and needs at least one user and one group.
- Files of any other user or group appear owned by nobody.
- To create files in the mount, both the user and the group of the process
  have to be mapped. Nobody else can create any, not even root.
- In a writable mount, a mapped user can make setuid files that belong to the
  owner on disk. The `nosuid` option only keeps them from working in the mount
  itself, not in the source directory.
- It needs `security.allowUserNamespaces`, which is on by default.
- The filesystem has to support idmapped mounts, as btrfs, ext4, XFS and tmpfs
  do.

The names are looked up at boot, by a service called `bind-mount-idmap-` and
the name of the mount unit, so users do not need a fixed `uid`. If a name does
not exist, that service fails, and the mount with it. If a user gets another
id later, restart the service, and then the mount.

When the mapping or the options of an idmapped mount change, switching to the
new configuration unmounts it and mounts it again. That fails if it is in use,
and the old mapping then stays, even after later switches, until you restart
the mount unit or reboot.
