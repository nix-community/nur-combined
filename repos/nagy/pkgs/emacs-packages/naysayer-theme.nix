{
  super,
  ...
}:
super.naysayer-theme.overrideAttrs {
  # prevent warnings
  postPatch = ''
    substituteInPlace naysayer-theme.el \
      --replace-fail '--- The naysayer color theme' \
      '--- The naysayer color theme -*- lexical-binding: t; -*-'
  '';
  preferLocalBuild = true;
  allowSubstitutes = false;
}
