{
  pkgs,
  fetchFromGitHub,
  fetchpatch,
  writeTextFile,
}:
let
  cvc5 = pkgs.cvc5.overrideAttrs (prevAttrs: {
    version = "1.3.4";
    src = fetchFromGitHub {
      owner = "cvc5";
      repo = "cvc5";
      tag = "cvc5-1.3.4";
      hash = "sha256-PZcOArSTyJzyd2DKT8K0aFC4RlVXgTCnkoU0f08KPfY=";
    };

    patches = (prevAttrs.patches or [ ]) ++ [
      # Fix configuration with CMake 4.5+
      (fetchpatch {
        url = "https://github.com/cvc5/cvc5/commit/afabed488b81710676fa81df408989d550779988.patch";
        hash = "sha256-uNq9sUD/46RtprCRby1UqRQwHXNJNR1wc0uTSiE5yDQ=";
      })
    ];

    passthru.settings = writeTextFile {
      name = "cvc5-settings";
      text = ''
        CVC5_HOME=${cvc5}
        CVC5_VERSION=1.3.4
        CVC5_SOLVER=${cvc5}/bin/cvc5
        CVC5_INSTALLED=yes
      '';
      destination = "/etc/settings";
    };
  });
in
cvc5
