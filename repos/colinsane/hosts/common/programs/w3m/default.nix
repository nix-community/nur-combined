{ ... }:
{
  sane.programs.w3m = {
    sandbox.net = "all";
    sandbox.extraHomePaths = [
      # little-used feature, but you can save web pages :)
      "tmp"
    ];
  };
}
