{ inputs, ... }:
{
  perSystem =
    {
      lib,
      pkgs,
      system,
      ...
    }:
    {
      checks = lib.optionalAttrs (system == "x86_64-linux") (
        import ../pkgs/alpine-recovery/tests { inherit pkgs inputs; }
      );
    };
}
