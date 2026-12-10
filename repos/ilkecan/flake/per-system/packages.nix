{
  ...
}:

{
  perSystem =
    { config, ... }:
    {
      packages = config.packagePlatforms.available;
    };
}
