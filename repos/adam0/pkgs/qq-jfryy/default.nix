{
  # keep-sorted start
  buildGoModule,
  fetchFromGitHub,
  lib,
  # keep-sorted end
}:
buildGoModule rec {
  pname = "qq-jfryy";
  version = "0.6.0";

  src = fetchFromGitHub {
    owner = "JFryy";
    repo = "qq";
    rev = "v${version}";
    hash = "sha256-qen0p5fA3ISOwsqMDCDL7GEb7hgIcczPCvnI6rRdsBE=";
  };

  vendorHash = "sha256-WhLp+/uitxC8Vjt7r0mlBHYVMuz0u5J4oA//9hVg1PI=";

  meta = with lib; {
    # keep-sorted start
    description = "jq, but with many interoperable configuration format transcodings and interactive querying";
    homepage = "https://github.com/JFryy/qq";
    license = licenses.mit;
    mainProgram = "qq";
    platforms = platforms.unix;
    # keep-sorted end
  };
}
