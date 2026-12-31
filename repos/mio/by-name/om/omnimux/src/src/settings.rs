use std::path::PathBuf;

use gpui_terminal::Osc52Policy;

pub fn config_dir() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_default();
    PathBuf::from(format!("{home}/.config/omnimux"))
}

/// Serializable OSC 52 policy for `settings.json`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, serde::Serialize, serde::Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum Osc52Setting {
    /// Block remote clipboard access (safest for untrusted hosts).
    #[default]
    Disabled,
    /// Allow remote → local clipboard writes only.
    OnlyCopy,
    /// Allow local clipboard → remote reads only.
    OnlyPaste,
    /// Allow both directions.
    CopyPaste,
}

impl From<Osc52Setting> for Osc52Policy {
    fn from(value: Osc52Setting) -> Self {
        match value {
            Osc52Setting::Disabled => Osc52Policy::Disabled,
            Osc52Setting::OnlyCopy => Osc52Policy::OnlyCopy,
            Osc52Setting::OnlyPaste => Osc52Policy::OnlyPaste,
            Osc52Setting::CopyPaste => Osc52Policy::CopyPaste,
        }
    }
}

impl From<Osc52Policy> for Osc52Setting {
    fn from(value: Osc52Policy) -> Self {
        match value {
            Osc52Policy::Disabled => Osc52Setting::Disabled,
            Osc52Policy::OnlyCopy => Osc52Setting::OnlyCopy,
            Osc52Policy::OnlyPaste => Osc52Setting::OnlyPaste,
            Osc52Policy::CopyPaste => Osc52Setting::CopyPaste,
        }
    }
}

/// Manual appearance override for window chrome and terminal palette.
#[derive(Debug, Clone, Copy, PartialEq, Eq, serde::Serialize, serde::Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum AppearanceMode {
    Light,
    Dark,
    #[default]
    Auto,
}

impl AppearanceMode {
    pub fn next(self) -> Self {
        match self {
            Self::Auto => Self::Light,
            Self::Light => Self::Dark,
            Self::Dark => Self::Auto,
        }
    }
}

impl Osc52Setting {
    pub fn label(self) -> &'static str {
        match self {
            Self::Disabled => "Disabled (recommended)",
            Self::OnlyCopy => "Remote → local only",
            Self::OnlyPaste => "Local → remote only",
            Self::CopyPaste => "Both directions",
        }
    }

    pub fn all() -> [Self; 4] {
        [
            Self::Disabled,
            Self::OnlyCopy,
            Self::OnlyPaste,
            Self::CopyPaste,
        ]
    }
}

#[derive(serde::Serialize, serde::Deserialize, Default)]
pub struct Settings {
    pub keep_tab_after_exit: Option<bool>,
    pub auto_reconnect: Option<bool>,
    pub remember_session: Option<bool>,
    pub sync_font_size_across_tabs: Option<bool>,
    pub remember_font_size: Option<bool>,
    /// Stored when remember_font_size is enabled (pixels).
    pub font_size: Option<f32>,
    /// OSC 52 remote clipboard policy. Default: disabled.
    pub osc52: Option<Osc52Setting>,
    /// Let programs retitle tabs via OSC 0/2. Default: off.
    pub dynamic_tab_title: Option<bool>,
    /// Remember opened tabs across app restarts. Default: off.
    /// Last window maximize state (restored on next launch).
    pub window_maximized: Option<bool>,
    /// Whether touchscreen dragging acts as scrolling (true) or selection (false).
    pub touchscreen_drag_scrolls: Option<bool>,
    /// Whether to prompt before opening a link.
    pub confirm_link_open: Option<bool>,
    /// Appearance override (light / dark / follow OS). Default: auto.
    pub appearance: Option<AppearanceMode>,
}

pub fn load_settings() -> Settings {
    let path = config_dir().join("settings.json");
    std::fs::read_to_string(path)
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_default()
}

fn store_json(path: &std::path::Path, value: &impl serde::Serialize) -> std::io::Result<()> {
    use std::os::unix::fs::DirBuilderExt;

    let dir = path.parent().unwrap();
    std::fs::DirBuilder::new().recursive(true).mode(0o700).create(dir)?;
    // A private sibling file keeps the previous data intact until rename.
    let mut file = tempfile::NamedTempFile::new_in(dir)?;
    serde_json::to_writer_pretty(&mut file, value)?;
    file.persist(path)?;
    Ok(())
}

fn save_json(name: &str, value: &impl serde::Serialize) {
    if let Err(err) = store_json(&config_dir().join(name), value) {
        eprintln!("omnimux: cannot save {name}: {err}");
    }
}

fn write_settings(settings: &Settings) {
    save_json("settings.json", settings);
}

pub fn forget_session() {
    if let Err(err) = std::fs::remove_file(config_dir().join("session.json"))
        && err.kind() != std::io::ErrorKind::NotFound
    {
        eprintln!("omnimux: cannot remove saved session: {err}");
    }
}

/// Persist whether the main window is maximized (survives reboot).
pub fn save_window_maximized(maximized: bool) {
    let mut settings = load_settings();
    if settings.window_maximized == Some(maximized) {
        return;
    }
    settings.window_maximized = Some(maximized);
    write_settings(&settings);
}

pub fn save_session(hosts: &[Option<String>]) {
    let list: Vec<String> = hosts
        .iter()
        .map(|h| h.clone().unwrap_or_else(|| "localhost".to_string()))
        .collect();
    save_json("session.json", &list);
}

pub fn load_session() -> Vec<Option<String>> {
    let path = config_dir().join("session.json");
    std::fs::read_to_string(path)
        .ok()
        .and_then(|s| serde_json::from_str::<Vec<String>>(&s).ok())
        .unwrap_or_default()
        .into_iter()
        .filter(|h| crate::hosts::is_valid_stored_host(h))
        .map(|h| if h == "localhost" { None } else { Some(h) })
        .collect()
}

fn write_recent_hosts(recents: &[String]) {
    save_json("recent_hosts.json", &recents);
}

pub fn load_recent_hosts() -> Vec<String> {
    let path = config_dir().join("recent_hosts.json");
    let recents: Vec<String> = std::fs::read_to_string(path)
        .ok()
        .and_then(|s| serde_json::from_str::<Vec<String>>(&s).ok())
        .unwrap_or_default();
    let initial_len = recents.len();
    let filtered: Vec<String> = recents
        .into_iter()
        .filter(|h| crate::hosts::is_valid_stored_host(h))
        .collect();
    if filtered.len() != initial_len {
        write_recent_hosts(&filtered);
    }
    filtered
}

pub fn add_recent_host(host: &str) {
    if !crate::hosts::is_valid_stored_host(host) {
        return;
    }
    let mut recents = load_recent_hosts();
    recents.retain(|h| h != host);
    recents.insert(0, host.to_string());
    if recents.len() > 20 {
        recents.truncate(20);
    }
    write_recent_hosts(&recents);
}

pub fn remove_recent_host(host: &str) {
    let mut recents = load_recent_hosts();
    let initial_len = recents.len();
    recents.retain(|h| h != host);
    if recents.len() != initial_len {
        write_recent_hosts(&recents);
    }
}

pub fn save_settings_from_tabs(tabs: &crate::tabs::TerminalTabs) {
    let existing = load_settings();
    let settings = Settings {
        keep_tab_after_exit: Some(tabs.keep_tab_after_exit),
        auto_reconnect: Some(tabs.auto_reconnect),
        remember_session: Some(tabs.remember_session),
        sync_font_size_across_tabs: Some(tabs.sync_font_size_across_tabs),
        remember_font_size: Some(tabs.remember_font_size),
        font_size: if tabs.remember_font_size {
            Some(f32::from(tabs.font_size))
        } else {
            None
        },
        osc52: Some(tabs.osc52),
        dynamic_tab_title: Some(tabs.dynamic_tab_title),
        window_maximized: existing.window_maximized,
        touchscreen_drag_scrolls: Some(tabs.touchscreen_drag_scrolls),
        confirm_link_open: Some(tabs.confirm_link_open),
        appearance: Some(tabs.appearance_mode),
    };
    write_settings(&settings);
}

#[test]
fn private_save_replaces_symlink_without_writing_through_it() {
    use std::os::unix::fs::{PermissionsExt, symlink};

    let dir = tempfile::tempdir().unwrap();
    let target = dir.path().join("other");
    let path = dir.path().join("session.json");
    std::fs::write(&target, "original").unwrap();
    symlink(&target, &path).unwrap();
    store_json(&path, &["server"]).unwrap();
    assert_eq!(std::fs::read_to_string(target).unwrap(), "original");
    assert_eq!(path.metadata().unwrap().permissions().mode() & 0o077, 0);
    let saved: Vec<String> = serde_json::from_slice(&std::fs::read(path).unwrap()).unwrap();
    assert_eq!(saved, ["server"]);
}
