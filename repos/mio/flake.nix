{
  description = "My personal NUR repository";
  #inputs.nixpkgs.url = "github:NixOS/nixpkgs/master";
  #inputs.nixpkgs.url = "github:NixOS/nixpkgs/a98f368960a921d4fdc048e3a2401d12739bc1f9";
  #inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  inputs.nixpkgs.url = "https://nixos.org/channels/nixpkgs-unstable/nixexprs.tar.zst";
  #inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable-small";
  # The nova-nix source tree supplies the native Windows stdenv.  It is not a
  # flake, so it is fetched as a plain source input; flake-compat.nix resolves
  # it for nova-nix, which has no flake support.  The URL tracks the branch and
  # flake.lock pins the revision.
  inputs.nova-nix-src = {
    url = "github:Novavero-AI/nova-nix";
    flake = false;
  };
  inputs.zen-browser-flake = {
    url = "github:0xc000022070/zen-browser-flake";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  inputs.claude-desktop-src = {
    url = "github:aaddrick/claude-desktop-debian/v3.3.21+claude6.28899.6";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
  };
  inputs.kytyps5-nixpkgs = {
    url = "https://nixos.org/channels/nixpkgs-26.05-darwin/nixexprs.tar.zst";
  };
  inputs.wawona = {
    url = "github:Wawona/Wawona/master";
  };
  outputs =
    inputs@{
      self,
      nixpkgs,
      nova-nix-src,
      zen-browser-flake,
      claude-desktop-src,
      kytyps5-nixpkgs,
      wawona,
    }:
    let
      forAllSystems = nixpkgs.lib.genAttrs nixpkgs.lib.systems.flakeExposed;
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
          config.android_sdk.accept_license = true;
          config.permittedInsecurePackages = [
            "python-2.7.18"
          ];
        };
      packagesFor =
        system:
        let
          packages = import ./default.nix {
            pkgs = pkgsFor system;
            inherit inputs;
            on-nur-search = false;
          };
        in
        nixpkgs.lib.filterAttrs (_: v: nixpkgs.lib.isDerivation v) packages;
    in
    {
      # Built by nova-nix on Windows from the repository root:
      #   nova-nix build default.nix -A notepad-plus-plus --store C:\nix\store
      # Also reachable from the flake as
      # `nix eval .#windowsPackages.notepad-plus-plus.drvPath`.
      windowsPackages = {
        notepad-plus-plus = import ./windows.nix { inherit nova-nix-src; };
      };
      legacyPackages = forAllSystems (
        system:
        import ./default.nix {
          pkgs = pkgsFor system;
          inherit inputs;
          on-nur-search = false;
        }
      );
      packages = forAllSystems packagesFor;
      nixosModules = import ./modules;
      homeModules = import ./home-modules;
      homeManagerModules = self.homeModules;
      cached = forAllSystems (system: self.legacyPackages.${system}.cached-set);
      # The miodroid NixOS VM tests are the only real gate on that fork: they
      # boot Android in a container in both rootful and rootless mode and wait
      # for sys.boot_completed.  They are x86_64-only (the OTA images are
      # x86_64) and heavy: each run downloads ~1.5 GiB of images and needs KVM.
      checks.x86_64-linux =
        let
          packages = self.legacyPackages.x86_64-linux;
          cutefishTests = nixpkgs.legacyPackages.x86_64-linux.callPackage ./pkgs/desktops/cutefish/tests.nix {
            cutefishModule = self.nixosModules.cutefish;
          };
          packageTests = builtins.concatLists (
            map (
              packageName:
              let
                package = packages.${packageName};
              in
              if nixpkgs.lib.isDerivation package && package ? tests && builtins.isAttrs package.tests then
                map (testName: {
                  name = "${packageName}-${testName}";
                  value = package.tests.${testName};
                }) (builtins.attrNames package.tests)
              else
                [ ]
            ) (builtins.attrNames packages)
          );
        in
        builtins.listToAttrs packageTests
        // {
          cutefish = cutefishTests.basic;
          cutefish-dm = cutefishTests.dm;
          cutefish-dm-greeter = cutefishTests.greeter;
          cutefish-dm-splash = cutefishTests.splash;
          cutefish-reef-coteditor = cutefishTests.reef-coteditor;
          # lastbook_patched: boot the app under Xvfb and screenshot setup.
          lastbook-patched-setup =
            nixpkgs.legacyPackages.x86_64-linux.callPackage ./by-name/la/lastbook_patched/vm-test.nix
              {
                lastbook = packages.lastbook_patched;
              };
          # quibble: boot each variant under OVMF and check the loader keeps the
          # console and draws its menu (see by-name/qu/quibble/vm-test.nix).
          quibble-vm-boot = nixpkgs.legacyPackages.x86_64-linux.callPackage ./by-name/qu/quibble/vm-test.nix {
            quibble = packages.quibble;
          };
          quibble-patched-vm-boot =
            nixpkgs.legacyPackages.x86_64-linux.callPackage ./by-name/qu/quibble/vm-test.nix
              {
                quibble = packages.quibble_patched;
              };
          quibble-win11-vm-boot =
            nixpkgs.legacyPackages.x86_64-linux.callPackage ./by-name/qu/quibble/vm-test.nix
              {
                quibble = packages.quibble_win11;
              };
          quibble-win11-patched-vm-boot =
            nixpkgs.legacyPackages.x86_64-linux.callPackage ./by-name/qu/quibble/vm-test.nix
              {
                quibble = packages.quibble_win11_patched;
              };
          # windows11-iso-vm-boot: boot Microsoft's Windows 11 25H2 ISO under
          # OVMF and check that Windows' boot environment draws its screen (see
          # by-name/qu/quibble_win11/windows-iso-vm-test.nix).
          windows11-iso-vm-boot =
            nixpkgs.legacyPackages.x86_64-linux.callPackage ./by-name/qu/quibble_win11/windows-iso-vm-test.nix
              { };
          zfs-uefi-crypto =
            nixpkgs.legacyPackages.x86_64-linux.callPackage ./by-name/zf/zfs-uefi/crypto-kat.nix
              { };
          # zfs-uefi: create a real pool in a ZFS VM (plain and encrypted
          # datasets) and run the reader against it natively.  KVM makes this
          # quick; without it QEMU falls back to TCG and the check is slow but
          # still passes.
          zfs-uefi-reader =
            let
              p = nixpkgs.legacyPackages.x86_64-linux;
            in
            p.callPackage ./by-name/zf/zfs-uefi/reader-test.nix {
              runNixOSTest = p.testers.runNixOSTest;
              nativeReader = p.callPackage ./by-name/zf/zfs-uefi/native-reader.nix {
                zfs-uefi = packages.zfs-uefi;
              };
            };
          # zfs-uefi-encrypted-efi-boot: create an encrypted pool in a ZFS VM,
          # then boot quibble + zfs.efi against it and check that the driver
          # prompts for and loads the dataset key (see efi-boot-test.nix).
          zfs-uefi-encrypted-efi-boot =
            let
              p = nixpkgs.legacyPackages.x86_64-linux;
            in
            p.callPackage ./by-name/zf/zfs-uefi/efi-boot-test.nix {
              runNixOSTest = p.testers.runNixOSTest;
              quibble = packages.quibble_win11_patched;
              zfs-uefi = packages.zfs-uefi;
            };
        };
      cached-cuda = forAllSystems (
        system:
        let
          ppp = import ./default.nix {
            pkgs = import nixpkgs {
              config.allowUnfree = true;
              config.android_sdk.accept_license = true;
              config.cudaSupport = true;
              inherit system;
            };
            inherit inputs;
          };
        in
        ppp.cached-set
      );
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
