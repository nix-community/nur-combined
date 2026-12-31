# Boots VMs and uses the mounts. Whether systemd orders them well, and mount
# takes their options, only shows when they are started.
{ pkgs }:
let
  inherit (pkgs) lib;

  common =
    { config, utils, ... }:
    let
      mountUnits = map (where: "${utils.escapeSystemdPath where}.mount") (
        lib.attrNames config.systemd.bindMounts
      );
      aliceToMedia = {
        users.alice = "media";
        groups.users = "media";
      };
    in
    {
      imports = [ ../. ];

      # None has a uid here, so NixOS allocates them on the machine.
      users.users = {
        alice.isNormalUser = true;
        bob.isNormalUser = true;
        media = {
          isSystemUser = true;
          group = "media";
        };
        other = {
          isSystemUser = true;
          group = "other";
        };
      };
      users.groups = {
        media = { };
        other = { };
      };

      systemd.bindMounts = {
        "/srv/plain" = "/srv/source/plain";
        "/srv/tied" = {
          what = "/srv/source/plain";
          options = [ "ro" ];
          unit = {
            wantedBy = [ ];
            requiredBy = [ "consumer.service" ];
            before = [ "consumer.service" ];
            partOf = [ "consumer.service" ];
          };
        };
        "/srv/read-only" = {
          what = "/srv/source/alice";
          options = [ "ro" ];
          idmap = aliceToMedia;
        };
        "/srv/writable-files of alice" = {
          what = "/srv/source/alice";
          idmap = aliceToMedia;
        };
        "/srv/typo" = {
          what = "/srv/source/plain";
          idmap = {
            users.no-such-user = "media";
            groups.users = "media";
          };
        };
      };

      systemd.services = {
        # The mounts need their sources before systemd-tmpfiles runs.
        sources = {
          unitConfig.DefaultDependencies = false;
          after = [ "systemd-sysusers.service" ];
          before = mountUnits;
          # Not requiredBy, or a switch that changes this service restarts the mounts.
          wantedBy = mountUnits;
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = ''
            mkdir -p /srv/source/plain
            touch /srv/source/plain/file

            install -d -m 0700 -o alice -g users /srv/source/alice
            cd /srv/source/alice
            echo "Call me Ishmael." > book
            chown alice:users book
            chmod 0600 book
            touch bobs
            chown bob:users bobs
          '';
        };

        consumer = {
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = "test -e /srv/tied/file";
        };
      };
    };
in
{
  bind-mounts = pkgs.testers.runNixOSTest {
    name = "bind-mounts";
    globalTimeout = 5 * 60;

    nodes.machine = {
      imports = [ common ];
      system.switch.enable = true;
      # Adds to the lists that the shared configuration sets.
      systemd.bindMounts."/srv/tied".unit = {
        requiredBy = [ "second-consumer.service" ];
        before = [ "second-consumer.service" ];
      };
      systemd.services.second-consumer = {
        serviceConfig.Type = "oneshot";
        script = "test -e /srv/tied/file";
      };
      # Comes before the other mounts in the list of units.
      specialisation.unrelated.configuration.systemd.bindMounts."/srv/another" = "/srv/source/plain";
      specialisation.remapped.configuration.systemd.bindMounts = {
        "/srv/read-only".idmap = {
          users = lib.mkForce { alice = "other"; };
          groups = lib.mkForce { users = "other"; };
        };
        "/srv/writable-files of alice".unit.options = "nodev";
      };
    };

    # Creates users in a service, not before systemd starts.
    nodes.userborn = {
      imports = [ common ];
      services.userborn.enable = true;
    };

    testScript = ''
      RO, RW = "/srv/read-only", "'/srv/writable-files of alice'"
      HELPER = "bind-mount-idmap-srv-read\\\\x2donly.service"


      def as_user(user, command):
          return f"runuser -u {user} -- {command}"


      def switch_to(specialisation):
          # The failed mount of /srv/typo may make the switch exit with an error.
          machine.execute(
              f"{SYSTEM}/specialisation/{specialisation}/bin/switch-to-configuration test"
          )


      start_all()
      machine.wait_for_unit("multi-user.target")
      # A specialisation has none of its own to switch to.
      SYSTEM = machine.succeed("readlink -f /run/current-system").strip()

      for node in (machine, userborn):
          node.wait_for_unit("multi-user.target")

          with subtest(f"{node.name}: the mapped user reads files of their owner"):
              book = node.succeed(as_user("media", f"cat {RO}/book"))
              assert book == "Call me Ishmael.\n", book
              node.fail(as_user("media", "cat /srv/source/alice/book"))
              node.fail(as_user("media", f"touch {RO}/new"))

          with subtest(f"{node.name}: files made in the mount belong to the owner on disk"):
              node.succeed(as_user("media", f"touch {RW}/made"))
              owner = node.succeed("stat -c %U:%G /srv/source/alice/made")
              assert owner == "alice:users\n", owner

          with subtest(f"{node.name}: anyone else is nobody, and cannot create files"):
              owner = node.succeed(f"stat -c %U:%G {RW}/bobs")
              assert owner == "nobody:media\n", owner
              node.fail(f"touch {RW}/by-root")
              node.fail("test -e /srv/source/alice/by-root")

      with subtest("A plain string is a writable bind mount"):
          machine.succeed(
              "mountpoint /srv/plain",
              "touch /srv/plain/new",
              "test -e /srv/source/plain/new",
          )

      with subtest("Unit settings tie a mount to a service"):
          machine.fail("mountpoint /srv/tied")
          machine.succeed("systemctl start consumer.service", "mountpoint /srv/tied")
          machine.fail("touch /srv/tied/new2")
          machine.succeed("systemctl stop consumer.service")
          machine.wait_until_fails("mountpoint /srv/tied")

      with subtest("Two modules can tie a mount to a service each"):
          machine.succeed("systemctl start second-consumer.service", "mountpoint /srv/tied")

      with subtest("An unknown name fails its own mount only, and is named"):
          machine.fail("mountpoint /srv/typo")
          machine.succeed("journalctl -b -u bind-mount-idmap-srv-typo.service | grep no-such-user")

      with subtest("A mount survives a restart of its helper, and can restart after it"):
          mount_id = machine.succeed(f"findmnt -no ID {RO}")
          machine.succeed(f"systemctl restart {HELPER}")
          assert machine.succeed(f"findmnt -no ID {RO}") == mount_id
          machine.succeed(f"systemctl restart \"$(systemd-escape -p --suffix=mount {RO})\"")
          machine.succeed(as_user("media", f"cat {RO}/book"))

      with subtest("A switch leaves unchanged mounts alone"):
          mount_id = machine.succeed(f"findmnt -no ID {RO}")
          switch_to("unrelated")
          machine.succeed("mountpoint /srv/another")
          assert machine.succeed(f"findmnt -no ID {RO}") == mount_id

      with subtest("A switch applies a changed mapping"):
          switch_to("remapped")
          machine.succeed(as_user("other", f"cat {RO}/book"))
          machine.fail(as_user("media", f"cat {RO}/book"))

      with subtest("A switch applies options changed in the unit settings"):
          machine.succeed(f"findmnt -no OPTIONS {RW} | grep nodev")

      with subtest("Mounts come back after a soft reboot"):
          userborn.execute("systemctl --no-block soft-reboot", check_output=False)
          userborn.connected = False
          userborn.wait_for_unit("multi-user.target")
          assert userborn.succeed("systemctl show -P SoftRebootsCount") == "1\n"
          userborn.succeed(as_user("media", f"cat {RO}/book"))

      with subtest("Helpers do not fail at shutdown"):
          userborn.shutdown()
          failure = r"bind-mount-idmap-srv-read\x2donly.service: Failed"
          assert failure not in userborn.get_console_log()
    '';
  };

  bind-mounts-assertions =
    let
      mount = idmap: {
        what = "/source";
        inherit idmap;
      };
      machine = pkgs.nixos {
        imports = [ ../. ];
        security.allowUserNamespaces = false;
        systemd.bindMounts = {
          "/both" = mount {
            users.a = "x";
            groups.a = "x";
          };
          "/users-only" = mount { users.a = "x"; };
          "/same-user" = mount {
            users = {
              a = "x";
              b = "x";
            };
            groups.a = "x";
          };
          "/same-group" = mount {
            users.a = "x";
            groups = {
              a = "x";
              b = "x";
            };
          };
        };
      };
      failed = lib.filter (lib.hasPrefix "systemd.bindMounts") (
        map (a: a.message) (lib.filter (a: !a.assertion) machine.config.assertions)
      );
    in
    pkgs.runCommand "bind-mounts-assertions"
      {
        actual = lib.concatLines (lib.naturalSort failed);
        expected = ''
          systemd.bindMounts."/same-group".idmap.groups maps more than one name to the same name.
          systemd.bindMounts."/same-user".idmap.users maps more than one name to the same name.
          systemd.bindMounts."/users-only".idmap needs at least one user and one group: the kernel refuses a mapping without either.
          systemd.bindMounts: idmapped mounts need security.allowUserNamespaces.
        '';
      }
      ''
        diff <(echo "$expected") <(echo "$actual")
        touch $out
      '';
}
