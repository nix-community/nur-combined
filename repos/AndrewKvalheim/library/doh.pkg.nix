{ fetchFromGitHub
, lib
, stdenv
, unstableGitUpdater
, versionCheckHook

  # Dependencies
, curl
}:

let
  inherit (lib) licenses;
in
stdenv.mkDerivation {
  pname = "doh";
  version = "0.1-unstable-2026-12-16";
  meta = {
    description = "Stand-alone application for DoH (DNS-over-HTTPS) name resolves and lookups";
    homepage = "https://github.com/curl/doh";
    license = licenses.mit;
    mainProgram = "doh";
  };

  passthru.updateScript = unstableGitUpdater { tagPrefix = "doh-"; };

  src = fetchFromGitHub {
    owner = "curl";
    repo = "doh";
    rev = "0f89b7e198f8cad1aec38ca77c1ae60113c0d582";
    hash = "sha256-OTkoLpaLVxa14L0jxX78LkXU8IqPyFcCWUr4BL+88NI=";
  };

  nativeBuildInputs = [ curl ];

  preInstall = ''
    mkdir --parents "$out/share/man/man1"
  '';
  installFlags = [
    "BINDIR=$(out)/bin"
    "MANDIR=$(out)/share/man"
  ];
  # doInstallCheck = true; # Pending stable version
  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgramArg = "-V";
}
