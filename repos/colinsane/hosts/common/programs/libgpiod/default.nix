{ ... }:
{
  sane.programs.libgpiod = {
    sandbox.extraPaths = [
      "/dev" # really, /dev/gpiochip*
      "/sys/bus/gpio"
      "/sys/dev/char"
      "/sys/devices"
    ];
  };
}
