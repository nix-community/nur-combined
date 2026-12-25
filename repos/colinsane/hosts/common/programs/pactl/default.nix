{ ... }:
{
  sane.programs.pactl = {
    sandbox.whitelistAudio = true;
  };
}
