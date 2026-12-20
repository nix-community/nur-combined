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
