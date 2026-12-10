{
  inputs,
  ...
}:

{
  imports = [
    inputs.git-hooks.flakeModule

    ./per-system
  ];
}
