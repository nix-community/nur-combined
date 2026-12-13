let
  flakeCompat = (import ./.tack {}).flake-compat;
in
  (import flakeCompat {src = ./.;}).shellNix
