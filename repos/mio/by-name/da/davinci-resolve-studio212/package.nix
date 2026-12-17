{
  davinci-resolve212,
  patched ? false,
}:
davinci-resolve212.override {
  studioVariant = true;
  inherit patched;
}
