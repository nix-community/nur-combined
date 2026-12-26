{
  lib,
  rustPlatform,
  fetchFromGitHub,
  installShellFiles,
  makeWrapper,
  neovim,
  util-linux,
  less,
  writableTmpDirAsHomeHook,
  xdotool,
  xprop,
  xmodmap,
  fzf,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "keybind-find";
  version = "1.5.4";

  src = fetchFromGitHub {
    owner = "Benjmhart";
    repo = "keybind-find";
    tag = "v${finalAttrs.version}";
    hash = "sha256-SE1dEf5NO0ZOuuFrsE3fZDuKQOFScqA6nC2nvVdhMn4=";
  };

  cargoHash = "sha256-UWuQtQr0L8ZuBDIOqVjRGpX3j1in5+GG7IRxqk5eDZs=";

  nativeBuildInputs = [
    installShellFiles
    makeWrapper
  ];

  # Some tests run real programs: nvim, less, and setsid for the process-tree tests.
  nativeCheckInputs = [
    neovim
    util-linux
    less
    writableTmpDirAsHomeHook
  ];

  # tests/cli.rs runs stand-in pickers from /usr/bin or /bin, which the sandbox lacks: unit tests only.
  cargoTestFlags = [ "--bins" ];

  # These tests run stand-in programs that call /bin/cat, sleep and other tools by FHS paths or
  # from the user's PATH, start interactive shells, or time real processes; none of that works in the sandbox.
  checkFlags = map (t: "--skip=${t}") [
    "context::tests::less_is_found_anywhere_in_the_foreground_group"
    "context::tests::the_terminals_foreground_job_is_the_group_read"
    "context::tests::wezterm_pane_without_a_match_gives_the_hint"
    "providers::emacs::tests::a_server_that_hangs_is_an_error"
    "providers::emacs::tests::batch_answer_with_evil_and_an_init_error"
    "providers::emacs::tests::batch_runs_emacs_safely"
    "providers::emacs::tests::the_answer_of_the_right_emacs"
    "providers::emacs::tests::the_live_read_falls_back_to_batch"
    "providers::cinnamon::tests::failures"
    "providers::cinnamon::tests::mate_custom_shortcuts"
    "providers::cinnamon::tests::mixed_values"
    "providers::cinnamon::tests::upstream_cinnamon_defaults"
    "providers::cinnamon::tests::upstream_mate_defaults"
    "providers::gnome::tests::custom_shortcuts_and_the_overlay_key"
    "providers::gnome::tests::each_schema_has_its_category"
    "providers::gnome::tests::failures"
    "providers::gnome::tests::mixed_values"
    "providers::gnome::tests::upstream_wm_defaults"
    "providers::gnome_terminal::tests::failures_are_one_error"
    "providers::lazygit::tests::version_from_the_focused_binary_and_the_repo_files"
    "providers::less::tests::missing_or_hanging_less_is_an_error"
    "providers::less::tests::user_keys_need_less_582"
    "providers::mpv::tests::flatpak_config_dir_reaches_mpv"
    "providers::mpv::tests::temp_script_removed_after_success_failure_and_timeout"
    "providers::pinned::tests::a_probe_that_fails_is_unknown"
    "providers::plugins::tests::env_wrappers_list_and_add_a_plugin"
    "providers::qutebrowser::tests::the_fallback"
    "providers::qutebrowser::tests::the_interpreter"
    "providers::qutebrowser::tests::the_live_read"
    "providers::shells::tests::a_background_job_holding_stdout_keeps_the_keymap_and_is_killed"
    "providers::shells::tests::every_shell_through_read"
    "providers::shells::tests::real_bash_reads_inputrc_and_bashrc"
    "providers::vim::tests::the_live_read_falls_back"
    "providers::wezterm::tests::failures_are_one_error"
    "providers::xfce::tests::failures_are_one_error"
    "providers::zellij::tests::a_fake_zellij"
  ];

  # The X11 tools and fzf are appended to PATH, so the user's own versions still win.
  # The picker window (alacritty, dmenu, fuzzel), the Wayland tools (swaymsg, wtype),
  # notify-send and the programs whose bindings it reads (nvim, tmux, espanso) are left to the user.
  postInstall = ''
    installManPage man/keybind-find.1
    wrapProgram $out/bin/keybind-find --suffix PATH : ${
      lib.makeBinPath [
        xdotool
        xprop
        xmodmap
        fzf
      ]
    }
  '';

  meta = {
    description = "A command palette for your whole workspace, built from the keybindings of your window manager and apps";
    homepage = "https://github.com/Benjmhart/keybind-find";
    changelog = "https://github.com/Benjmhart/keybind-find/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = [ ];
    mainProgram = "keybind-find";
    platforms = lib.platforms.linux;
  };
})
