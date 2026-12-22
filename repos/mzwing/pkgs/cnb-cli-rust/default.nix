{
  lib,
  pkgs,
  source,
  installShellFiles,
}: let
  pname = "cnb-cli-rust";
  inherit (source) src;

  cargoNix = import ./Cargo.nix {
    inherit pkgs;
    defaultCrateOverrides =
      pkgs.defaultCrateOverrides
      // {
        # Upstream crate is named cnb-cli
        cnb-cli = attrs: {
          inherit src;
          version = "${attrs.version}-unstable-${source.date}";
          # Fork uses nightly lint feature gates
          env.RUSTC_BOOTSTRAP = 1;
        };
      };
  };
in
  cargoNix.rootCrate.build.overrideAttrs (old: {
    name = "${pname}-${old.version}";

    nativeBuildInputs = (old.nativeBuildInputs or []) ++ [installShellFiles];

    postInstall = ''
      installShellCompletion --cmd cnb \
        --bash <($out/bin/cnb completion bash) \
        --zsh <($out/bin/cnb completion zsh) \
        --fish <($out/bin/cnb completion fish)

      install -Dm644 \
        ${src}/LICENSE \
        ${src}/README.md \
        ${src}/README.en.md \
        -t $out/share/doc/cnb-cli-rust
      install -Dm644 ${src}/docs/*.md -t $out/share/doc/cnb-cli-rust/docs
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck

      $out/bin/cnb --version | grep -Fx 'cnb ${old.version}'
      $out/bin/cnb --help >/dev/null
      test -f $out/share/bash-completion/completions/cnb.bash
      test -f $out/share/zsh/site-functions/_cnb
      test -f $out/share/fish/vendor_completions.d/cnb.fish
      test -f $out/share/doc/cnb-cli-rust/LICENSE
      test -f $out/share/doc/cnb-cli-rust/README.md
      test -f $out/share/doc/cnb-cli-rust/README.en.md

      runHook postInstallCheck
    '';

    meta =
      old.meta
      // {
        description = "A gh-style command line interface for CNB (cnb.cool)";
        homepage = "https://github.com/mzwing/cnb-cli";
        license = lib.licenses.mit;
        mainProgram = "cnb";
        maintainers = [
          {
            name = "mzwing";
          }
        ];
        platforms = [
          "x86_64-linux"
          "aarch64-linux"
          "aarch64-darwin"
        ];
      };
  })
