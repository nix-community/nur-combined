{
  programs.starship = {
    enable = true;
    settings = {
      add_newline = false;
      rust = {
        symbol = " ";
      };
      # env_var.ZMX_SESSION = {
      #       symbol = " ";
      #       format = "[$symbol$env_value]($style) ";
      #       description = "zmx session name";
      #       style = "bold magenta";
      #     };
    };
  };
  my.programs.starship.enableFishAsyncPrompt = true;
}
