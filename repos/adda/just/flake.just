set shell := [ "nu", "--commands" ]

set positional-arguments

# Update flake inputs (all, or the ones named).
[script("sh")]
update *ARGS:
  nix flake update --flake .. "$@"
