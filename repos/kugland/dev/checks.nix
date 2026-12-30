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
        import ../modules/abnt2ext/tests { inherit pkgs; }
        // import ../pkgs/alpine-recovery/tests { inherit pkgs inputs; }
      );
    };
}
