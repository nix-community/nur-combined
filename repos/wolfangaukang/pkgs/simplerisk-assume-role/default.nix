{
  lib,
  buildPythonApplication,
  awscli2,
}:

buildPythonApplication {
  pname = "simplerisk-assume-role";
  version = "unstable-2026-04-09";
  pyproject = false;

  src = lib.sources.cleanSource ./.;

  installPhase = ''
    runHook preInstall

    install -Dm755 simplerisk-assume-role.py $out/bin/simplerisk-assume-role

    runHook postInstall
  '';

  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [ awscli2 ])
  ];

  meta = with lib; {
    description = "Assume a SimpleRisk AWS IAM role and output credentials in AWS credential_process format";
    license = licenses.mit;
    platforms = platforms.all;
    mainProgram = "simplerisk-assume-role";
  };
}
