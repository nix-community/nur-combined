{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule (finalAttrs: {
  pname = "solod";
  version = "0.4.0";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "solod-dev";
    repo = "solod";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Vi60PbV1rcyh5/odO3hVZI9HdFuguiQnKnvWgaIDRLI=";
  };

  vendorHash = "sha256-BMjrXEYjEDBty7cyu7dB3t/+b4/UM/jGKKLRnut9q/Y=";

  subPackages = [
    "cmd/so"
    "cmd/inspect"
  ];

  ldflags = [ "-s" ];

  meta = {
    description = "A subset of Go that translates to C";
    homepage = "https://github.com/solod-dev/solod";
    license = lib.licenses.bsd3;
    mainProgram = "so";
    maintainers = [ lib.maintainers.sikmir ];
  };
})
