{
  callPackage,
  go_1_26,
}:

callPackage ./generic.nix {
  go = go_1_26;
  version = "1.26.12";
  hash = "sha256-e6hJwtfQxIXHm+RGcKNpMQbmwWrbNz2NUPkvW9EAPAE=";
}
