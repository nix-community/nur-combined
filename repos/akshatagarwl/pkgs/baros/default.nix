{
  lib,
  rustPlatform,
  fetchFromGitHub,
  aws-lc,
  gitMinimal,
  runCommand,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "baros";
  version = "0.2.2";
  src = fetchFromGitHub {
    owner = "cortad";
    repo = "baros";
    tag = "v${finalAttrs.version}";
    hash = "sha256-V8Yhc4jR+nVtb9o5XZtul7f+nEtUVZ3GanejTlMc0Fs=";
  };
  cargoHash = "sha256-xmuSm/OZusBaiicv6vdIKGSVcQTvQdUinO+cmNw8HkQ=";
  # rustls links nixpkgs' AWS-LC instead of building a vendored copy. The crate wants
  # the headers under include/, where nixpkgs has them in include/aws-lc.
  env.AWS_LC_SYS_SYSTEM_DIR = runCommand "aws-lc-${aws-lc.version}-system-dir" {} ''
    mkdir $out
    ln -s ${lib.getDev aws-lc}/include/aws-lc $out/include
    ln -s ${lib.getLib aws-lc}/lib $out/lib
    ln -s ${lib.getDev aws-lc}/share $out/share
  '';
  buildInputs = [aws-lc];
  # The tests read author names from git's configuration.
  nativeCheckInputs = [gitMinimal];
  meta = {
    description = "Version control for models, experiments and data";
    homepage = "https://github.com/cortad/baros";
    changelog = "https://github.com/cortad/baros/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = with lib.licenses; [mit asl20];
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "baros";
    platforms = lib.platforms.unix;
  };
})
