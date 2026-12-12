{
  super,
  pkgs,
  ...
}:
super.ox-typst.overrideAttrs {
  src = pkgs.fetchFromGitHub {
    owner = "nagy";
    repo = "ox-typst";
    rev = "23b065ae230bc8e355c434b80ab37ffcffe72ef1";
    hash = "sha256-ikHc+KeIRbbooeol8sIm2Z3DlkREVNmtNVy5l3QmVOk=";
  };
  preferLocalBuild = true;
  allowSubstitutes = false;
}
