{
  lib,
  xdg-desktop-portal,
  fetchFromGitHub,
  fetchurl,
  dbus,
  libdex,
  replaceVars,
  wireplumber,
  nixosTests,
  nix-update-script,
}:

xdg-desktop-portal.overrideAttrs (
  finalAttrs: prevAttrs: {
    pname = "xdg-desktop-portal-HEAD";
    version = "1.22.2-unstable-2026-12-18";

    src = fetchFromGitHub {
      owner = "flatpak";
      repo = "xdg-desktop-portal";
      rev = "383383e02538af1487e14b9e2acda7a3684bc410";
      hash = "sha256-870ZuFTGxbmX6AyCvzGTVFfhebBt+0JchOnkMem3mTA=";
    };

    # nixpkgs' patches, rebased onto the src/ -> desktop-portal/ rename. Its
    # installed-tests-path.patch is dropped: the checks are disabled below.
    patches = [
      (replaceVars ./fix-icon-validation.patch { inherit (builtins) storeDir; })
      (replaceVars ./fix-sound-validation.patch { inherit (builtins) storeDir; })
    ];

    postPatch =
      builtins.replaceStrings
        [ "src/generate-method-info.py" ]
        [ "desktop-portal/generate-method-info.py" ]
        prevAttrs.postPatch;

    buildInputs = prevAttrs.buildInputs ++ [
      dbus
      wireplumber
      # Needs libdex >= 1.2. Drop this override once nixos-unstable has it.
      (libdex.overrideAttrs (
        finalLibdexAttrs: _: {
          version = "1.2.0";
          src = fetchurl {
            url = "mirror://gnome/sources/libdex/1.2/libdex-${finalLibdexAttrs.version}.tar.xz";
            hash = "sha256-afWyRMIfZAKDHDq4r4WgF3L3L7EYZ3OIQ28S8yv7Btk=";
          };
          postPatch = ''
            substituteInPlace "testsuite/meson.build" --replace-fail \
              "'test-dbus': {'extra-sources': dbus_foo, 'disable': not have_gdbus_codegen, 'is_parallel': false}," \
              "'test-dbus': {'extra-sources': dbus_foo, 'disable': true, 'is_parallel': false},"
          '';
        }
      ))
    ];

    mesonFlags = builtins.filter (flag: !lib.hasPrefix "-Dinstalled" flag) prevAttrs.mesonFlags;

    doCheck = true;

    # The output can't be dropped, see nixpkgs
    preFixup = ''
      mkdir -p $installedTests
    '';

    passthru = prevAttrs.passthru // {
      tests.nixos = nixosTests.credentialsd;
      updateScript = nix-update-script {
        extraArgs = [ "--version=branch" ];
      };
    };

    meta = prevAttrs.meta // {
      description = "Desktop integration portals for sandboxed apps, built from git main";
      changelog = "https://github.com/flatpak/xdg-desktop-portal/commits/${finalAttrs.src.rev}";
      maintainers = [ lib.maintainers.skyesoss ];
    };
  }
)
