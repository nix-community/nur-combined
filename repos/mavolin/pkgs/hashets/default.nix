{
  # keep-sorted start
  buildGoModule,
  fetchFromGitHub,
  lib,
  # keep-sorted end
}:
buildGoModule (finalAttrs: {
  pname = "hashets";
  version = "1.3.0";
  src = fetchFromGitHub {
    owner = "mavolin";
    repo = finalAttrs.pname;
    rev = "v${finalAttrs.version}";
    hash = "sha256-jXoROIjv2vuP1l8c/X5tOVDQ+EKN1R9a0BqWqK0Vf5k=";
  };
  vendorHash = "sha256-+PxkdVg2Q6PuCujG4bbisDi0CnojjmpJmgYGCcRLcLc=";

  meta = {
    description = "Cache busting for Go by using file hashes.";
    longDescription = "Hashets (a portmanteau of 'hash' and 'assets') is a utility for handling cache busting of static assets. It works by adding the hash of the file's contents to the file name.";
    homepage = "http://github.com/mavolin/hashets";
    license = lib.licenses.mit;
    mainProgram = "hashets";
  };
})
