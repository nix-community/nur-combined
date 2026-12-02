{ lib
, buildEnv
, makeBinaryWrapper
, python3
, kalico
, plugins ? {}
}:

f:

let
  sp = python3.sitePackages;
  selectedPlugins = f plugins;
  allPaths = [ kalico ] ++ selectedPlugins;
in
buildEnv {
  name = "kalico-with-plugins-${kalico.version}";

  paths = allPaths;

  pathsToLink = [ "/${sp}" ];

  # Every plugin may ship its own klippy/plugins/__init__.py; these are
  # identical but buildEnv refuses duplicates by default.
  ignoreCollisions = true;

  nativeBuildInputs = [ makeBinaryWrapper ];

  # The wrapped klippy from the base package has a fixed search path that does
  # not include this merged tree. Provide a wrapper that sees both the plugins
  # and their transitive runtime dependencies.
  postBuild = ''
    deps=$(printf '%s\n' ${
      lib.concatMapStringsSep " " (p: "${p}/${sp}") (lib.closePropagation allPaths)
    } | tr '\n' ':')

    mkdir -p $out/bin
    makeWrapper ${python3.interpreter} $out/bin/klippy \
      --add-flags "-m klippy" \
      --set PYTHONPATH "$out/${sp}:$deps"
  '';

  # The NixOS klipper module passes services.klipper.package to
  # klipper-genconf, klipper-firmware and klipper-flash, all of which build
  # from (and read the version of) the package's `src`. A buildEnv does not
  # carry those attributes, so re-export them from the base package.
  passthru = {
    inherit (kalico) src version;
  };

  meta = with lib; {
    description = kalico.meta.description;
    longDescription = kalico.meta.longDescription or "";
    homepage = kalico.meta.homepage or "";
    license = kalico.meta.license;
    maintainers = kalico.meta.maintainers or [];
    platforms = kalico.meta.platforms or [];
    mainProgram = "klippy";
  };
}
