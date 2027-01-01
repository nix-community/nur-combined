let
  mkPackageSet = manifest: let
    inherit (manifest) byNameDir sourcesFile;
    packages = manifest.packages or [];
    platformPackages = manifest.platformPackages or {};
    python = manifest.python or {};
    pythonApplicationModuleNames = python.applicationModules or [];
    pythonApplicationNames = python.applications or [];
    darwinNixpkgsPythonLibraryNames = python.darwinNixpkgsLibraries or [];
    pythonLibraryNames = python.libraries or [];
    pythonModuleNames = pythonApplicationModuleNames ++ pythonLibraryNames;
    upstream = manifest.upstream or {};
    upstreamPackages = upstream.packages or [];
    upstreamPython = upstream.python or {};
    upstreamPythonLibraryNames = upstreamPython.libraries or [];
    upstreamDarwinPythonLibraryNames = upstreamPython.darwinLibraries or [];

    mkHelpers = pkgs: let
      inherit (pkgs) lib;
      sources = pkgs.callPackage sourcesFile {};

      packagePath = name:
        byNameDir + "/${lib.toLower (builtins.substring 0 2 name)}/${name}/package.nix";
      callByName = callPackage: name:
        callPackage (packagePath name);
      callByNameWithSource = callPackage: name:
        callByName callPackage name {source = sources.${name};};

      stripVersionPrefix = lib.removePrefix "v";
      needsUpgrade = pkg: version:
        lib.versionOlder (stripVersionPrefix (lib.getVersion pkg)) (stripVersionPrefix version);

      callUpstreamOverride = callPackage: prevSet: name: let
        path = packagePath name;
        prevPkg = prevSet.${name};
        source = sources.${name};
      in
        if builtins.pathExists path && needsUpgrade prevPkg source.version
        then
          callPackage path {
            ${name} = prevPkg;
            inherit source;
          }
        else prevPkg;

      mkUpstreamAttrs = include: callPackage: prevSet: names:
        builtins.listToAttrs (
          lib.concatMap (
            name:
              lib.optional (include (packagePath name) prevSet name) {
                inherit name;
                value = callUpstreamOverride callPackage prevSet name;
              }
          )
          names
        );

      mkUpstreamOverrides =
        mkUpstreamAttrs (path: prevSet: name:
          builtins.pathExists path && prevSet ? ${name});

      mkUpstreamPassthroughs =
        mkUpstreamAttrs (_path: prevSet: name:
          prevSet ? ${name} && (builtins.tryEval prevSet.${name}).success);

      pythonPackageOverrides = pyFinal: pyPrev:
        lib.genAttrs pythonModuleNames (callByNameWithSource pyFinal.callPackage)
        // lib.genAttrs darwinNixpkgsPythonLibraryNames (name:
          callByName pyFinal.callPackage name {nixpkgsPath = pkgs.path;})
        // mkUpstreamOverrides pyFinal.callPackage pyPrev upstreamPythonLibraryNames;

      mkTopLevel = callPackage: pyPackages:
        lib.genAttrs packages (callByNameWithSource callPackage)
        // lib.mapAttrs (name: systems:
          callByName callPackage name {
            sources = lib.genAttrs systems (system: sources."${name}-${system}");
          })
        platformPackages
        // lib.genAttrs pythonApplicationModuleNames (
          name: pyPackages.toPythonApplication pyPackages.${name}
        )
        // lib.genAttrs pythonApplicationNames (name:
          callByName callPackage name {
            python3Packages = pyPackages;
            source = sources.${name};
          });
    in {
      inherit
        lib
        mkTopLevel
        mkUpstreamOverrides
        mkUpstreamPassthroughs
        pythonPackageOverrides
        ;
    };
  in {
    overlay = final: prev: let
      helpers = mkHelpers prev;
    in
      helpers.mkTopLevel final.callPackage final.python3Packages
      // helpers.mkUpstreamOverrides final.callPackage prev upstreamPackages
      // {
        pythonPackagesExtensions =
          (prev.pythonPackagesExtensions or [])
          ++ [helpers.pythonPackageOverrides];
      };

    mkPackages = pkgs: let
      helpers = mkHelpers pkgs;
      inherit (helpers) lib;

      # Keep the new modules in one Python interpreter so they share a single scope.
      customPython = pkgs.python3.override {
        packageOverrides = helpers.pythonPackageOverrides;
      };
      pythonPackages = customPython.pkgs;

      darwinPythonPackages = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin (
        lib.getAttrs darwinNixpkgsPythonLibraryNames pythonPackages
      );

      upstreamPythonPackages = helpers.mkUpstreamPassthroughs pythonPackages.callPackage pythonPackages (
        upstreamPythonLibraryNames
        ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin upstreamDarwinPythonLibraryNames
      );
    in
      helpers.mkTopLevel pkgs.callPackage pythonPackages
      // helpers.mkUpstreamPassthroughs pkgs.callPackage pkgs upstreamPackages
      // {
        # Expose the modules without putting the entire customised set into NUR.
        python3Packages = lib.recurseIntoAttrs (
          lib.getAttrs pythonModuleNames pythonPackages
          // darwinPythonPackages
          // upstreamPythonPackages
        );
      };
  };
in
  (mkPackageSet (import ./manifest.nix))
  // {
    inherit mkPackageSet;
  }
