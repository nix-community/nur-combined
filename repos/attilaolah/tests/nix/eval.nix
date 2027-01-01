{
  root,
  namesJson ? "[]",
  fixtureRoot ? "",
}: let
  flake = builtins.getFlake ("path:" + root);
  patchedNixpkgs = flake.inputs.nixpkgs-patcher.lib.patchNixpkgs {
    system = builtins.currentSystem;
    inherit (flake) inputs;
    inherit (flake.inputs) nixpkgs;
  };
  systems = builtins.attrNames flake.devShells;
  names = builtins.fromJSON namesJson;

  inspectExports = makeInspector:
    builtins.listToAttrs (
      map (system: {
        name = system;
        value = let
          pkgs = import patchedNixpkgs {inherit system;};
          packages = import (root + "/default.nix") {inherit pkgs;};
          inspect = makeInspector pkgs;
          inspectName = name:
            (pkgs.lib.optional (builtins.hasAttr name packages) (inspect name packages.${name}))
            ++ (
              pkgs.lib.optional (builtins.hasAttr name packages.python3Packages) (
                inspect ("python3Packages." + name) packages.python3Packages.${name}
              )
            );
        in
          builtins.listToAttrs (
            map (name: {
              inherit name;
              value = inspectName name;
            })
            names
          );
      })
      systems
    );
in {
  flakeOverlay = {
    packagesBySystem = builtins.mapAttrs (_: builtins.attrNames) (flake.packages or {});
    systems = builtins.listToAttrs (
      map (system: {
        name = system;
        value = let
          basePkgs = import patchedNixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
          overlaidPkgs = import patchedNixpkgs {
            inherit system;
            config.allowUnfree = true;
            overlays = [flake.overlays.default];
          };
          nur = import (root + "/default.nix") {pkgs = basePkgs;};
          topLevelNames = builtins.attrNames (
            basePkgs.lib.filterAttrs (_: basePkgs.lib.isDerivation) nur
          );
          pythonModuleNames = builtins.attrNames (
            basePkgs.lib.filterAttrs (_: basePkgs.lib.isDerivation) nur.python3Packages
          );
        in {
          topLevelMatch = builtins.all (name: overlaidPkgs.${name}.drvPath == nur.${name}.drvPath) topLevelNames;
          pythonModulesMatch =
            builtins.all (
              name: overlaidPkgs.python3Packages.${name}.drvPath == nur.python3Packages.${name}.drvPath
            )
            pythonModuleNames;
          preservesPytest = basePkgs.lib.isDerivation overlaidPkgs.python3Packages.pytest;
          extendsPython316 = basePkgs.lib.isDerivation overlaidPkgs.python316Packages.types-pexpect;
        };
      })
      systems
    );
  };

  nurNoPkgsOverlay = let
    nurNoPkgs = import (root + "/default.nix") {pkgs = null;};
    system = builtins.head systems;
    overlaidPkgs = import patchedNixpkgs {
      inherit system;
      config.allowUnfree = true;
      overlays = [nurNoPkgs.overlays.default];
    };
    flakeOverlaidPkgs = import patchedNixpkgs {
      inherit system;
      config.allowUnfree = true;
      overlays = [flake.overlays.default];
    };
  in {
    onlyOverlays = builtins.attrNames nurNoPkgs == ["overlays"];
    matchesFlakeOverlay =
      overlaidPkgs.mcp-atlassian.drvPath
      == flakeOverlaidPkgs.mcp-atlassian.drvPath
      && overlaidPkgs.python3Packages.pypac.drvPath == flakeOverlaidPkgs.python3Packages.pypac.drvPath;
  };

  unpatchedNUR = builtins.listToAttrs (
    map (system: let
      base = import flake.inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
      overlaid = import flake.inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
        overlays = [flake.overlays.default];
      };
      nur = import (root + "/default.nix") {pkgs = base;};
      names = ["dukpy" "markdown-to-confluence" "mcp-atlassian"];
      pythonNames = ["dukpy" "markdown-to-confluence" "pypac"];
      available = set: name: set ? ${name} && (builtins.tryEval set.${name}).success;
    in {
      name = system;
      value = {
        topExportsMatch = builtins.all (name: (nur ? ${name}) == available base name) names;
        pythonExportsMatch = builtins.all (name: (nur.python3Packages ? ${name}) == available base.python3Packages name) pythonNames;
        topOverlayPreserved =
          builtins.all (name:
            if available base name
            then overlaid.${name}.drvPath == base.${name}.drvPath
            else !(available overlaid name))
          names;
        pythonOverlayPreserved =
          builtins.all (name:
            if available base.python3Packages name
            then overlaid.python3Packages.${name}.drvPath == base.python3Packages.${name}.drvPath
            else !(available overlaid.python3Packages name))
          pythonNames;
        darwinExportMatches =
          (nur.python3Packages ? pyobjc-framework-SystemConfiguration)
          == (base.stdenv.hostPlatform.isDarwin && available base.python3Packages "pyobjc-framework-SystemConfiguration");
        unrelatedExportWorks = base.lib.isDerivation nur.python3Packages.sgblur;
      };
    })
    systems
  );

  patchedDarwinExport = builtins.listToAttrs (
    map (system: let
      pkgs = import patchedNixpkgs {inherit system;};
      nur = import (root + "/default.nix") {inherit pkgs;};
      name = "pyobjc-framework-SystemConfiguration";
    in {
      name = system;
      value = {
        exported = nur.python3Packages ? ${name};
        matchesBase =
          if pkgs.stdenv.hostPlatform.isDarwin
          then nur.python3Packages.${name}.drvPath == pkgs.python3Packages.${name}.drvPath
          else true;
      };
    })
    systems
  );

  packageMaintainers = inspectExports (pkgs: attribute: package: {
    inherit attribute;
    isDerivation = pkgs.lib.isDerivation package;
    hasAttila =
      pkgs.lib.isDerivation package
      && builtins.elem pkgs.lib.maintainers.attila (package.meta.maintainers or []);
  });

  packageSourceProvenance = inspectExports (pkgs: let
    validTypes = builtins.attrValues pkgs.lib.sourceTypes;
  in
    attribute: package: let
      provenance = package.meta.sourceProvenance or null;
    in {
      inherit attribute;
      isDerivation = pkgs.lib.isDerivation package;
      hasSourceProvenance =
        pkgs.lib.isDerivation package
        && builtins.isList provenance
        && provenance != []
        && builtins.all (sourceType: builtins.elem sourceType validTypes) provenance;
    });

  upstreamPackages = let
    manifest = import (root + "/lib/manifest.nix");
    upstream = manifest.upstream or {};
    topNames = upstream.packages or [];
    pyNames = (upstream.python or {}).libraries or [];
    stripV = pkgs: pkgs.lib.removePrefix "v";
    overrideExists = pkgs: name:
      builtins.pathExists (
        manifest.byNameDir + "/${pkgs.lib.toLower (builtins.substring 0 2 name)}/${name}/package.nix"
      );
  in
    builtins.listToAttrs (
      map (system: {
        name = system;
        value = let
          basePkgs = import patchedNixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
          overlaidPkgs = import patchedNixpkgs {
            inherit system;
            config.allowUnfree = true;
            overlays = [flake.overlays.default];
          };
          nur = import (root + "/default.nix") {pkgs = basePkgs;};
          sources = basePkgs.callPackage manifest.sourcesFile {};
          inspect = scope: baseSet: overlaidSet: nurSet: name: let
            pinnedVersion = stripV basePkgs sources.${name}.version;
            baseVersion = stripV basePkgs (basePkgs.lib.getVersion baseSet.${name});
            overlaidPkg = overlaidSet.${name};
            nurPkg = nurSet.${name};
            overlaidVersion = stripV basePkgs (basePkgs.lib.getVersion overlaidPkg);
            nurVersion = stripV basePkgs (basePkgs.lib.getVersion nurPkg);
          in {
            attribute =
              if scope == "top"
              then name
              else "python3Packages." + name;
            hasOverride = overrideExists basePkgs name;
            inherit baseVersion pinnedVersion overlaidVersion nurVersion;
            baseIsOlder = basePkgs.lib.versionOlder baseVersion pinnedVersion;
            overlaidAtLeastPinned = !basePkgs.lib.versionOlder overlaidVersion pinnedVersion;
            nurAtLeastPinned = !basePkgs.lib.versionOlder nurVersion pinnedVersion;
            derivationsMatch = overlaidPkg.drvPath == nurPkg.drvPath;
            hasAttila =
              basePkgs.lib.isDerivation nurPkg
              && builtins.elem basePkgs.lib.maintainers.attila (nurPkg.meta.maintainers or []);
          };
        in
          (map (inspect "top" basePkgs overlaidPkgs nur) topNames)
          ++ (
            map
            (inspect "python" basePkgs.python3Packages overlaidPkgs.python3Packages nur.python3Packages)
            pyNames
          );
      })
      systems
    );

  upstreamOverrideBehaviour = let
    system = builtins.head systems;
    realPkgs = import patchedNixpkgs {inherit system;};
    inherit (realPkgs) lib;
    pkgSet = (import (root + "/lib/packages.nix")).mkPackageSet {
      byNameDir = fixtureRoot + "/pkgs/by-name";
      sourcesFile = fixtureRoot + "/sources.nix";
      upstream = {
        packages = ["top-pkg" "passthrough-pkg"];
        python.libraries = ["py-pkg" "py-passthrough"];
      };
    };
    mkFakeDrv = pname: version:
      realPkgs.runCommand "${pname}-${version}" {
        inherit pname version;
        passthru.upgraded = false;
      } "touch $out";
    mkFakeBasePkgs = versions: let
      mkPyScope = overrides:
        lib.makeScope realPkgs.newScope (
          pySelf: let
            base =
              lib.optionalAttrs (versions ? pyPkg) {
                py-pkg = mkFakeDrv "py-pkg" versions.pyPkg;
              }
              // lib.optionalAttrs (versions ? pyPassthrough) {
                py-passthrough = mkFakeDrv "py-passthrough" versions.pyPassthrough;
              };
          in
            base // overrides pySelf base
        );
    in
      lib.fix (self:
        {
          inherit lib;
          inherit (realPkgs) callPackage stdenv;
          pythonPackagesExtensions = [];
          python3 = {
            pkgs = mkPyScope (_: _: {});
            override = {
              packageOverrides ? (_: _: {}),
            }: {
              pkgs = mkPyScope packageOverrides;
            };
          };
          python3Packages = self.python3.pkgs;
        }
        // lib.optionalAttrs (versions ? topPkg) {
          top-pkg = mkFakeDrv "top-pkg" versions.topPkg;
        }
        // lib.optionalAttrs (versions ? passthroughPkg) {
          passthrough-pkg = mkFakeDrv "passthrough-pkg" versions.passthroughPkg;
        });
    evalCase = versions: let
      base = mkFakeBasePkgs versions;
      overlaid = lib.fix (final: let
        ext = pkgSet.overlay final base;
        pyExt = lib.composeManyExtensions (ext.pythonPackagesExtensions or []);
        py = base.python3.override {packageOverrides = pyExt;};
      in
        base
        // ext
        // {
          python3 = py;
          python3Packages = py.pkgs;
        });
      overlayRaw = pkgSet.overlay overlaid base;
      nur = pkgSet.mkPackages base;
    in {
      overlayHasTop = builtins.hasAttr "top-pkg" overlayRaw;
      overlayHasPassthrough = builtins.hasAttr "passthrough-pkg" overlayRaw;
      nurHasTop = builtins.hasAttr "top-pkg" nur;
      nurHasPassthrough = builtins.hasAttr "passthrough-pkg" nur;
      nurHasPy = builtins.hasAttr "py-pkg" nur.python3Packages;
      nurHasPyPassthrough = builtins.hasAttr "py-passthrough" nur.python3Packages;
      overlaidTopVersion =
        if overlaid ? top-pkg
        then overlaid.top-pkg.version
        else null;
      overlaidTopUpgraded =
        if overlaid ? top-pkg
        then overlaid.top-pkg.upgraded
        else null;
      overlaidTopMatchesBase =
        if overlaid ? top-pkg && base ? top-pkg
        then overlaid.top-pkg.drvPath == base.top-pkg.drvPath
        else null;
      nurTopVersion =
        if nur ? top-pkg
        then nur.top-pkg.version
        else null;
      nurTopUpgraded =
        if nur ? top-pkg
        then nur.top-pkg.upgraded
        else null;
      nurPassthroughMatchesBase =
        if nur ? passthrough-pkg && base ? passthrough-pkg
        then nur.passthrough-pkg.drvPath == base.passthrough-pkg.drvPath
        else null;
      overlaidPyVersion =
        if overlaid.python3Packages ? py-pkg
        then overlaid.python3Packages.py-pkg.version
        else null;
      overlaidPyUpgraded =
        if overlaid.python3Packages ? py-pkg
        then overlaid.python3Packages.py-pkg.upgraded
        else null;
      overlaidPyMatchesBase =
        if overlaid.python3Packages ? py-pkg && base.python3Packages ? py-pkg
        then overlaid.python3Packages.py-pkg.drvPath == base.python3Packages.py-pkg.drvPath
        else null;
      nurPyVersion =
        if nur.python3Packages ? py-pkg
        then nur.python3Packages.py-pkg.version
        else null;
      nurPyUpgraded =
        if nur.python3Packages ? py-pkg
        then nur.python3Packages.py-pkg.upgraded
        else null;
      nurPyPassthroughMatchesBase =
        if nur.python3Packages ? py-passthrough && base.python3Packages ? py-passthrough
        then nur.python3Packages.py-passthrough.drvPath == base.python3Packages.py-passthrough.drvPath
        else null;
    };
  in {
    older = evalCase {
      topPkg = "1.0.0";
      passthroughPkg = "1.0.0";
      pyPkg = "1.0.0";
      pyPassthrough = "1.0.0";
    };
    equal = evalCase {
      topPkg = "2.0.0";
      passthroughPkg = "1.0.0";
      pyPkg = "2.0.0";
      pyPassthrough = "1.0.0";
    };
    newer = evalCase {
      topPkg = "3.0.0";
      passthroughPkg = "2.0.0";
      pyPkg = "3.0.0";
      pyPassthrough = "2.0.0";
    };
    missing = evalCase {};
  };
}
