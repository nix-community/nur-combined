{ lib }:

let
  readJSON = path: builtins.fromJSON (builtins.readFile path);
  replaceDot = builtins.replaceStrings [ "." ] [ "_" ];

  goVersions = readJSON ../pkgs/go-bin/versions.json;
  goHashes = readJSON ../pkgs/go-bin/hashes.json;

  makeGoVersion =
    pkgs:
    {
      version,
      hashes ? { },
    }:
    pkgs.callPackage ../pkgs/go-bin/package.nix {
      inherit version;
      hashes = (goHashes.${version} or { }) // hashes;
      extraPassthru = goApi pkgs;
    };

  makeGo = pkgs: majorMinor: makeGoVersion pkgs { version = goVersions.${majorMinor}; };

  # Toolchain selection helpers, attached to every go-bin package:
  #   pkgs.go-bin.fromGoMod ./go.mod
  #   pkgs.go-bin.fromGoRelease { version = "1.26.9"; hashes."linux-arm64" = "…"; }
  # like `rust-bin.fromRustupToolchainFile` and `rust-bin.fromRustcRev`.
  goApi =
    pkgs:
    import ../pkgs/go-bin/go-mod.nix {
      inherit lib;
      versions = goVersions;
      hashes = goHashes;
      mkToolchain = makeGoVersion pkgs;
    };

  latestGoVersion = builtins.head (
    builtins.sort (a: b: a > b) (builtins.filter (v: v != "next") (builtins.attrNames goVersions))
  );

  goPackageNames = map (majorMinor: "go-bin_" + replaceDot majorMinor) (
    builtins.attrNames goVersions
  );

  goPackages =
    pkgs:
    builtins.listToAttrs (
      map (majorMinor: {
        name = "go-bin_" + replaceDot majorMinor;
        value = makeGo pkgs majorMinor;
      }) (builtins.attrNames goVersions)
    )
    // {
      go-bin = makeGo pkgs latestGoVersion;
    };

  overlay =
    _final: prev:
    goPackages prev
    // {
      benchstat = prev.callPackage ../pkgs/benchstat/package.nix { };
      uvShellHook = prev.callPackage ../pkgs/uv/venv-shell-hook.nix { };
      hunk = prev.callPackage ../pkgs/hunk/package.nix { };
      inbox = prev.callPackage ../pkgs/inbox/package.nix { };
      leaf = prev.callPackage ../pkgs/leaf/package.nix { };
      prismacat = prev.callPackage ../pkgs/prismacat/package.nix { };
      qmd = prev.callPackage ../pkgs/qmd/package.nix { };
      omlx = prev.callPackage ../pkgs/omlx/package.nix { };
      skills-ref = prev.callPackage ../pkgs/skills-ref/package.nix { };
      txtar = prev.callPackage ../pkgs/txtar/package.nix { };
      zigdoc = prev.callPackage ../pkgs/zigdoc/package.nix { };
      ziglint = prev.callPackage ../pkgs/ziglint/package.nix { };
      tracy = prev.callPackage ../pkgs/tracy/package.nix { };
    };

in
{
  inherit goPackageNames overlay;

  packagesFor =
    pkgs:
    builtins.listToAttrs (
      map (name: {
        inherit name;
        value = pkgs.${name};
      }) goPackageNames
    )
    // {
      inherit (pkgs)
        go-bin
        benchstat
        uvShellHook
        hunk
        inbox
        leaf
        prismacat
        qmd
        skills-ref
        txtar
        zigdoc
        ziglint
        tracy
        ;
      default = pkgs.ziglint;
    }
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      inherit (pkgs) omlx;
    };
}
