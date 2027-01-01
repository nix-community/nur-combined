{
  lib,
  e2fsprogs,
  fetchFromGitHub,
  stdenvNoCC,
  meson,
  ninja,
  pandoc,
  python3,
  versionCheckHook,
  nix-update-script,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "run0edit";
  version = "0.7.2";
  strictDeps = true;
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "HastD";
    repo = "run0edit";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ZhAqRmB76a2OwJGZ0T5kYTb52hSTQN1vP6gPZCb1Z78=";
  };

  postPatch = ''
    oldChecksum=$(b2sum -l 256 run0edit_inner.py | cut -d' ' -f1)

    substituteInPlace run0edit_main.py \
      --replace-fail 'path="/usr/bin:/bin:/usr/sbin:/sbin"' \
        'path="/run/current-system/sw/bin:/usr/bin:/bin:/usr/sbin:/sbin"' \
      --replace-fail 'python_cmd = find_command("python3")' \
        'python_cmd = "${python3.interpreter}"'

    # Default PATH of the unprivileged editor, unless /etc/login.defs sets ENV_PATH
    substituteInPlace run0edit_inner.py \
      --replace-fail 'env["PATH"] = "/usr/local/bin:/bin:/usr/bin"' \
        'env["PATH"] = "/run/wrappers/bin:/run/current-system/sw/bin:/usr/local/bin:/bin:/usr/bin"'

    newChecksum=$(b2sum -l 256 run0edit_inner.py | cut -d' ' -f1)
    substituteInPlace run0edit_main.py \
      --replace-fail "INNER_SCRIPT_B2: Final[str] = \"$oldChecksum\"" \
        "INNER_SCRIPT_B2: Final[str] = \"$newChecksum\""

    # install the example config to $out/etc
    substituteInPlace data/meson.build \
      --replace-fail "install_dir: sysconfdir /" "install_dir: get_option('prefix') / 'etc' /"
  '';

  nativeBuildInputs = [
    meson
    ninja
    pandoc
  ];

  buildInputs = [
    python3
  ];

  mesonFlags = [
    (lib.mesonOption "sysconfdir" "/etc")
    # Runs pytest through uv; see nativeCheckInputs
    (lib.mesonEnable "unit-tests" false)
  ];

  doCheck = true;
  nativeCheckInputs = [
    e2fsprogs
    python3.pkgs.pytestCheckHook
  ];
  disabledTestPaths = [
    # Expect the paths changed in postPatch and by our prefix
    "test/test_run0edit_inner.py::TestEditorEnvironment::test_env_vars"
    "test/test_run0edit_inner.py::TestEditorEnvironment::test_login_defs_failed_open"
    "test/test_run0edit_main.py::TestGlobalConstants::test_inner_script_path"
    "test/test_run0edit_main.py::TestFindCommand::test_finds_cmds"
    "test/test_run0edit_main.py::TestFindCommand::test_check_args"
    "test/test_run0edit_main.py::TestBuildRun0Arguments::test_python3_not_found"
    "test/test_run0edit_main.py::TestBuildRun0Arguments::test_args"
    "test/test_run0edit_main.py::TestBuildRun0Arguments::test_args_bgcolor"
    # Need /bin/true, /etc/shadow, /var and a root-owned /etc/hostname
    "test/test_run0edit_inner.py::TestGetFdForOriginal::test_other_os_error"
    "test/test_run0edit_inner.py::TestOpenTempFile::test_fail_wrong_owner"
    "test/test_run0edit_main.py::TestGetEditorPathFromConf::test_read_conf_path_valid"
    "test/test_run0edit_main.py::TestGetEditorPathFromConf::test_read_conf_path_valid_with_comment"
    "test/test_run0edit_main.py::TestGetFallbackEditorPath::test_provided_fallbacks"
    "test/test_run0edit_main.py::TestGetEditorPath::test_valid_provided"
    "test/test_run0edit_main.py::TestGetEditorPath::test_valid_provided_path"
    "test/test_run0edit_main.py::TestValidatePath::test_directory"
    "test/test_run0edit_main.py::TestMain::test_valid_inner_script"
  ];

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Allow a permitted user to edit a file as root using run0";
    homepage = "https://github.com/HastD/run0edit";
    changelog = "https://github.com/HastD/run0edit/blob/${finalAttrs.src.tag}/CHANGELOG.md";
    license = lib.licenses.OR [
      lib.licenses.mit
      lib.licenses.asl20
    ];
    platforms = lib.platforms.linux;
    mainProgram = "run0edit";
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
