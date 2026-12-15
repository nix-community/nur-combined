/**
  rexboard (https://github.com/vanducng/rexboard, MIT): attention board for
  coding agents in Rex panes. Written in nixpkgs by-name style, so it can move
  to nixpkgs unchanged.
*/
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  coreutils,
  jq,
  lua5_4,
  nodejs,
  perl,
  ps,
  python3,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rexboard";
  version = "0.37.0";

  src = fetchFromGitHub {
    owner = "vanducng";
    repo = "rexboard";
    tag = "v${finalAttrs.version}";
    hash = "sha256-hQ9sL0ywn8gugsQOur4HWjcJhcczD9PzvSODRAb/vQc=";
  };

  cargoHash = "sha256-A0WqYZUL/Kk+gWctWleh0OQGiQChl6g3wLkaS258zLc=";

  # The serve lock check runs /bin/ps, which NixOS lacks and the build sandbox hides.
  postPatch = ''
    substituteInPlace src/state.rs \
      --replace-fail 'Command::new("/bin/ps")' 'Command::new("${lib.getExe' ps "ps"}")'
    # Tests run commands such as cat with PATH=/usr/bin:/bin, which is empty in the
    # Linux sandbox. Add coreutils; it holds no rexboard, so the not-on-PATH cases still hold.
    substituteInPlace tests/hooks.rs tests/lua.rs src/hook/install.rs \
      --replace-fail '/usr/bin:/bin' '/usr/bin:/bin:${coreutils}/bin'
  '';

  # Tests run jq and python3 (example extensions, fake adapters), perl (lock holders)
  # lua (the Rex-side observer.lua and send.lua) and node (the pi extension).
  nativeCheckInputs = [
    jq
    lua5_4
    nodejs
    perl
    python3
  ];

  checkFlags = [
    # These start background servers and wait on short timers; they fail at random under load.
    "--skip=an_older_serve_is_restarted_once_and_a_newer_one_is_kept"
    "--skip=many_commands_at_once_replace_an_older_serve_once"
    "--skip=a_serve_that_has_read_its_config_keeps_the_excluded_hosts_through_a_bad_edit"
    "--skip=ext_a_disabled_extension_leaves_the_rows_at_the_next_rescan"
    "--skip=ext_run_stops_an_action_at_its_timeout_and_what_it_started"
    # Stops serve, then marks a pane before the restarted serve has seen it (fails on x86_64-linux CI).
    "--skip=mark_ls_lists_each_letter_with_its_labels_and_says_when_its_pane_is_not_on_the_board"
    # These assert on 500 ms hook budgets.
    "--skip=a_hook_tells_its_status_first_and_drops_its_usage_when_tmux_is_slow"
    "--skip=a_slow_stop_still_keeps_the_local_usage_and_a_fast_one_still_reports"
    "--skip=a_stop_reports_usage_to_rex_when_its_status_took_499_ms_and_not_at_500"
    # Runs install.sh, which downloads a release.
    "--skip=upgrade::tests::install_sh_runs_from_a_private_dir_that_is_removed_after"
    # Spawns a fake `rex` from a path the sandbox does not provide.
    "--skip=tui::effects::tests::a_newer_peek_cancels_the_older_one_and_its_rex_is_killed"
  ];

  meta = {
    description = "Attention board for coding agent panes across Rex hosts";
    homepage = "https://github.com/vanducng/rexboard";
    changelog = "https://github.com/vanducng/rexboard/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    mainProgram = "rexboard";
    maintainers = with lib.maintainers; [ akshatagarwl ];
    platforms = lib.platforms.unix;
  };
})
