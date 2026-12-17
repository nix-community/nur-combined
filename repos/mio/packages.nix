# please put certain same name packages in default.nix to avoid accident overrides or infinite recursion

{
  pkgs ? import <nixpkgs> {
    config.allowUnfree = true;
    config.android_sdk.accept_license = true;
  },
  on-nur-search ? true,
  inputs ? { },
  fetchMode ? false,
}:
with (import ./private.nix { inherit pkgs; });
let
  nonurbot = x: if on-nur-search then null else x;
  lib = pkgs.lib // import ./lib { inherit pkgs; };
  newScope = scope: pkgs.newScope ({ inherit inputs v3override; } // scope);
  byName = lib.makeScope newScope (
    self:
    let
      readDir = builtins.readDir ./by-name;
      packageFiles = builtins.listToAttrs (
        builtins.concatLists (
          map (
            dir:
            if builtins.stringLength dir == 2 && readDir.${dir} == "directory" then
              let
                entries = builtins.readDir (./by-name + "/${dir}");
              in
              map (name: {
                inherit name;
                value = ./by-name + "/${dir}/${name}/package.nix";
              }) (builtins.filter (name: entries.${name} == "directory") (builtins.attrNames entries))
            else
              [ ]
          ) (builtins.attrNames readDir)
        )
      );
    in
    (lib.mapAttrs (_: packagePath: self.callPackage packagePath { }) packageFiles)
    // {
      aria2-wrapped = self.callPackage ./by-name/ar/aria2-wrapped/package.nix {
        aria2 = self.aria2_patched;
      };
      fetchurlAria2 = self.callPackage ./by-name/fe/fetchurlAria2/package.nix {
        aria2 = self.aria2-wrapped;
      };
      nixpkgs_pkgs = pkgs;
      mkCutefishDerivation = self.callPackage ./pkgs/desktops/cutefish/mk.nix { };
      ocamlPackages =
        (pkgs.ocaml-ng.ocamlPackages_5_4.overrideScope (
          oself: osuper: {
            nunchaku = pkgs.lib.callPackageWith (pkgs // oself) ./pkgs/development/ocaml-modules/nunchaku { };
            smbc = pkgs.lib.callPackageWith (pkgs // oself) ./pkgs/development/ocaml-modules/smbc { };
            saturn = osuper.saturn.overrideAttrs (_: {
              doCheck = false;
            });
            grace = osuper.grace.overrideAttrs (old: {
              version = "0.4.1";
              src = pkgs.fetchFromGitHub {
                owner = "johnyob";
                repo = "grace";
                rev = "0.4.1";
                hash = "sha256-LYy10L2JZr4juy6she888bqX8YyBe2R4WseYnyupWrQ=";
              };
              propagatedBuildInputs = (old.propagatedBuildInputs or [ ]) ++ [ osuper.yojson ];
              doCheck = false;
            });
          }
        ))
        // {
          recurseForDerivations = false;
        };
    }
    // lib.optionalAttrs fetchMode {
      requireFileT =
        {
          id ? "",
          name ? id,
          url ? "magnet:?xt=urn:btih:${id}",
          ...
        }@args:
        pkgs.fetchtorrent (
          removeAttrs (
            args
            // {
              inherit url name;
              backend = "transmission";
              config = {
                "peer-limit-global" = 1000;
                "peer-limit-per-torrent" = 500;
              }
              // (args.config or { });
            }
          ) [ "id" ]
        );
    }
  );
  exportedByName = builtins.removeAttrs byName [
    "ocamlPackages"
    "mkCutefishDerivation"
  ];
in
exportedByName
// (with byName; rec {

  wireguird = goV3OverrideAttrs (pkgs.callPackage ./pkgs/wireguird { });
  graphene-hardened-malloc = v3overrideAttrs pkgs.graphene-hardened-malloc;

  cheip-os = cheip-shell.overrideAttrs (old: {
    passthru = builtins.removeAttrs (old.passthru or { }) [
      "updateScript"
      "tests"
    ];
  });

  miodroid-nftables = (miodroid.override { withNftables = true; }).overrideAttrs (old: {
    passthru = builtins.removeAttrs (old.passthru or { }) [
      "updateScript"
      "tests"
    ];
  });
  miodroid-iptables = (miodroid.override { withNftables = false; }).overrideAttrs (old: {
    passthru = builtins.removeAttrs (old.passthru or { }) [
      "updateScript"
      "tests"
    ];
  });
  miodroid-nvidia =
    if pkgs.stdenv.hostPlatform.system == "x86_64-linux" then
      miodroid.override { withNvidia = true; }
    else
      null;

  # https://github.com/a1ive/grub — a1ive's GRUB fork with mouse/touchscreen support
  # (efi_mouse + ps2mouse modules). Archived upstream but buildable.
  grub2-a1ive =
    let
      # a1ive's fork requires this specific gnulib revision (different from nixpkgs grub2)
      gnulib-a1ive = pkgs.fetchgit {
        url = "https://git.savannah.gnu.org/git/gnulib.git";
        rev = "d271f868a8df9bbec29049d01e056481b7a1a263";
        hash = "sha256-AON1MEfEbSTZMeDDwawRDUD22/4+jIiWYnk35xg7ZSk=";
      };
    in
    pkgs.grub2_efi.overrideAttrs (old: {
      src = pkgs.fetchFromGitHub {
        owner = "a1ive";
        repo = "grub";
        rev = "77322411ddd574b461ca7c2b666c881bae51d8bd";
        hash = "sha256-YH3569EqFna4cY5I+YXct+mcRECFvTVeVbOJUdl5oVA=";
      };
      patches = [ ];
      # Fix GCC-15 / C23 keyword conflicts with gnulib's stdbool by enforcing gnu11
      # Disable Werror since the older a1ive fork triggers warnings in newer GCC
      env.NIX_CFLAGS_COMPILE = "-std=gnu11 -Wno-error";
      configureFlags = builtins.filter (f: f != "--enable-grub-mount") (old.configureFlags or [ ]) ++ [
        "--disable-nls"
      ];
      preConfigure = ''
        chmod -R u+w .
        # gnulib-tool writes into its own srcdir, so give it a writable copy
        cp -r ${gnulib-a1ive} gnulib-writable
        chmod -R u+w gnulib-writable
        # stub missing dist-only file
        mkdir -p docs
        touch docs/org.gnu.grub.policy
        # remove po from SUBDIRS to completely skip translations build
        sed -i 's/ po / /g' Makefile.am
        # bootstrap populates grub-core/lib/gnulib/ but then fails at autoreconf
        # because Makefile.util.am doesn't exist yet in a git checkout — that's OK
        ./bootstrap --no-git --gnulib-srcdir=gnulib-writable || true
        # now generate Makefile.util.am + grub-core/Makefile.core.am via Python,
        # then run autoreconf properly
        bash ./autogen.sh
      '';
      # skip 'make dist' in postConfigure — the a1ive fork lacks some dist-only targets
      postConfigure = "";
      postBuild = "";
    });

  minetest591 = pkgs.callPackage ./pkgs/minetest591 {
    stdenv = v3Optimizations pkgs.clangStdenv;
  };
  minetest591client = minetest591.override { buildServer = false; };
  minetest591server = minetest591.override { buildClient = false; };
  minetest580 = pkgs.callPackage ./pkgs/minetest580 {
    irrlichtmt = pkgs.callPackage ./pkgs/irrlichtmt {
      stdenv = v3Optimizations pkgs.clangStdenv;
    };
    stdenv = v3Optimizations pkgs.clangStdenv;
  };
  minetest580client = minetest580.override { buildServer = false; };
  minetest580-touch = minetest580.override {
    buildServer = false;
    withTouchSupport = true;
  };
  minetest580server = minetest580.override { buildClient = false; };
  # https://github.com/musescore/MuseScore/pull/21874
  # https://github.com/adazem009/MuseScore/tree/piano_keyboard_playing_notes
  # broken on nixpkgs between a98f368960a921d4fdc048e3a2401d12739bc1f9 and 7fd9583d8c174ecc7ac0094bed29bde80135c876
  # broken by qt 6.10.0 -> 6.10.1 update
  # https://github.com/NixOS/nixpkgs/compare/a98f368960a921d4fdc048e3a2401d12739bc1f9%E2%80%A67fd9583d8c174ecc7ac0094bed29bde80135c876
  musescore-adazem009 = v3override (
    pkgs.musescore.overrideAttrs (old: {
      version = "4.4.0-piano_keyboard_playing_notes";
      src = pkgs.fetchFromGitHub {
        owner = "adazem009";
        repo = "MuseScore";
        rev = "e3de9347f6078f170ddbfa6dcb922f72bb7fef88";
        hash = "sha256-1HvwkolmKa317ozprLEpo6v/aNX75sEdaXHlt5Cj6NA=";
      };
      patches = [
        ./patches/piano_keyboard_playing_notes.patch
        ./patches/musescore-qt610.patch
      ];
      preConfigure = "";
    })
  );
  # https://github.com/musescore/MuseScore/pull/28073
  # https://github.com/githubwbp1988/MuseScore/tree/alex
  # https://github.com/githubwbp1988/MuseScore/tree/develop
  # audit: https://github.com/musescore/MuseScore/compare/main...githubwbp1988:MuseScore:develop
  musescore-alex = v3override (
    pkgs.musescore.overrideAttrs (old: {
      version = "4.6.3-alex-unstable-20260417";
      src = pkgs.fetchFromGitHub {
        owner = "githubwbp1988";
        repo = "MuseScore";
        rev = "076b5ccac40cf25ce24f6cd480a6c0eae3311ace";
        hash = "sha256-VMysCO9LlNX8aiqBZtsseF6224RY20AXJMq8xrjnaR4=";
      };
      patches = [
        # Fix build with Qt >= 6.12: qmlcachegen files must not be compiled in
        # unity builds because Qt 6.12 added QQmlPrivate::AOTLookupValidation::Type
        # which clashes with muse::extensions::Type when both end up in the same
        # unity TU. See: https://github.com/NixOS/nixpkgs/pull/576411
        ./patches/musescore-qt612-qmlcachegen.patch
      ];
      preConfigure = "";
    })
  );

  cider = pkgs.callPackage ./pkgs/cider {
    electron = electron_castlabs_38;
  };

  local-ai-cuda = local-ai.override { with_cublas = true; };
  mdbook-generate-summary = v3overrideAttrs (pkgs.callPackage ./pkgs/mdbook-generate-summary { });
  gifcurry = nonurbot (pkgs.callPackage ./pkgs/gifcurry { });

  layan-sddm = nodarwin (pkgs.callPackage ./pkgs/layan-sddm { });
  zw3d = pkgs.callPackage ./pkgs/zw3d {
    notoFontsCjk = pkgs.noto-fonts-cjk-sans;
  };
  chatgpt-pake = pkgs.callPackage ./pkgs/chatgpt-pake/package.nix {
    inherit makePakeApp;
  };
  apple-music-pake = pkgs.callPackage ./pkgs/apple-music-pake/package.nix {
    inherit makePakeApp;
  };
  google-maps-pake = pkgs.callPackage ./pkgs/google-maps-pake/package.nix {
    inherit makePakeApp;
  };
  apple-music-desktop = pkgs.callPackage ./pkgs/apple-music-desktop/package.nix {
    electron = electron_castlabs_38;
  };

  polkit126 = (pkgs.callPackage ./pkgs/polkit/package.nix { }).override (prev: {
    doCheck = false; # something wrong with check pharse after last staging-next merge. checking not terminate. 20260225
  });

  prismlauncher-diegiwg =
    let
      # https://github.com/NixOS/nixpkgs/blob/ab0821a8289da5bd2cde49ae89cbf6db1e5931ae/pkgs/by-name/pr/prismlauncher/package.nix#L41
      msaClientID = null;
      prismlauncher = pkgs.prismlauncher;
      prismlauncher-unwrapped = pkgs.prismlauncher-unwrapped;
    in
    prismlauncher.overrideAttrs (old: {
      paths = [
        # https://github.com/NixOS/nixpkgs/blob/ab0821a8289da5bd2cde49ae89cbf6db1e5931ae/pkgs/by-name/pr/prismlauncher/package.nix#L61
        (v3overrideAttrs (
          (prismlauncher-unwrapped.override { inherit msaClientID; }).overrideAttrs (old': {
            patches = (old.patches or [ ]) ++ [
              (pkgs.fetchpatch {
                name = "12a.patch";
                url = "https://github.com/PrismLauncher/PrismLauncher/commit/12acabdb57ba6f12fcf9047c28ec8afa7a4fb970.patch";
                hash = "sha256-t+sanKiSEuqmshy6Y+Y9tfpDf+7L3A8d0CBcA+oqLUs=";
              })
              (pkgs.fetchpatch {
                name = "911.patch";
                url = "https://github.com/PrismLauncher/PrismLauncher/commit/911c0f3593dd6b825f6d91900e48bdf3b59ad3a9.patch";
                hash = "sha256-mCkZ613f7kvMQTW+UOi2dcnvzHg/c2vhPcPGCvdz+0k=";
              })
            ];
          })
        ))
      ];
    });

  # https://github.com/NixOS/nixpkgs/issues/10165
  # https://discourse.nixos.org/t/what-is-your-approach-to-packaging-wine-applications-with-nix-derivations/12799/1
  # Acrobat defaults to virtualDesktop=true (AUR: tab bar needs it).
  adobe-acrobat-reader_noVirtualDesktop = adobe-acrobat-reader.override {
    virtualDesktop = false;
  };
  # Compat alias: virtual desktop is now the default (was a separate override).
  adobe-acrobat-reader_virtualDesktop = adobe-acrobat-reader;

  # CapCut defaults to virtualDesktop=true (black preview overlay workaround).
  # Default `capcut` is 3.9.0.1459 (CapNoeh / WineHQ Silver).
  capcut_noVirtualDesktop = capcut.override {
    virtualDesktop = false;
  };

  # CapCut 5.7.0.2112 — WineHQ Bronze (iId=42553; AppDB lists nearby 5.7.1.2152).
  # Same folder pre-create + virtual desktop; keep auto-update blocked vs CapCut 9.x.
  # Installer index: https://gist.github.com/HungHT1890/5b325526eca01011a1d8bd929c7dffbb
  capcut_5 = capcut.override {
    pname = "capcut-5";
    version = "5.7.0.2112";
    installerName = "CapCut_5_7_0_2112_capcutpc_0_creatortool.exe";
    installerUrls = [
      "https://web.archive.org/web/20250217121038if_/https://lf16-capcut.faceulv.com/obj/capcutpc-packages-us/packages/CapCut_5_7_0_2112_capcutpc_0_creatortool.exe"
      "https://lf16-capcut.faceulv.com/obj/capcutpc-packages-us/packages/CapCut_5_7_0_2112_capcutpc_0_creatortool.exe"
    ];
    hash = "sha256-7tHtNZoU+RQpgQZRD2xe7dzz+anWCOhCiooHp26bFvs=";
    configLeaf = "capcut-5";
    desktopName = "CapCut 5";
    downloadPage = "https://appdb.winehq.org/objectManager.php?sClass=version&iId=42553";
  };

  capcut_5_noVirtualDesktop = capcut_5.override {
    virtualDesktop = false;
  };

  wineshell-wine64 = wineshell.override {
    wine = pkgs.wine64Packages.stableFull;
    wineArch = "win64";
    wineFlavor = "wine64";
  };

  wineshell-wineWow64 = wineshell.override {
    wine = pkgs.wineWow64Packages.stableFull;
    wineArch = "win64";
    wineFlavor = "wineWow64";
  };

  wineshell-wine = wineshell.override {
    wine = pkgs.winePackages.stableFull;
    wineArch = "win32";
    wineFlavor = "wine";
  };

  wineshell-wine64-base = wineshell.override {
    wine = pkgs.wine64Packages.base;
    wineArch = "win64";
    wineFlavor = "wine64";
    enableMonoBootPrompt = false;
  };

  wineshell-wineWow64-base = wineshell.override {
    wine = pkgs.wineWow64Packages.base;
    wineArch = "win64";
    wineFlavor = "wineWow64";
    enableMonoBootPrompt = false;
  };

  wineshell-wine-base = wineshell.override {
    wine = pkgs.winePackages.base;
    wineArch = "win32";
    wineFlavor = "wine";
    enableMonoBootPrompt = false;
  };

  wineshell-wine64-vulkan = wineshell-wine64.override {
    enableVulkan = true;
  };

  wineshell-wineWow64-vulkan = wineshell-wineWow64.override {
    enableVulkan = true;
  };

  wineshell-wine-vulkan = wineshell-wine.override {
    enableVulkan = true;
  };

  wineshell-wine64-base-vulkan = wineshell-wine64-base.override {
    enableVulkan = true;
  };

  wineshell-wineWow64-base-vulkan = wineshell-wineWow64-base.override {
    enableVulkan = true;
  };

  wineshell-wine-base-vulkan = wineshell-wine-base.override {
    enableVulkan = true;
  };
})
// (lib.optionalAttrs (!on-nur-search) (
  with byName;
  rec {

    jetbrains_idea-oss = pkgs.callPackage ./pkgs/jetbrains_idea-oss/package.nix { };
    intellij-idea-oss = jetbrains_idea-oss;
    idea-oss = jetbrains_idea-oss;

    forku-chatgpt = v3overrideAttrs (pkgs.callPackage ./pkgs/forku-chatgpt/package.nix { });
  }
))
