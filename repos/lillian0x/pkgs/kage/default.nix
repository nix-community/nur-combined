{
  lib,
  fetchFromGitHub,
  buildGoModule,
}:

buildGoModule rec {
  pname = "kage";
  version = "0.3.12";

  src = fetchFromGitHub {
    owner = "tamnd";
    repo = "kage";
    rev = "v${version}";
    hash = "sha256-BoqJbL7keZyVd6CJfbEIiMLcN1v82lcrfR/o1RUCEbQ=";
  };

  vendorHash = "sha256-Zj6TKLSm6Lriavod5cakzYkIOar1ibF17w/rwLh/58U=";

  subPackages = [ "cmd/kage" ];

  env.CGO_ENABLED = 0;

  ldflags = [
    "-s"
    "-w"
    "-X github.com/tamnd/kage/cli.Version=v${version}"
    "-X github.com/tamnd/kage/cli.Commit=nix"
    "-X github.com/tamnd/kage/cli.Date=1970-01-01T00:00:00Z"
  ];

  checkFlags = [ "-short" ];

  meta = with lib; {
    description = "Shadow any website for offline viewing, with the JavaScript stripped out";
    homepage = "https://github.com/tamnd/kage";
    license = licenses.mit;
    mainProgram = "kage";
  };
}
