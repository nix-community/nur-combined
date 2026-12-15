{
  stdenv,
  dockerTools,
  lib,
}:

{
  src ? null,
  ...
}@args:

assert src != null;

let
  package = src.${stdenv.hostPlatform.config} or src;

  systems = [
    "x86_64-linux"
    "aarch64-linux"
    "armv7l-linux"
    "armv6l-linux"
  ];
in

# The package is null when it isn't available for this platform. Failing the assertion
# lets mkFlake's tryEval leave the image out, as it does for mkAppImage, instead of
# claiming every platform for it and failing on package.pname.
assert package != null;

dockerTools.buildLayeredImage (
  (removeAttrs args [
    "src"
    "revision"
  ])
  // {
    name = args.name or package.pname;
    tag = args.tag or package.version;
    architecture = args.architecture or package.stdenv.hostPlatform.go.GOARCH;
    meta = (args.meta or package.meta or { }) // {
      platforms = builtins.filter (
        system: lib.meta.availableOn (lib.systems.elaborate system) package
      ) systems;
    };

    config = (args.config or { }) // {
      Entrypoint = [ "${args.config.Entrypoint or (lib.meta.getExe package)}" ];
      Labels =
        (args.config.Labels or { })
        // lib.filterAttrs (_: v: v != null) {
          "org.opencontainers.image.title" = package.pname or package.name or null;
          "org.opencontainers.image.description" =
            package.meta.longDescription or package.meta.description or null;
          "org.opencontainers.image.version" = package.version or null;
          "org.opencontainers.image.url" = package.meta.homepage or null;
          "org.opencontainers.image.source" = package.src.meta.homepage or package.meta.homepage or null;
          "org.opencontainers.image.revision" = args.revision or package.src.rev or null;
          "org.opencontainers.image.licenses" = package.meta.license.spdxId or null;
        };
    };
  }
)
