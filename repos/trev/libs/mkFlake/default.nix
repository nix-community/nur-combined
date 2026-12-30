{
  nixpkgs ? <nixpkgs>,
  systems ? [
    "aarch64-linux"
    "aarch64-darwin"
    "x86_64-linux"
  ],
  overlays ? import ../../overlays {
    inherit nixpkgs;
  },
  schemas ? import ../../schemas {
    inherit nixpkgs;
  },
  # Adds every package to checks as package_<name>, so nix flake check builds them
  packageChecks ? true,
}:

let
  inherit (nixpkgs) lib;
  darwinCross = import ./darwin-cross.nix { inherit lib; };

  # Flake output attributes that are not per-system
  globalAttrs = [
    "darwinConfigurations"
    "darwinModules"
    "homeConfigurations"
    "homeModules"
    "hydraJobs"
    "lib"
    "libs"
    "nixosConfigurations"
    "nixosModules"
    "overlays"
    "schemas"
    "templates"
  ];

  # Flake output attributes that can be cross-compiled
  crossAttrs = [
    "packages"
    "images"
    "appimages"
  ];

  # https://github.com/NixOS/nixpkgs/blob/master/lib/systems/examples.nix
  platforms = map lib.systems.elaborate [
    {
      config = "x86_64-unknown-linux-gnu";
    }
    {
      config = "x86_64-unknown-linux-musl";
      isStatic = true;
    }
    {
      config = "aarch64-unknown-linux-gnu";
    }
    {
      config = "aarch64-unknown-linux-musl";
      isStatic = true;
    }
    {
      config = "armv7l-unknown-linux-gnueabihf";
    }
    {
      config = "armv7l-unknown-linux-musleabihf";
      isStatic = true;
    }
    {
      config = "armv6l-unknown-linux-gnueabihf";
    }
    {
      config = "armv6l-unknown-linux-musleabihf";
      isStatic = true;
    }
    {
      config = "x86_64-w64-mingw32";
      libc = "ucrt";
    }
    {
      config = "aarch64-w64-mingw32";
      libc = "ucrt";
    }
    {
      config = "x86_64-apple-darwin";
      xcodePlatform = "MacOSX";
      platform = { };
    }
    {
      config = "arm64-apple-darwin";
      xcodePlatform = "MacOSX";
      platform = { };
    }
  ];

  nixpkgsOverlays = [
    overlays.packages
    overlays.images
    overlays.libs
    overlays.trev
    overlays.static-pie
    overlays.mingw
  ];

  nixpkgsConfig = {
    allowUnfree = true;
    allowDeprecatedx86_64Darwin = "force";
    android_sdk.accept_license = true;
  };

  mkPackages =
    localSystem:
    import nixpkgs {
      inherit localSystem;
      overlays = nixpkgsOverlays;
      config = nixpkgsConfig;
    };

  mkCrossPackages =
    localSystem: crossSystem:
    let
      localPlatform = lib.systems.elaborate localSystem;
      configuredCrossSystem = darwinCross.configureCrossSystem localPlatform crossSystem;
      isLinuxToDarwin = darwinCross.isLinuxToDarwin localPlatform configuredCrossSystem;
    in
    import nixpkgs {
      localSystem = localPlatform;
      crossSystem = configuredCrossSystem;
      overlays = lib.optional isLinuxToDarwin darwinCross.overlay ++ nixpkgsOverlays;
      config = nixpkgsConfig // lib.optionalAttrs isLinuxToDarwin darwinCross.config;
    };

  # Made once here rather than in each call, so flakes that are built with the same
  # mkFlake, like flakes that follow the same trevpkgs, share their package sets
  nativePackageSets = lib.genAttrs systems mkPackages;
  crossPackageSets = lib.genAttrs systems (
    system:
    builtins.listToAttrs (
      map (platform: lib.nameValuePair platform.config (mkCrossPackages system platform)) platforms
    )
  );

  # fixes the mainProgram attribute for windows packages
  fixWindows =
    package:
    if package == null then
      null
    else if package.stdenv.hostPlatform.isWindows then
      package.overrideAttrs (
        _: prev:
        let
          meta = prev.meta or { };
          mainProgram = meta.mainProgram or prev.pname or prev.name;
        in
        {
          meta = meta // {
            mainProgram = if lib.hasSuffix ".exe" mainProgram then mainProgram else "${mainProgram}.exe";
          };
        }
      )
    else
      package;

  # add dev otherwise the result will have the entire buildInputs closure
  # https://github.com/NixOS/nixpkgs/issues/83667
  fixStatic =
    package:
    if package == null then
      null
    else if package.stdenv.hostPlatform.isStatic then
      package.overrideAttrs (
        _: prev: {
          postFixup = prev.postFixup or "" + ''
            # HACK: Otherwise the result will have the entire buildInputs closure
            # injected by the pkgsStatic stdenv
            # <https://github.com/NixOS/nixpkgs/issues/83667>
            rm -f $out/nix-support/propagated-build-inputs
          '';
        }
      )
    else
      package;

  tryEval =
    package:
    let
      res = builtins.tryEval package;
    in
    if res.success then res.value else null;

  # Builds each package as a package_<name> check. Packages that set
  # passthru.packageCheck = false get a skipped stub instead of being filtered out,
  # so listing check names doesn't force every package
  mkPackageChecks =
    pkgs: packages:
    lib.mapAttrs' (
      name: package:
      lib.nameValuePair "package_${name}" (
        if package.packageCheck or true then
          package
        else
          pkgs.runCommand "package_${name}-skipped"
            {
              # Lets the checks schema skip building the stub
              passthru.skipped = true;
              meta.description = "Skipped: package ${name} opted out of checks";
            }
            ''
              echo "package ${name} opted out of checks, skipping"
              touch $out
            ''
      )
    ) packages;

  # Applies a merge operation across systems.
  eachSystemOp =
    op: systems: f:
    builtins.foldl' (op f) { } (
      if !builtins ? currentSystem || builtins.elem builtins.currentSystem systems then
        systems
      else
        # Add the current system if the --impure flag is used.
        systems ++ [ builtins.currentSystem ]
    );
in

# Builds a map from <attr>.value to <attr>.<system>.value for each system.
eachSystemOp (
  f: attrs: system:

  let
    # builtins.currentSystem can be added with --impure, and isn't in systems
    packages = nativePackageSets.${system} or (mkPackages system);
    userFlake = f system packages;

    # What packages get as `final`. Unlike self.packages, it still has the packages that
    # aren't available, since finding them reads every package's meta, so packages can read
    # each other's version and meta without infinite recursion
    finalPackages = withCrosses "packages" flake.packages;
    finalCheckPackages = withCheckCrosses flake.checkPackages;

    # Resolves the packages of a flake that has them as a function, and its checkPackages
    # overlay, into the packages as the checks build them: with its replacements, also in
    # the packages that depend on those. `final` is the native packages for every platform,
    # like self.packages, with the ones for other platforms in their attributes
    resolvePackages =
      flake:
      let
        packagesWith =
          final: if lib.isFunction flake.packages then flake.packages final else flake.packages;
      in
      flake
      // lib.optionalAttrs (flake ? packages) {
        packages = packagesWith finalPackages;
      }
      // lib.optionalAttrs (flake ? checkPackages) {
        checkPackages =
          let
            prev = packagesWith finalCheckPackages;
          in
          prev // flake.checkPackages finalCheckPackages prev;
      };

    flake = {
      inherit schemas;
      nixpkgs = packages;
    }
    // resolvePackages userFlake
    # Checks defined by the flake take precedence over generated package checks
    // lib.optionalAttrs (packageChecks && userFlake ? packages) {
      checks =
        mkPackageChecks packages (flake.checkPackages or flake.packages) // userFlake.checks or { };
    };

    crosses = map (
      platform:
      # Reuse the native package set for the local platform. Compare by config, since
      # lib.systems.equals also compares cross-only attributes like xcodePlatform, which
      # would make nixpkgs cross-compile darwin to itself.
      if
        platform.config == packages.stdenv.hostPlatform.config
        && platform.isStatic == packages.stdenv.hostPlatform.isStatic
      then
        {
          inherit packages platform flake;
        }
      else
        let
          packages = crossPackageSets.${system}.${platform.config} or (mkCrossPackages system platform);
        in
        {
          inherit packages platform;
          flake = resolvePackages (f system packages);
        }
    ) platforms;

    # The cross-compiled variants of a package, by platform. Keep the platform names static
    # and leave unavailable platforms as null. mkDerivation merges passthru into the
    # package, so filtering out the nulls would make reading any attribute of the package
    # evaluate nixpkgs for every cross platform
    crossVariants =
      key: name:
      builtins.listToAttrs (
        map (cross: {
          name = cross.platform.config;
          value =
            let
              crossPackage = builtins.tryEval cross.flake.${key}.${name};
              available =
                if crossPackage.success then
                  builtins.tryEval (lib.meta.availableOn cross.platform crossPackage.value)
                else
                  {
                    success = true;
                    value = false;
                  };
            in
            if available.success then
              if available.value then
                tryEval (darwinCross.fixPackage cross.packages (fixWindows (fixStatic crossPackage.value)))
              else
                null
            else
              builtins.warn "Failed to evaluate availability of ${key}.${name} for ${cross.platform.config}" null;
        }) crosses
      );

    withCrosses =
      key:
      builtins.mapAttrs (
        name: package:
        package.overrideAttrs (
          _: prev: {
            passthru = (prev.passthru or { }) // crossVariants key name;
          }
        )
      );

    # A replacement can be one output of a derivation, which overrideAttrs would turn into
    # its default output
    withCheckCrosses = builtins.mapAttrs (name: package: package // crossVariants "checkPackages" name);

    # Drops outputs that are not available on this system. Outputs that fail to evaluate
    # are kept, so using them throws their own error, which tryEval can't return, rather
    # than a missing attribute
    filterAvailable =
      key:
      lib.filterAttrs (
        name: package:
        let
          res = builtins.tryEval package;
        in
        if res.success then
          let
            available = builtins.tryEval (lib.meta.availableOn packages.stdenv.hostPlatform package);
          in
          if available.success then
            available.value
          else
            builtins.warn "Failed to evaluate availability of ${key}.${name} for system ${system}" true
        else
          builtins.warn "Failed to evaluate ${key}.${name} for system ${system}" true
      ) flake.${key};
  in

  builtins.foldl' (
    attrs: key:

    # Set as <attr>.value
    if builtins.elem key globalAttrs then
      attrs
      // {
        ${key} = (attrs.${key} or { }) // flake.${key};
      }

    # Set as <attr>.<system>.value that merges cross-compilation outputs for each system
    else if builtins.elem key crossAttrs then
      attrs
      // {
        ${key} = (attrs.${key} or { }) // {
          ${system} = withCrosses key (filterAvailable key);
        };
      }

    # Set as <attr>.<system>.value
    else
      attrs
      // {
        ${key} =
          (attrs.${key} or { })
          //
            lib.optionalAttrs
              (!lib.isDerivation flake.${key} || lib.meta.availableOn packages.stdenv.hostPlatform flake.${key})
              {
                ${system} =
                  # Replace unavailable checks with a stub instead of filtering them out,
                  # so listing check names doesn't force every check
                  if key == "checks" then
                    builtins.mapAttrs (
                      name: check:
                      if lib.meta.availableOn packages.stdenv.hostPlatform check then
                        check
                      else
                        packages.runCommand "${name}-skipped"
                          {
                            # Lets the checks schema skip building the stub
                            passthru.skipped = true;
                            meta.description = "Skipped: ${name} is not available on ${system}";
                          }
                          ''
                            echo "${name} is not available on ${system}, skipping"
                            touch $out
                          ''
                    ) flake.${key}
                  else if key == "checkPackages" then
                    withCheckCrosses (filterAvailable key)
                  else if key == "devShells" then
                    filterAvailable key
                  else
                    flake.${key};
              };
      }
  ) attrs (builtins.attrNames flake)
) systems
