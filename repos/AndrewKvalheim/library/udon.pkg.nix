{ expect
, fetchFromGitHub
, gitUpdater
, lib
, python3Packages
, testers
, versionCheckHook
, writeScriptBin

  # Dependencies
, openssl
}:

let
  inherit (builtins) toFile;
  inherit (lib) getExe licenses;
in
python3Packages.buildPythonApplication (udon: {
  pname = "udon";
  version = "0.067";
  meta = {
    description = "Network messaging library and tools";
    homepage = "https://github.com/treedavies/udon";
    license = licenses.gpl2Only;
    mainProgram = "udon";
  };

  passthru.updateScript = gitUpdater { rev-prefix = "udon-v"; };

  src = fetchFromGitHub {
    owner = "treedavies";
    repo = "udon";
    rev = "refs/tags/udon-v${udon.version}";
    hash = "sha256-31hSwmWihQyfW70zKt5OKgTsfdiOK3mVjKgEklH69nI=";
  };

  patches = [
    (toFile "process-name.patch" ''
      Stabilize identity of process for detection by self test

      --- a/src/udon/udon.py
      +++ b/src/udon/udon.py
      @@ -517,2 +517,4 @@
       if __name__ == '__main__':
      +	import setproctitle
      +	setproctitle.setproctitle("udon") # Referenced by `is_udon_server_running`
       
    '')
    (toFile "configure-setuptools.patch" ''
      --- a/pyproject.toml
      +++ b/pyproject.toml
      @@ -3,4 +3,8 @@
       build-backend = "setuptools.build_meta"
      
      +[tool.setuptools]
      +package-dir = { "" = "src/udon" }
      +script-files = ["src/udon/udon.py"] # Pending `project.scripts`
      +
       [project]
       name = "udon"
    '')
    (toFile "fix-typo.patch" ''
      --- a/src/udon/udon.py
      +++ b/src/udon/udon.py
      @@ -454 +454 @@
      -def do_show_channel(channel: self):
      +def do_show_channel(channel):
    '')
    (toFile "fix-version.patch" ''
      --- a/pyproject.toml
      +++ b/pyproject.toml
      @@ -11 +11 @@
      -version = "0.065"
      +version = "${udon.version}"
    '')
  ];

  dependencies = with python3Packages; [
    cryptography
    grpcio
    psutil
    python-daemon
    setproctitle
  ];

  format = "pyproject";
  nativeBuildInputs = with python3Packages; [
    grpcio-tools
  ];
  propagatedBuildInputs = [
    openssl
  ];
  preBuild = ''
    python-grpc-tools-protoc \
      --proto_path='src/udon' \
      --python_out='src/udon' \
      --grpc_python_out='src/udon' \
      'src/udon/udon.proto'
  '';

  postInstall = ''
    mv "$out/bin/udon"{.py,}
  '';

  pythonImportsCheck = [ "libudon" "udon_init" "test_libudon" ];
  nativeCheckInputs = [ versionCheckHook ]; # Pending nixos/nixpkgs#420531
  versionCheckProgram = "${placeholder "out"}/bin/${udon.meta.mainProgram}";

  passthru.tests = {
    libudon = testers.nixosTest {
      name = "udon";
      nodes.a = {
        imports = [ <nixpkgs/nixos/tests/common/user-account.nix> ];

        environment.systemPackages = [
          udon.finalPackage
          (writeScriptBin "udon-init-noninteractive" ''
            #!${getExe expect} -f
            spawn udon --init
            expect "Create Self-Signed TLS Certificates? (y/n): "; send "y\r"
            expect "Use this hostname for cert? (y/n): "; send "y\r"
            expect "Create TEST keys A and B? (y/n): "; send "y\r"
            wait
            spawn udon --create-key
            expect "Create a user key? (y/n): "; send "y\r"
            expect "Name of key: "; send "Example\r"
            expect "Desired Key size? (default=4096): "; send "1024\r"
          '')
        ];
      };

      testScript = ''
        a.wait_for_unit("multi-user.target")
        a.succeed("su - alice -c 'udon-init-noninteractive'")
        a.execute("su - alice -c 'udon --daemon'")
        a.wait_for_open_port(50051)
        a.succeed("su - alice -c 'udon --test'")
      '';
    };
  };
})
