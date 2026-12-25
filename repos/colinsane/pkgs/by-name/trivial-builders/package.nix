{
  lib,
  deepLinkIntoOwnPackage,
  linkIntoOwnPackage,
  rmDbusServicesInPlace,
  runCommandLocalOverridable,
  runCommandLocalOverridable',
  stdenvNoCC,
  symlinkJoin,
  writeSymlinkFile,
}:
let
  nameFor =
    {
      pkg,
      path,
    }:
    let
      pname = lib.getName pkg;
      version = lib.getVersion pkg; # = "" if no version
      paths = lib.toList path;
      isSingle = [ path ] == paths;
      singlePath = lib.throwIfNot isSingle "${toString paths} contains multiple entries" (lib.head paths);
      concretePaths = lib.filter (p: !(lib.hasInfix "*" p)) paths;
      primaryPath =
        if concretePaths != [ ] then
          lib.head concretePaths
        else if paths != [ ] then
          lib.head paths
        else
          "null-subpath";
      # always keep the original derivation name
      pieces.pname = pname;
      # if a single sub-path, then name it like:
      # - "bin/${pname}" -> "bin"
      # - "bin/other" -> "bin/other" (it will be sanitized later)
      pieces.onlyPath = lib.optional isSingle (lib.removeSuffix "/${pname}" singlePath);
      pieces.firstConcrete = lib.optional (!isSingle) (lib.removeSuffix "/${pname}" primaryPath);
      pieces.andOtherPaths = lib.optional (lib.length concretePaths > 1) "and-other-paths";
      pieces.version = lib.optional (version != "") version;
      allPieces = lib.flatten [
        pieces.pname
        pieces.onlyPath
        pieces.firstConcrete
        pieces.andOtherPaths
        pieces.version
      ];
      # `share/doc/*` -> `share-doc`
      #   - sanitizeDerivationName "share/doc/*" -> "share-doc-"
      #   - so follow by removeSuffix "-"
      sanitizedPieces = lib.map (
        piece: lib.removeSuffix "-" (lib.strings.sanitizeDerivationName piece)
      ) allPieces;
    in
    lib.concatStringsSep "-" sanitizedPieces;
in
{
  writeSymlinkFile =
    {
      contents,
      path ? "", # relative to $out
      # name ? "${pname}-${version}",
      # pname, version
      ...
    }@args:
    runCommandLocalOverridable' (
      args
      // {
        inherit contents;
        command =
          if path == "" then
            ''
              ln -s $contents $out
            ''
          else
            ''
              outPath=$out/$path
              mkdir -p $(dirname $outPath)
              ln -s $contents $outPath
            '';
      }
      // lib.optionalAttrs (!(args ? name || args ? pname || args ? version)) {
        name = if path != "" then path else contents;
      }
    );

  # create a symlink from /nix/store/<hash>-${contents} -> ${contents}
  writeSymlink =
    contents:
    writeSymlinkFile {
      inherit contents;
    };

  # like `runCommandLocal`, but can be `.overrideAttrs` and supports standard phases/hooks like `postBuild`, etc.
  runCommandLocalOverridable' =
    {
      command,
      # name ? "${pname}-${version}",
      # pname, version
      ...
    }@args:
    stdenvNoCC.mkDerivation (
      finalAttrs:
      args
      // {
        inherit command;
        preferLocalBuild = true;
        dontUnpack = true;

        buildPhase = lib.concatStringsSep "\n" [
          "runHook preBuild"
          finalAttrs.command
          "runHook postBuild"
        ];
      }
    );

  runCommandLocalOverridable =
    name: env: command:
    runCommandLocalOverridable' (
      {
        inherit command name;
      }
      // env
    );

  # link a subset of `pkg` (a single package, or an array of packages) into its own derivation.
  # no paths are renamed or "lifted up" to a new root -- the new derivation is just a subset of the old.
  linkIntoOwnPackage =
    pkg: path:
    {
      separateDoc ? null,
      separateMan ? null,
      ...
    }@args:
    let
      name = nameFor { inherit pkg path; };
      paths = lib.toList path;
      separateMan' =
        if separateMan == null then builtins.any (p: lib.hasPrefix "share/man" p) paths else separateMan;
      separateDoc' =
        if separateDoc == null then builtins.any (p: lib.hasPrefix "share/doc" p) paths else separateDoc;
    in
    runCommandLocalOverridable name
      (
        {
          ${if pkg ? pname then "pname" else null} = pkg.pname;
          ${if pkg ? version then "version" else null} = pkg.version;
          outputs = [ "out" ] ++ lib.optionals separateMan' [ "man" ] ++ lib.optionals separateDoc' [ "doc" ];
          inputs = pkg.all;
          pathsToLink = paths;
          configurePhase = ''
            runHook preConfigure

            # all vars supplied by nix are str, so convert -> array
            concatTo pathsToLink_ pathsToLink
            pathsToLink=("''${pathsToLink_[@]}")
            unset pathsToLink_
            concatTo inputs_ inputs
            inputs=("''${inputs_[@]}")
            unset inputs_

            runHook postConfigure
          '';
        }
        // args
      )
      ''
        # check if $1/$2 exists, and if so, link it into $out/$2.
        # $2 may be a glob.
        tryLink() {
          local input=$1
          local relPath=$2
          local srcPaths=("$input"/$relPath)

          local failedToLink=
          for srcPath in "''${srcPaths[@]}"; do
            if [[ -e "$srcPath" ]]; then
              local relPath=''${srcPath/"$input"/}
              local dirName=$(dirname "$relPath")
              mkdir -p "$out/$dirName" && ln -s "$srcPath" "$out/$relPath"
            else
              failedToLink=1
            fi
          done
          test -z "$failedToLink"
        }
        tryLinkFromAnyInput() {
          local item=$1
          local linked=
          for toplevel in "''${inputs[@]}"; do
            if tryLink "$toplevel" "$item"; then
              linked=1
            fi
          done
          test -n "$linked" || echo "failed to link $item" >&2
        }

        for item in "''${pathsToLink[@]}"; do
          tryLinkFromAnyInput "$item"
        done
      '';

  # `linkBinIntoOwnPackage myPkg "binary-name"`
  # `linkBinIntoOwnPackage myPkg [ "cli-tool1" "cli-tool2" ]`
  # `linkBinIntoOwnPackage myPkg [ ]`  -> link *all* of bin/
  #
  # in addition, all manpages/docs are linked into the output
  linkBinIntoOwnPackage =
    pkg: path:
    let
      path' = if path == [ ] then "" else path; # if handed an empty list, then link all of `bin`
      paths = lib.toList path';
      paths' =
        (lib.concatMap (p: [
          "bin/${p}"
          # XXX: this is i18n-unaware; doesn't link `share/man/$lang/man1/$binName.1`
          "share/man/man1*/${p}" # binaries (without the .1 or .gz suffix; TODO: does anything actually match this?)
          "share/man/man1*/${p}.*" # binaries
          "share/man/man8*/${p}" # sysadmin commands (without the .8 or .gz suffix; TODO: does anything actually match this?)
          "share/man/man8*/${p}.*" # sysadmin commands
        ]) paths)
        ++ [
          # we can't always tell which files under here are associated with a _particular_ binary,
          # so link them all
          "share/doc/*"
          # note the `*`; man sections are almost always just 1-8, however there is occasionally a suffix (e.g. `1p` for posix binaries)
          # "share/man/man0*"  # non-standard; only used by posix headers (0p)?
          # "share/man/man1*"  # binaries
          # "share/man/man2*"  # system calls
          # "share/man/man3*"  # library functions
          "share/man/man4*" # special files
          "share/man/man5*" # file formats
          "share/man/man6*" # games
          "share/man/man7*" # misc
          # "share/man/man8*" # sysadmin commands
          # "share/man/man9*"  # kernel routines
        ];
    in
    linkIntoOwnPackage pkg paths' {
      meta = lib.optionalAttrs (paths == [ path ]) {
        mainProgram = path;
      };
      postInstallCheck = ''
        # assert that there's *something* in `bin/`
        # if there isn't, the wildcard won't expand, and the `test -x` will fail.
        binFiles=($out/bin/*)
        for f in "''${binFiles[@]}"; do
          test -x "$f"
        done
      '';
      postFixup = ''
        # not all packages ship manpages or docs,
        # but we can't know if that's the case upfront, generically.
        mkdir -p "$doc" "$man"
      '';
    };

  deepLinkIntoOwnPackage =
    pkg:
    {
      outputs ? [ "out" ],
    }:
    symlinkJoin {
      ${if pkg ? name then "name" else null} = pkg.name;
      ${if pkg ? pname then "pname" else null} = pkg.pname;
      ${if pkg ? version then "version" else null} = pkg.version;
      paths = map (output: pkg."${output}") outputs;
      meta = pkg.meta or { };
      postBuild = ''
        runHook postBuild
        runHook postInstall
        runHook postFixup
      '';
    };

  # given some package, create a new package which symlinks every file of the original
  # *except* for its dbus files.
  # in addition, edit its .desktop files to clarify that it can't be "dbus activated".
  rmDbusServices = pkg: rmDbusServicesInPlace (deepLinkIntoOwnPackage pkg { });

  # like rmDbusServices, but do it by patching the derivation instead of wrapping it.
  # unlike `rmDbusServices`, this won't work on *all* derivation types (e.g. runCommand), so you should
  # check the output to see it's what you want.
  rmDbusServicesInPlace =
    pkg:
    pkg.overrideAttrs (base: {
      postFixup = (base.postFixup or "") + ''
        rm -rf $out/share/dbus-1
        for d in $out/share/applications/*.desktop; do
          if substitute "$d" ./substituteResult --replace-fail DBusActivatable=true DBusActivatable=false; then
            mv ./substituteResult "$d"
          fi
        done
      '';
    });
}
