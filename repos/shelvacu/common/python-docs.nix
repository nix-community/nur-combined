{ lib, vacuModuleType, ... }:
lib.optionalAttrs (vacuModuleType == "nixos") {
  # Python environments inherit the interpreter's doc attribute too.
  options.environment.systemPackages = lib.mkOption {
    apply = map (
      pkg:
      if builtins.match "python3[.][0-9]+-.*-doc" (pkg.doc.name or "") != null then
        removeAttrs pkg [ "doc" ]
      else
        pkg
    );
  };
}
