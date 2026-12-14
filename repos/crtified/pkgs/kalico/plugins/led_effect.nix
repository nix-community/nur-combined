{ lib
, stdenv
, python3
, fetchFromGitHub
, git
}:

let
  inherit (import ./builders.nix { inherit lib stdenv python3 git; }) mkPlugin;

  version = "0.0.19";
in
mkPlugin {
  pname = "kalico-plugin-led_effect";
  inherit version;

  src = fetchFromGitHub {
    owner = "julianschill";
    repo = "klipper-led_effect";
    rev = "v${version}";
    hash = "sha256-ZGYk1Qdm7GFEiS7xepjqIlo1L/AZZKEEIOWdG9UA+4I=";
  };

  # Upstream keeps the module under src/ and links it into klippy/extras/
  # from its install script.
  sourceFile = "src/led_effect.py";

  description = "Addressable LED effects and animations for Klipper and Kalico";

  longDescription = ''
    LED Effects runs layered animations on addressable LEDs such as
    WS2812/Neopixel and APA102/Dotstar strips. Strips are defined with
    [neopixel] or [dotstar] sections, effects with [led_effect] sections,
    and controlled at runtime with SET_LED_EFFECT and STOP_LED_EFFECTS.

    Available layers include static, breathing, linear fade, blink, strobe,
    twinkle, gradient, pattern, comet, chase, cylon, fire and progress, as
    well as layers driven by heater temperature, analog pins, steppers,
    homing, switches and buttons. Multiple layers can be stacked and blended
    per effect, and the frame rate is configurable per effect.
  '';

  license = lib.licenses.gpl3Only;
}
