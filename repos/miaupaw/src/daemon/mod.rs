#[cfg(unix)]
pub mod dbus_menu;
#[cfg(unix)]
pub mod dbus_tray;
#[cfg(windows)]
pub mod about_win;
pub mod color_service;
pub mod event_sender;
#[cfg(unix)]
pub mod pipe_menu;
#[cfg(windows)]
pub mod tray_win;
pub mod scout;
pub mod timer;

/// Events from the outside world (tray, hotkeys, signals) to the main event loop.
/// Defined here rather than main.rs because all daemon modules and connectors use them.
pub enum UserEvent {
    LaunchOverlay(Option<(i32, i32)>),
    EditConfig,
    ToggleHUD,
    CopyFromHistory(String),
    SelectTemplate(String),
    ShowAbout,
    OpenHomepage,
    Quit,
}

/// Opens the homepage in the default browser.
pub fn open_homepage() {
    #[cfg(unix)]
    let url = "https://instant-eyedropper.com/linux/?ie-r";
    #[cfg(windows)]
    let url = "https://instant-eyedropper.com/?ie-r";

    open_external(url);
}

/// Opens a path or URL with the system handler (`xdg-open` and friends) —
/// like `open::that`, but without our `LD_LIBRARY_PATH` in the child's
/// environment: the browser and the editor are someone else's binaries, the
/// build environment is none of their business (see pipe_menu.rs). Candidates
/// from `open::commands` are tried in order, the first success wins — the same
/// semantics as `open::that`.
pub fn open_external(target: impl AsRef<std::ffi::OsStr>) {
    for mut cmd in open::commands(target) {
        let ok = cmd
            .env_remove("LD_LIBRARY_PATH")
            .stdout(std::process::Stdio::null())
            .stderr(std::process::Stdio::null())
            .status()
            .is_ok_and(|s| s.success());
        if ok {
            return;
        }
    }
}
