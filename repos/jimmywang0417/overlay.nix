# Packages are built against prev so the overlay does not recurse into itself.
final: prev: import ./pkgs { pkgs = prev; }
