##########################################################################
#                                                                        #
#  This file is part of the elzorrorebelde/nur project                   #
#                                                                        #
#  Copyright (C) 2026 Jorge Javier Araya Navarro                         #
#                                                                        #
#  SPDX-License-Identifier: MIT                                          #
#                                                                        #
##########################################################################

{
  lib,
  fetchPypi,
  buildPythonPackage,
  setuptools,
  protobuf,
}:

# Internal dependency of media-rpc: discord_protos is not packaged in nixpkgs.
# The sdist ships the already generated *_pb2.py modules, so protoc and
# mypy-protobuf (only used upstream to generate type stubs) are not needed.
buildPythonPackage {
  pname = "discord-protos";
  version = "1.2.433";

  src = fetchPypi {
    pname = "discord_protos";
    version = "1.2.433";
    hash = "sha256-c+6jR1hO+NvvxlGVtyR4RfqkTzqs+7CRRfkfjrjvGUE=";
  };

  pyproject = true;

  build-system = [
    setuptools
  ];

  # requirements.txt lists protobuf and mypy-protobuf; the latter is only a
  # build-time dependency for generating the .pyi stubs, which are already
  # included in the sdist.
  dependencies = [
    protobuf
  ];

  doCheck = false;

  # requirements.txt also lists mypy-protobuf, but it is only used upstream to
  # generate the .pyi stubs; nothing in discord_protos imports it at runtime.
  # pythonImportsCheck below proves the module works without it.
  dontCheckRuntimeDeps = true;

  pythonImportsCheck = [
    "discord_protos"
  ];

  meta = {
    description = "Discord user settings protobufs";
    longDescription = ''
      Pre-generated protobuf modules extracted from Discord's clients, used by
      media-rpc to talk to the Discord gateway.
    '';
    homepage = "https://github.com/dolfies/discord-protos";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ elzorrorebelde ];
    platforms = lib.platforms.unix;
  };
}
