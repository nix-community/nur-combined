{ lib
, stdenv
, fetchFromGitHub
,
}:

# Vendored from nixpkgs: smarty was dropped upstream ("removed as it was
# unmaintained and had no dependents", NixOS/nixpkgs#597954) but
# self-service-password still requires it at runtime.
#
# Pinned to the 4.x branch: self-service-password is not compatible with
# Smarty 5, which moved to namespaced classes.
stdenv.mkDerivation (finalAttrs: {
  pname = "smarty4";
  version = "4.6.5";

  src = fetchFromGitHub {
    owner = "smarty-php";
    repo = "smarty";
    rev = "v${finalAttrs.version}";
    hash = "sha256-lg2X4sUYwg8ilB/+7S8+miYN8ma7L9S/+ssmPTpK+Vw=";
  };

  installPhase = ''
    runHook preInstall

    mkdir $out
    cp -r libs/* $out

    runHook postInstall
  '';

  meta = {
    description = "Smarty 4 template engine";
    longDescription = ''
      Smarty is a template engine for PHP, facilitating the
      separation of presentation (HTML/CSS) from application
      logic. This implies that PHP code is application
      logic, and is separated from the presentation.
    '';
    homepage = "https://www.smarty.net";
    license = lib.licenses.lgpl21Plus;
    maintainers = [ ];
  };
})
