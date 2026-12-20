# Add Leasehold NixOS module

> generate a nixos module for the `leasehold` server in `nixos/modules/services/scheduling/leasehold.nix`
>
>
>
> the `leasehold` package is implemented in pkgs/development/python-modules/leasehold/default.nix
>
>
>
> enabling the leasehold server should be as simple as merging this attrset into /etc/nixos/configuration.nix:
> ```
> {
>   services.leasehold.enable = true;
> }
> ```

<details><summary>4 previous messages</summary>

> I’ll check the package and nearby NixOS modules, then implement the service and test the one-line configuration.
>
> <details><summary>Ran 8 commands</summary>
>
> - Ran `cat pkgs/development/python-modules/leasehold/default.nix; ls nixos/modules; rg -n leasehold | head -40; which nix; git status --short; find . -name AGENTS.md`
> - Ran `ls -d /nix/store/*-leasehold*; rg 'modules =|nixos/modules|nixosModules' default.nix flake.nix modules* | head -30; nix-instantiate --find-file nixpkgs; which leasehold`
> - Ran `head -45 modules/default.nix; ls /nix/store/*-leasehold-0.4.0/bin; /nix/store/*-leasehold-0.4.0/bin/leasehold --help | head -32; grep -iE 'systemd|daemon|serve' /nix/store/*-leasehold-0.4.0/lib/python*/site-packages/*info/METADATA | head -20`
> - Ran `/nix/store/*-leasehold-0.4.0/bin/leasehold serve --help; cd /nix/store/*-leasehold-0.4.0/lib/python*/site-packages/leasehold; rg -n '/(run|var|etc)/leasehold|args.system|0666|0o666' | head -35`
> - Ran `cd /nix/store/*-leasehold-0.4.0/lib/python*/site-packages/leasehold; rg -n 'SYSTEM_CONFIG|def serve|socket_mode|chmod\(|/var/lib|def load_config' | head -40; cd - >/dev/null; nix-instantiate --eval -E '(import <nixpkgs> {}).python3Packages.callPackage ./pkgs/development/python-modules/leasehold {}' -A name 2>&1 | tail -10`
> - Ran `cd /nix/store/*-leasehold-0.4.0/lib/python*/site-packages/leasehold; rg -n 'SOCKET_MODES =|def load|def .*serve\(' machine.py cli; sed -n '760,815p' machine.py; cd - >/dev/null; nix-instantiate --store dummy:// --eval -E '((import <nixpkgs> {}).python3Packages.callPackage ./pkgs/development/python-modules/leasehold {}).name' 2>&1 | tail -6`
> - Ran `cd /nix/store/*-leasehold-0.4.0/lib/python*/site-packages/leasehold; sed -n '64,94p' cli/daemon.py; rg 'SOCKET_MODES:|slots: int' machine.py; sed -n '77,98p' paths.py`
> - Ran `rg 'SOCKET_MODES.*\{' /nix/store/*-leasehold-0.4.0/lib/python*/site-packages/leasehold; rg 'modules' flake.nix | head`
>
> </details>
>
> Leasehold 0.4.0 can size itself at startup. I’ll use that default and keep its group-only socket permissions. The module will also install the CLI so users in the `leasehold` group can run `leasehold status`.
>
> <details><summary>Ran 2 commands</summary>
>
> - Ran ``mkdir -p nixos/modules/services/scheduling
> cat > nixos/modules/services/scheduling/leasehold.nix <<'EOF'
> {
>   config,
>   lib,
>   pkgs,
>   ...
> }:
>
> let
>   cfg = config.services.leasehold;
> in
> {
>   options.services.leasehold = {
>     enable = lib.mkEnableOption "the system-wide Leasehold scheduler" // {
>       description = ''
>         Whether to enable the system-wide Leasehold scheduler.
>         Add users who need access to the daemon socket to the
>         `leasehold` group.
>       '';
>     };
>
>     package = lib.mkOption {
>       type = lib.types.package;
>       default = pkgs.python3Packages.callPackage ../../../../pkgs/development/python-modules/leasehold { };
>       defaultText = lib.literalExpression "pkgs.python3Packages.callPackage ../../../../pkgs/development/python-modules/leasehold { }";
>       description = "Leasehold package to use for the daemon and CLI.";
>     };
>   };
>
>   config = lib.mkIf cfg.enable {
>     environment.systemPackages = [ cfg.package ];
>
>     users.groups.leasehold = { };
>     users.users.leasehold = {
>       isSystemUser = true;
>       group = "leasehold";
>     };
>
>     systemd.services.leasehold = {
>       description = "Leasehold system scheduler";
>       wantedBy = [ "multi-user.target" ];
>       serviceConfig = {
>         ExecStart = "${lib.getExe cfg.package} serve --system";
>         User = "leasehold";
>         Group = "leasehold";
>         RuntimeDirectory = "leasehold";
>         RuntimeDirectoryMode = "0750";
>         StateDirectory = "leasehold";
>         StateDirectoryMode = "0700";
>         UMask = "0077";
>         Restart = "on-failure";
>         NoNewPrivileges = true;
>         ProtectSystem = "strict";
>         ProtectHome = true;
>       };
>     };
>   };
> }
> EOF
> sed -i '/    deluge =/a\    leasehold = ../nixos/modules/services/scheduling/leasehold.nix;' modules/default.nix
> cat >/tmp/check-leasehold.nix <<EOF
> let mk = enable: (import <nixpkgs/nixos> { configuration = {
>   imports = [ (import $PWD/modules).services.leasehold ];
>   services.leasehold.enable = enable;
>   system.stateVersion = "25.11";
> }; }).config;
> in assert !((mk false).systemd.services ? leasehold);
> (mk true).systemd.units."leasehold.service".text
> EOF
> nix-instantiate --store dummy:// --eval --strict /tmp/check-leasehold.nix 2>&1 | tail -12``
> - Ran `sed -n '145,184p' /nix/store/*-leasehold-0.4.0/lib/python*/site-packages/leasehold/server.py; git diff modules/default.nix; command -v nixfmt`
>
> </details>
</details>

Created [leasehold.nix](nixos/modules/services/scheduling/leasehold.nix) and registered it in [modules/default.nix](modules/default.nix).

Once the module is imported, enable it with:

```nix
{
  services.leasehold.enable = true;
}
```

The module starts `leasehold serve --system` at boot, creates a dedicated service user and group, manages runtime and persistent state directories, and installs the CLI.

For non-root client access, add your user to the `leasehold` group.

Verified that both enabled and disabled NixOS configurations evaluate successfully. The running service has not been tested.

> ok, now the leasehold server is running
> ```
> $ sudo systemctl status leasehold.service
> ● leasehold.service - Leasehold system scheduler
>      Loaded: loaded (/etc/systemd/system/leasehold.service; enabled; preset: ignored)
>      Active: active (running) since Sun 2026-12-20 11:37:33 CET; 27min ago
>  Invocation: 2ba609d8f27d41258906c0c58f8d1b01
>    Main PID: 1536453 (.leasehold-wrap)
>          IP: 0B in, 0B out
>          IO: 5.9M read, 16.2M written
>       Tasks: 3 (limit: 33458)
>      Memory: 11M (peak: 31.5M, swap: 15.2M, swap peak: 15.2M)
>         CPU: 5.678s
>      CGroup: /system.slice/leasehold.service
>              └─1536453 /nix/store/b5bpi6zfajzzrwwpgba2q6li3nnya4bs-python3-3.14.7/bin/python3.14 /nix/store/7j6vh4gkcccq7dy3g0lzswm3h7np9pfn-leasehold-0.4.0/bin/.leasehold-wrapped serve --system
>
> Dez 20 11:37:33 laptop systemd[1]: Started Leasehold system scheduler.
> Dez 20 11:37:33 laptop leasehold[1536453]: leasehold: no config, so 12 slots (one per CPU) and the default pools; `leasehold init` writes one to edit
> Dez 20 11:37:33 laptop leasehold[1536453]: leasehold: laptop (system) serving on /run/leasehold/leasehold.sock
> ```
>
>
>
> but the leasehold client says "no daemon answers", so apparently it fails to find the leasehold server on localhost
> ```
> $ leasehold hold -- sleep 1
> leasehold hold: no daemon answers; running without a lease
> ```

<details><summary>4 previous messages</summary>

> I’ll check the socket permissions, your active groups, and how the client discovers the daemon.
>
> <details><summary>Ran 2 commands</summary>
>
> - Ran `id; getent group leasehold; namei -l /run/leasehold/leasehold.sock; env | grep '^LEASEHOLD'; leasehold status 2>&1 | head; cat nixos/modules/services/scheduling/leasehold.nix; tail -65 /nix/store/*-leasehold-0.4.0/lib/python*/site-packages/leasehold/discovery.py`
> - Ran `id; getent group leasehold; namei -l /run/leasehold/leasehold.sock; leasehold status`
>
> </details>
>
> I confirmed the client tried the right socket. Your login lacks the `leasehold` group, so it can’t enter `/run/leasehold`. I’ll update the module to grant access to normal NixOS users by default, with an option to limit access to named users.
>
> <details><summary>Edited a file, ran a command</summary>
>
> - Wrote `./nixos/modules/services/scheduling/leasehold.nix` (+12 -5)
> - Ran `cat > /tmp/leasehold-access.nix <<EOF
> let mk = extra: (import <nixpkgs/nixos> { configuration = {
>   imports = [ (import $PWD/modules).services.leasehold ];
>   users.users.user.isNormalUser = true;
>   services.leasehold = { enable = true; } // extra;
>   system.stateVersion = "25.11";
> }; }).config;
> in {
>   default = (mk {}).users.groups.leasehold.members;
>   restricted = (mk { allowedUsers = []; }).users.groups.leasehold.members;
>   disabled = (mk {enable=false;}).users.groups ? leasehold;
> }
> EOF
> nix-instantiate --store dummy:// --eval --strict /tmp/leasehold-access.nix; git diff --check -- nixos/modules/services/scheduling/leasehold.nix`
>
> </details>
</details>

Confirmed the cause. The client finds the correct Unix socket, but your user lacks permission to access it.

I updated [leasehold.nix](nixos/modules/services/scheduling/leasehold.nix) to automatically add all normal NixOS users to the `leasehold` group by default.

Your configuration remains unchanged.

```nix
services.leasehold.enable = true;
```

Rebuild and refresh your group membership:

```bash
sudo nixos-rebuild switch
newgrp leasehold
```

Then test:

```bash
leasehold status
leasehold hold -- sleep 1
```

Alternatively, log out and back in instead of using `newgrp`.

For multi-user machines, you can restrict access explicitly:

```nix
services.leasehold.allowedUsers = [ "user" ];
```

Verified NixOS evaluation with default, restricted, and disabled configurations. Runtime verification remains pending the rebuild.

> hmm, i guess it would be simpler to run the leasehold server as user=leasehold group=users, so the default is `services.leasehold.group = "users";`, or why could that be a bad idea? i really want to keep the service config as simple as possible, so merging `{ services.leasehold.enable = true; }` should be enough to enable the leasehold server for all users in the "users" group, no need for a special "leasehold" group by default

<details><summary>2 previous messages</summary>

> I’ll check how the daemon sets socket ownership and update the module to use `users` by default while keeping the ledger private.
>
> <details><summary>Explored 2 files, ran a command</summary>
>
> <details><summary>Explored 2 files</summary>
>
> - Read `./nixos/modules/services/scheduling/leasehold.nix`
> - Read `/tmp/leasehold-access.nix`
>
> </details>
>
> - Ran `sed -i '/    allowedUsers =/,/^    };/c\    group = lib.mkOption {\n      type = lib.types.str;\n      default = "users";\n      description = "Group to run Leasehold as. Members can connect to the daemon socket.";\n    };' nixos/modules/services/scheduling/leasehold.nix
> sed -i 's/users.groups.leasehold.members = cfg.allowedUsers;/users.groups.${cfg.group} = { };/; s/group = "leasehold";/group = cfg.group;/; s/Group = "leasehold";/Group = cfg.group;/' nixos/modules/services/scheduling/leasehold.nix
> sed '/^in {/,$d' /tmp/leasehold-access.nix >/tmp/leasehold-group.nix
> cat >>/tmp/leasehold-group.nix <<'EOF'
>     check = group: let c = mk group; in {
>       account = c.users.users.leasehold.group;
>       service = c.systemd.services.leasehold.serviceConfig.Group;
>       dedicated = c.users.groups ? leasehold;
>       gid = c.users.groups.users.gid;
>     };
> in {
>   default = check {};
>   custom = check {group="leasehold";};
>   disabled = (mk {enable=false;}).users.users ? leasehold;
> }
> EOF
> nix-instantiate --store dummy:// --eval --strict /tmp/leasehold-group.nix; git diff --check -- nixos/modules/services/scheduling/leasehold.nix`
>
> </details>
</details>

Updated [leasehold.nix](nixos/modules/services/scheduling/leasehold.nix) to use `users` as the default group. No dedicated `leasehold` group is created by default.

```nix
services.leasehold.enable = true;
```

This gives every member of `users` access to the daemon without requiring a new login.

The only downside is that the daemon also inherits access to files accessible by the `users` group. Its own state directory remains private (`0700`).

For stricter isolation, you can still configure:

```nix
services.leasehold.group = "leasehold";
```

Verified NixOS evaluation for both groups and the disabled configuration. After rebuilding, `leasehold status` should work immediately.
