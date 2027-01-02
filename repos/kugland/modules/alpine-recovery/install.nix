# The program that puts the image on the ESP, signed if there is a key.
{
  coreutils,
  diffutils,
  sbsigntool,
  writeShellApplication,
}:
writeShellApplication {
  name = "alpine-recovery-install";
  runtimeInputs = [
    coreutils
    diffutils
    sbsigntool
  ];
  text = builtins.readFile ./install.sh;
}
