use anyhow::Result;
use global_hotkey::{GlobalHotKeyManager, hotkey::HotKey};
use std::str::FromStr;

pub struct Scout {
    pub _manager: GlobalHotKeyManager,
    pub _hotkey: HotKey,
}

use crate::core::config::Config;
use crate::core::terminal::{log_step, log_warn, log_error};

impl Scout {
    pub fn new(hotkey_str: &str) -> Result<Self> {
        // Without an X display the manager must not even be constructed: global-hotkey
        // 0.6 calls XDefaultRootWindow(NULL) on its thread when XOpenDisplay failed and
        // crashes the daemon with SIGSEGV seconds after start (caught on GNOME without
        // Xwayland and without XAUTHORITY; found while investigating issue #19).
        // The hotkey does not work on pure Wayland anyway — refuse honestly.
        #[cfg(unix)]
        if std::env::var_os("DISPLAY").is_none_or(|d| d.is_empty()) {
            anyhow::bail!("no X display (DISPLAY unset) — global hotkey unavailable; use the signal / shortcut binding");
        }
        let manager = GlobalHotKeyManager::new()?;

        let hotkey = match HotKey::from_str(hotkey_str) {
            Ok(h) => h,
            Err(_) => {
                let default = Config::default_hotkey();
                log_warn(&format!("Failed to parse hotkey '{}'. Falling back to '{}'", hotkey_str, default));
                HotKey::from_str(&default).unwrap() // this default should always parse
            }
        };

        if let Err(e) = manager.register(hotkey) {
            log_error(&format!("Global Hotkey registration failed (Normal on Wayland). Details: {:?}", e));
        } else {
            log_step("Scout", &format!("Global Hotkey registered: {}", hotkey_str));
        }

        Ok(Self {
            _manager: manager,
            _hotkey: hotkey,
        })
    }
}
