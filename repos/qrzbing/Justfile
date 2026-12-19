update:
    nix flake update

build package:
    nix build .#{{package}}

check-updates *args:
    ./scripts/check-updates {{args}}

update-pkg package:
    ./scripts/update-pkg {{package}}

verify-pkg package:
    ./scripts/verify-pkg {{package}}

push-cachix *args:
    ./scripts/push-cachix {{args}}

update-readme *args:
    ./scripts/update-readme {{args}}
