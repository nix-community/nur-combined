{ lib
, stdenv
, python3
, git
}:

let
  sp = python3.sitePackages;
in
{
  inherit sp;

  # Builder for plugins that are plain files/directories copied into the
  # firmware tree (e.g. Shake&Tune). Kalico only discovers modules under
  # klippy/extras/ and klippy/plugins/, so the plugin must land there.
  #
  # The plugin-specific attributes are merged in from the caller instead of
  # being re-bound here: nix-update locates the file to patch through the
  # positions of `version` and `src`, so those must stay in the per-plugin
  # file. Re-binding them here would move both positions into this file.
  mkPlugin = args@{
    installPath ? "klippy/extras",
    extraFiles ? [],
    # Single-file module to install into installPath, relative to the source
    # root. Used by plugins that keep their module in a subdirectory (src/).
    sourceFile ? "",
    license ? lib.licenses.gpl3Only,
    maintainers ? [],
    description ? "",
    longDescription ? "",
    propagatedBuildInputs ? [],
    ...
  }:
  let
    attrs = builtins.removeAttrs args [
      "installPath"
      "extraFiles"
      "sourceFile"
      "longDescription"
    ];
  in
  stdenv.mkDerivation (attrs // {
    dontBuild = true;

    propagatedBuildInputs = propagatedBuildInputs;

    maintainers = maintainers;

    # License as string for mkDerivation
    license = if builtins.isAttrs license then license.shortName else license;

    installPhase = ''
      runHook preInstall

      target=$out/${sp}/${installPath}
      mkdir -p "$target"

      if [ -n "${sourceFile}" ]; then
        install -Dm644 "${sourceFile}" "$target/$(basename "${sourceFile}")"
      # Handle shake_n_tune directory structure
      elif [ -d "shake_n_tune" ]; then
        cp -r shake_n_tune "$target"/
      # Handle single Python file
      elif [ -n "$(find . -maxdepth 1 -name '*.py' -print -quit)" ]; then
        find . -maxdepth 1 -name '*.py' -exec install -Dm644 {} "$target"/{} \;
      # Generic plugin package: only copy real Python packages (directories
      # with an __init__.py), so incidental top-level dirs (ci/, docs/, ...)
      # do not pollute the firmware module directories.
      else
        for dir in */; do
          [ -f "$dir/__init__.py" ] && cp -r "$dir" "$target"/
        done
      fi

      for file in ${lib.escapeShellArgs extraFiles}; do
        install -Dm644 "$file" "$target/$(basename "$file")"
      done

      runHook postInstall
    '';

    meta = {
      inherit description maintainers longDescription;
      license = "GPL-3.0";
      platforms = lib.platforms.linux;
    };
  });

  # Builder for plugins distributed as Python packages (wheels). Kalico
  # discovers plugins in klippy/plugins/, so such upstreams ship a
  # scaffolding module that re-exports load_config from the real package.
  mkPythonPlugin = args@{
    nativeBuildInputs ? [],
    postInstall ? "",
    license ? lib.licenses.gpl3Only,
    maintainers ? [],
    description ? "",
    longDescription ? "",
    propagatedBuildInputs ? [],
    ...
  }:
  let
    attrs = builtins.removeAttrs args [
      "nativeBuildInputs"
      "postInstall"
      "longDescription"
      "description"
      "maintainers"
      "license"
    ];
  in
  python3.pkgs.buildPythonPackage (attrs // {
    format = "pyproject";

    inherit propagatedBuildInputs postInstall;

    nativeBuildInputs = nativeBuildInputs ++ (with python3.pkgs; [ setuptools git ]);

    # VCS-based versioning (hatch-vcs / setuptools-scm) cannot inspect a
    # plain source tree, and some build hooks shell out to git.
    env.SETUPTOOLS_SCM_PRETEND_VERSION = attrs.version;

    # The derivations are deliberately named kalico-plugin-*, which does not
    # match the upstream distribution name (e.g. kalico-plugin-cartographer
    # ships metadata for cartographer3d-plugin), so pythonMetadataCheckPhase
    # cannot find them by pname.
    dontCheckPythonMetadata = true;

    doCheck = false;

    meta = {
      inherit description maintainers longDescription;
      inherit license;
      platforms = lib.platforms.linux;
    };
  });
}
