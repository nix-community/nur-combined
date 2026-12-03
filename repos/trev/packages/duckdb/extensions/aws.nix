{
  aws-sdk-cpp,
  callPackage,
  curl,
  fetchFromGitHub,
  zlib,
}:

let
  # the version and components of the aws-sdk-cpp port in duckdb's vcpkg registry, see vcpkg.json
  # (nixpkgs' 1.11.647 lacks s3tables tagging)
  aws-sdk-cpp' =
    (aws-sdk-cpp.override {
      apis = [
        "sso"
        "sts"
        "identity-management"
        "rds"
        "redshift"
        "redshift-serverless"
        "cloudformation"
        "s3tables"
        "s3"
      ];
    }).overrideAttrs
      (
        finalAttrs: _previousAttrs: {
          version = "1.11.820";
          src = fetchFromGitHub {
            owner = "aws";
            repo = "aws-sdk-cpp";
            tag = finalAttrs.version;
            hash = "sha256-gRtW2nQ1eHa6LR2GtzxyIL66lJhETqBiKjCDq7mmzag=";
          };
        }
      );
in
(callPackage ./generic.nix { }) {
  name = "aws";
  repo = "duckdb-aws";
  rev = "1b96925856ded7c9cbde7403fdb3d467d0cdf779";
  hash = "sha256-SQs9ywEBTKAX3sy2R0y3h6SAP9TjARGiAyUzMCHLFiA=";
  duckdbBuildInputs = [
    aws-sdk-cpp'
    curl
    zlib
  ];
}
