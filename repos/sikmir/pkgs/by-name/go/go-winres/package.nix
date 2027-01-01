{
  lib,
  fetchFromGitHub,
  buildGoModule,
}:

buildGoModule (finalAttrs: {
  pname = "go-winres";
  version = "0.3.3";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "tc-hib";
    repo = "go-winres";
    tag = "v${finalAttrs.version}";
    hash = "sha256-eOGMFjd+dnGTWeGOIk+U1v4Fnox8gCzRJT0e8RE9CXs=";
  };

  vendorHash = "sha256-KrOmO20UfkCilPYL0cXTP6yeG09OJ60V5YoHzMFuiaw=";

  doCheck = false;

  meta = {
    description = "Command line tool for adding Windows resources to executable files";
    homepage = "https://github.com/tc-hib/go-winres";
    license = lib.licenses.bsd0;
    maintainers = [ lib.maintainers.sikmir ];
    mainProgram = "go-winres";
  };
})
