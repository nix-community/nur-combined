{
  lib,
  config,
  pkgs,
  utils,
  ...
}:
let
  cfg = config.systemd.bindMounts;

  isIdmapped = mount: mount.idmap.users != { } || mount.idmap.groups != { };
  idmapped = lib.filterAttrs (_: isIdmapped) cfg;

  # X-mount.idmap takes numeric ids or a path to a user namespace. To name users
  # and groups, a service makes that namespace at boot, when their ids are known,
  # and pins it to a file.
  idmapService = where: "bind-mount-idmap-${utils.escapeSystemdPath where}";
  # A hash, as the backslashes of an escaped path would have to be escaped again.
  runtimeDirectory =
    where: "bind-mount-idmap/${lib.substring 0 16 (builtins.hashString "sha256" where)}";
  namespaceFile = where: "/run/${runtimeDirectory where}/userns";

  idmapOption =
    kind: example:
    lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      inherit example;
      description = ''
        Maps the name of each ${kind} on disk to the ${kind} that appears in its place in the mount.
        Any other ${kind} appears as nobody, and cannot create files there. An idmapped mount needs
        at least one user and one group.
      '';
    };

  entry = lib.types.submodule {
    options = {
      what = lib.mkOption {
        type = lib.types.str;
        example = "/mnt/docker";
        description = "Directory to mount.";
      };
      options = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [
          "ro"
          "nosuid"
        ];
        description = "Mount options, besides `bind`.";
      };
      idmap = {
        users = idmapOption "user" { alice = "media"; };
        groups = idmapOption "group" { users = "media"; };
      };
      unit = lib.mkOption {
        # `anything` alone only merges lists that are equal.
        type = with lib.types; attrsOf (either (listOf anything) anything);
        default = { };
        example = {
          partOf = [ "my-server.service" ];
        };
        description = ''
          Settings for the mount unit, as in an entry of {option}`systemd.mounts`. Lists add to
          what this module sets, except `wantedBy`, which replaces it.
        '';
      };
    };
  };
in
{
  options.systemd.bindMounts = lib.mkOption {
    type = lib.types.attrsOf (lib.types.coercedTo lib.types.str (what: { inherit what; }) entry);
    default = { };
    example = {
      "/var/lib/docker" = "/mnt/docker";
      "/srv/media" = {
        what = "/home/alice/Media";
        options = [ "ro" ];
      };
    };
    description = "Bind mounts, by mount point. A string is short for an entry with only `what`.";
  };

  config = {
    assertions = [
      {
        assertion = idmapped != { } -> config.security.allowUserNamespaces;
        message = "systemd.bindMounts: idmapped mounts need security.allowUserNamespaces.";
      }
    ]
    ++ lib.concatLists (
      lib.mapAttrsToList (
        where: mount:
        let
          option = "systemd.bindMounts.\"${where}\".idmap";
          isOneToOne = names: lib.allUnique (lib.attrValues names);
        in
        [
          {
            assertion = mount.idmap.users != { } && mount.idmap.groups != { };
            message = "${option} needs at least one user and one group: the kernel refuses a mapping without either.";
          }
          {
            assertion = isOneToOne mount.idmap.users;
            message = "${option}.users maps more than one name to the same name.";
          }
          {
            assertion = isOneToOne mount.idmap.groups;
            message = "${option}.groups maps more than one name to the same name.";
          }
        ]
      ) idmapped
    );

    systemd.mounts = lib.mapAttrsToList (
      where: mount:
      lib.mkMerge [
        {
          inherit where;
          inherit (mount) what;
          # Defaults, so that `unit` can replace them: its type would drop a mkForce.
          description = lib.mkDefault "Bind mount ${mount.what} to ${where}";
          wantedBy = lib.mkDefault [ "multi-user.target" ];
          options = lib.concatStringsSep "," (
            [ "bind" ]
            ++ mount.options
            ++ lib.optional (isIdmapped mount) "X-mount.idmap=${namespaceFile where}"
          );
        }
        (lib.mkIf (isIdmapped mount) {
          after = [ "${idmapService where}.service" ];
          # Wants rather than Requires, so that restarting the service, as an update
          # of nixpkgs does, leaves the mount alone. The mount holds its own reference
          # to the namespace, and without the file it fails to start anyway.
          wants = [ "${idmapService where}.service" ];
          # The mapping of a mount cannot change, so a remount, which is what a switch
          # does when only the options differ, is not enough.
          # Not restartTriggers: it holds a store path that also changes with stdenv and
          # with the position of the mount in the list, and would remount for nothing.
          unitConfig.X-Bind-Mount-Hash = builtins.hashString "sha256" (
            builtins.toJSON [
              mount.options
              mount.idmap
              (mount.unit.options or "")
            ]
          );
        })
        mount.unit
      ]
    ) cfg;

    systemd.services = lib.mapAttrs' (
      where: mount:
      lib.nameValuePair (idmapService where) {
        description = "User namespace for the bind mount on ${where}";
        # Mounts come before local-fs.target, so the default dependencies would make
        # an ordering cycle.
        unitConfig.DefaultDependencies = false;
        # Also an alias of userborn.service. Without either, users exist before
        # systemd starts.
        after = [ "systemd-sysusers.service" ];
        # Without this, the service would stay active through a soft reboot, which
        # unmounts the file, and not make it again.
        conflicts = [ "shutdown.target" ];
        before = [ "shutdown.target" ];
        path = [
          pkgs.getent
          pkgs.util-linux
        ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          RuntimeDirectory = runtimeDirectory where;
          # At shutdown, systemd may have unmounted the file already.
          ExecStop = "-${pkgs.util-linux}/bin/umount ${namespaceFile where}";
        };
        script =
          let
            mapNames =
              option: database:
              lib.mapAttrsToList (
                disk: inMount:
                lib.escapeShellArgs [
                  "map"
                  option
                  database
                  disk
                  inMount
                ]
              );
          in
          ''
            id_of() {
              local entry
              if ! entry=$(getent "$1" "$2"); then
                echo "There is no $2 in the $1 database." >&2
                return 1
              fi
              cut -d: -f3 <<< "$entry"
            }

            args=()
            map() {
              local disk mount
              disk=$(id_of "$2" "$3")
              mount=$(id_of "$2" "$4")
              args+=("$1=$disk:$mount:1")
            }
            ${lib.concatLines (
              mapNames "--map-users" "passwd" mount.idmap.users
              ++ mapNames "--map-groups" "group" mount.idmap.groups
            )}
            touch ${namespaceFile where}
            unshare --user=${namespaceFile where} "''${args[@]}" true
          '';
      }
    ) idmapped;
  };
}
