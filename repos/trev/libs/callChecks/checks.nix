{
  pkgs,
  self,
}:

let
  # a project's own overlay, applied after trevpkgs' overlays
  project = _: prev: {
    project-marker = "project";
    hello = prev.hello.overrideAttrs { pname = "hello-project"; };
  };

  # in mkFlake's order
  flakePkgs = pkgs.appendOverlays (
    with self.overlays;
    [
      packages
      images
      libs
      trev
      static-pie
      mingw
      project
    ]
  );

  # without the libs overlay, the unprefixed libs only come from trev.libs
  trevPkgs = pkgs.appendOverlays [
    self.overlays.trev
    project
  ];

  # check files are resolved against the final package set, like callPackage
  resolvesFinal =
    finalPkgs: callChecks:
    let
      args = (callChecks ./later-overlays.nix { }).checks;
    in
    args.trev ? libs
    && args.hello.pname == "hello-project"
    && args.hello.drvPath == finalPkgs.hello.drvPath
    && args.project-marker == "project"
    && args.pkgs.project-marker == "project"
    && args.pkgs ? mkUvEnv
    && args ? mkUvEnv;
in
assert resolvesFinal flakePkgs flakePkgs.callChecks;
assert resolvesFinal flakePkgs flakePkgs.trev.libs.callChecks;
assert resolvesFinal trevPkgs trevPkgs.trev.libs.callChecks;
{
  later-overlays.script = "true";
}
