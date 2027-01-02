{
  name = "credentialsd";
  meta.timeout = 300;

  nodes.machine =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      python = pkgs.python3.withPackages (ps: [
        ps.dbus-python
        ps.pygobject3
      ]);

      # The camera portal is only offered when there is an Access backend.
      # Access is allowed through the permission store below, so this one
      # is never asked.
      accessBackend = pkgs.symlinkJoin {
        name = "test-access-portal";
        paths = [
          (pkgs.writeTextDir "share/xdg-desktop-portal/portals/testaccess.portal" ''
            [portal]
            DBusName=org.freedesktop.impl.portal.desktop.testaccess
            Interfaces=org.freedesktop.impl.portal.Access
          '')
          (pkgs.writeTextDir "share/dbus-1/services/org.freedesktop.impl.portal.desktop.testaccess.service" ''
            [D-BUS Service]
            Name=org.freedesktop.impl.portal.desktop.testaccess
            Exec=${python}/bin/python3 ${pkgs.writeText "test-access-portal.py" ''
              import dbus
              import dbus.service
              from dbus.mainloop.glib import DBusGMainLoop
              from gi.repository import GLib

              DBusGMainLoop(set_as_default=True)
              bus = dbus.SessionBus()
              name = dbus.service.BusName("org.freedesktop.impl.portal.desktop.testaccess", bus)

              class Access(dbus.service.Object):
                  @dbus.service.method(
                      "org.freedesktop.impl.portal.Access",
                      in_signature="osssssa{sv}",
                      out_signature="ua{sv}",
                  )
                  def AccessDialog(self, handle, app_id, parent, title, subtitle, body, options):
                      return 0, {}

              Access(bus, "/org/freedesktop/portal/desktop")
              GLib.MainLoop().run()
            ''}
          '')
        ];
      };

      # Opens the camera through the camera portal, as an unsandboxed app,
      # and reads frames from it over the PipeWire remote the portal gives.
      cameraClient = pkgs.writeScriptBin "camera-portal-client" ''
        #!${python}/bin/python3
        import os
        import subprocess
        import dbus

        bus = dbus.SessionBus()

        store = dbus.Interface(
            bus.get_object(
                "org.freedesktop.impl.portal.PermissionStore",
                "/org/freedesktop/impl/portal/PermissionStore",
            ),
            "org.freedesktop.impl.portal.PermissionStore",
        )
        store.SetPermission("devices", True, "camera", "", ["yes"])

        camera = dbus.Interface(
            bus.get_object("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop"),
            "org.freedesktop.portal.Camera",
        )
        fd = camera.OpenPipeWireRemote(dbus.Dictionary({}, signature="sv")).take()

        env = dict(
            os.environ,
            GST_PLUGIN_SYSTEM_PATH_1_0="${pkgs.gst_all_1.gstreamer.out}/lib/gstreamer-1.0:${config.services.pipewire.package}/lib/gstreamer-1.0",
        )
        subprocess.run(
            [
                "${pkgs.gst_all_1.gstreamer.bin}/bin/gst-launch-1.0",
                "pipewiresrc",
                f"fd={fd}",
                "target-object=test-camera",
                # As an app's camera stream says, so that it's linked to a
                # video source.
                "stream-properties=props,media.type=Video,media.category=Capture,media.role=Camera",
                "num-buffers=5",
                "!",
                "fakesink",
            ],
            pass_fds=[fd],
            env=env,
            check=True,
            timeout=20,
        )

        # The remote, still open, shows the camera and nothing else.
        import json, re
        clients = [
            o["id"]
            for o in json.loads(subprocess.run(["pw-dump"], capture_output=True, check=True).stdout)
            if o["type"].endswith("Client")
            and "xdg-desktop-portal.app_id" in o["info"]["props"]
        ]
        assert len(clients) == 1, clients
        perms = subprocess.run(
            ["pw-cli", "get-permissions", str(clients[0])],
            capture_output=True, text=True, check=True,
        ).stdout
        print(perms)
        assert re.search(r"default: -+$", perms, re.M), "the portal's remote shows every object"
        os.close(fd)
      '';
    in
    {
      services.credentialsd = {
        enable = true;
        browserIntegration.chrome.allowedOrigins = [
          "chrome-extension://abcdefghijklmnopabcdefghijklmnop/"
        ];
      };

      services.pipewire = {
        # In PipeWire 1.6.12, the fake camera below sometimes stops for good, and
        # PipeWire aborts on exit. Both are fixed upstream.
        # TODO: remove once nixpkgs has a PipeWire release with the fixes
        package = pkgs.pipewire.overrideAttrs (old: {
          patches =
            (old.patches or [ ])
            ++
              map
                (
                  { rev, hash }:
                  pkgs.fetchpatch2 {
                    url = "https://gitlab.freedesktop.org/pipewire/pipewire/-/commit/${rev}.patch";
                    includes = [ "spa/plugins/videotestsrc/videotestsrc.c" ];
                    inherit hash;
                  }
                )
                [
                  # Cleanups that the fixes need to apply
                  {
                    rev = "29b221671fd161546d82f66622740825ded406a7";
                    hash = "sha256-Y57Dv6yK/WV/oWU0cXI+Pc9+Y5Cu2Pp+chfrr4N+tM8=";
                  }
                  {
                    rev = "00b4717c6e55747e5a6c0ee4ab4cba61e8c6b898";
                    hash = "sha256-k0YrxkvyynnI58BnFcTGQ/YlVdctTNa9FlWqgLX8EqY=";
                  }
                  {
                    rev = "7f4baba41c789364705ba0951bfc594fdeddcab0";
                    hash = "sha256-fIYO10V4IvnkZImdw8rl9Nkc+oNedw9NAVb4aAIRbFQ=";
                  }
                  # recycle when triggered: fixes the hang
                  {
                    rev = "735932cf7e40f8f042887942d7bd2e17a0415de5";
                    hash = "sha256-bhfHhXReXBLu7Ix+54XH07yfcJ+O5asxxaeRWVbVSHQ=";
                  }
                  # destroy the timer through its owning loop: fixes the abort
                  {
                    rev = "0cb09a070b7ff5655a23f7222da8948dae16cf9b";
                    hash = "sha256-H5Jc95PtPeM3uXDQYiB4QOTthqubSJeXFE446upwE0k=";
                  }
                ];
          # Only the fake camera changes, and this is only used here
          doCheck = false;
          doInstallCheck = false;
        });
        enable = true;
        # A camera for the camera portal to hand out.
        extraConfig.pipewire."90-test-camera"."context.objects" = [
          {
            factory = "spa-node-factory";
            args = {
              "factory.name" = "videotestsrc";
              "library.name" = "videotestsrc/libspa-videotestsrc";
              "node.name" = "test-camera";
              "node.description" = "Test camera";
              "media.class" = "Video/Source";
              "media.role" = "Camera";
            };
          }
        ];
      };

      xdg.portal = {
        extraPortals = [ accessBackend ];
        config.common."org.freedesktop.impl.portal.Access" = "testaccess";
      };

      environment.systemPackages = [
        cameraClient
        config.services.pipewire.package
      ];

      users.users.alice = {
        isNormalUser = true;
        linger = true;
      };

      # The portal unit requires graphical-session.target, which refuses a
      # manual start and is normally bound to by the desktop session.
      systemd.user.targets.test-session = {
        wantedBy = [ "default.target" ];
        bindsTo = [ "graphical-session.target" ];
      };

      assertions = [
        {
          assertion = lib.elem config.services.credentialsd.package config.programs.firefox.nativeMessagingHosts.packages;
          message = "credentialsd should register its Firefox native messaging host package";
        }
      ];
    };

  testScript = ''
    machine.start()
    machine.wait_for_unit("multi-user.target")

    with subtest("systemd user units are installed and enabled"):
      for unit in [
          "xyz.iinuwa.credentialsd.Credentials.service",
          "xyz.iinuwa.credentialsd.UiControl.service",
      ]:
          machine.succeed(f"test -e /etc/systemd/user/{unit}")
          machine.succeed(f"test -e /etc/systemd/user/default.target.wants/{unit}")

    with subtest("systemd understands every setting of the units"):
      machine.wait_for_unit("user@1000.service")
      machine.fail("journalctl -b --no-pager | grep -E 'credentialsd.*Unknown key'")

    with subtest("D-Bus activation files are installed"):
      for service in [
          "xyz.iinuwa.credentialsd.Credentials.service",
          "xyz.iinuwa.credentialsd.UiControl.service",
      ]:
          machine.succeed(f"test -e /run/current-system/sw/share/dbus-1/services/{service}")

    with subtest("Chrome and Chromium native messaging hosts are configured"):
      for manifest in [
          "/etc/chromium/native-messaging-hosts/xyz.iinuwa.credentialsd_helper.json",
          "/etc/opt/chrome/native-messaging-hosts/xyz.iinuwa.credentialsd_helper.json",
      ]:
          machine.succeed(f"test -e {manifest}")
          machine.succeed(f"grep -q 'xyz.iinuwa.credentialsd_helper' {manifest}")
          machine.succeed(f"grep -q 'chrome-extension://abcdefghijklmnopabcdefghijklmnop/' {manifest}")
          machine.succeed(f"grep -q '/bin/credentialsd-firefox-helper' {manifest}")

    def alice(command):
        return (
            "su - alice -c "
            f"'XDG_RUNTIME_DIR=/run/user/1000 {command}'"
        )

    with subtest("the UI service can write to dconf's runtime directory"):
      machine.wait_until_succeeds(
          alice("systemctl --user is-active xyz.iinuwa.credentialsd.UiControl.service"), timeout=60
      )
      pid = machine.succeed(
          alice("systemctl --user show -P MainPID xyz.iinuwa.credentialsd.UiControl.service")
      ).strip()
      machine.succeed(f"grep -E ' /run/user/1000/dconf rw' /proc/{pid}/mountinfo")

    with subtest("the portal exposes the Credential interface in a user session"):
      machine.wait_for_unit("user@1000.service")
      machine.wait_until_succeeds(
          alice(
              "busctl --user introspect org.freedesktop.portal.Desktop "
              "/org/freedesktop/portal/desktop "
              "| grep -F org.freedesktop.portal.experimental.Credential"
          ),
          timeout=60,
      )

    with subtest("PipeWire and WirePlumber load the portal's camera access control"):
      machine.wait_until_succeeds(alice("systemctl --user is-active wireplumber.service"), timeout=60)
      machine.succeed(alice("pw-cli ls Module | grep -F libxdg-desktop-portal"))
      machine.fail(alice("pw-cli ls Module | grep -F libpipewire-module-portal"))
      pid = machine.succeed(alice("systemctl --user show -P MainPID wireplumber.service")).strip()
      machine.succeed(f"grep -F lib/wireplumber-0.5/libxdg-desktop-portal.so /proc/{pid}/maps")

    with subtest("an app gets frames from the camera through the camera portal"):
      machine.wait_until_succeeds(
          alice(
              "busctl --user get-property org.freedesktop.portal.Desktop "
              "/org/freedesktop/portal/desktop org.freedesktop.portal.Camera IsCameraPresent "
              "| grep -Fx \"b true\""
          ),
          timeout=60,
      )
      print(machine.succeed(alice("camera-portal-client")))

    with subtest("services keep the session PATH"):
      for unit in [
          "xdg-desktop-portal.service",
          "xyz.iinuwa.credentialsd.Credentials.service",
          "xyz.iinuwa.credentialsd.UiControl.service",
      ]:
          pid = machine.succeed(alice(f"systemctl --user show -P MainPID {unit}")).strip()
          machine.succeed(
              f"xargs -0 -n1 < /proc/{pid}/environ | grep -E '^PATH=.*/run/current-system/sw/bin'"
          )
  '';
}
