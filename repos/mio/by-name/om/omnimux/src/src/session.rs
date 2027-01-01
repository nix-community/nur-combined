use crate::palette::{colorfgbg_for_palette, symbol_font_fallbacks, terminal_font_family};
use crate::tabs::TerminalTabs;
use gpui::prelude::*;
use gpui::*;
use gpui_terminal::{ColorPalette, Osc52Policy, TerminalConfig, TerminalView};
use portable_pty::{CommandBuilder, NativePtySystem, PtySize, PtySystem};
use std::time::Instant;

pub struct TerminalSession {
    pub terminal_view: Entity<TerminalView>,
    child: std::sync::Arc<std::sync::Mutex<Box<dyn portable_pty::Child + Send + Sync>>>,
    pub has_exited: bool,
    pub exit_status: Option<u32>,
    pub host: Option<String>,
    /// OSC 0/2 title from the remote (empty → fall back to host label).
    pub title: Option<String>,
    /// Whether the program may retitle the tab via OSC 0/2. Off by default.
    pub program_title_allowed: bool,
    /// Visual bell until the tab is activated or receives focus.
    pub has_bell: bool,
    pub reconnect_streak: u32,
    pub pending_reconnect_at: Option<Instant>,
}

impl TerminalSession {
    pub fn new(
        host: Option<String>,
        colors: ColorPalette,
        font_size: Pixels,
        osc52: Osc52Policy,
        allow_program_title: bool,
        tabs: WeakEntity<TerminalTabs>,
        cx: &mut Context<Self>,
    ) -> Self {
        let session = cx.entity().downgrade();
        let pty_system = NativePtySystem::default();
        let pair = match pty_system.openpty(PtySize {
            rows: 24,
            cols: 80,
            pixel_width: 0,
            pixel_height: 0,
        }) {
            Ok(pair) => pair,
            Err(err) => {
                eprintln!("omnimux: failed to open PTY: {err}");
                return Self::failed_session(
                    host,
                    colors,
                    font_size,
                    osc52,
                    allow_program_title,
                    tabs,
                    &format!("open PTY: {err}"),
                    cx,
                );
            }
        };

        // Prefer tmux when available; fall back to a login shell when missing.
        // macOS GUI apps (and some SSH non-login remotes) get a minimal PATH —
        // only prepend Homebrew/MacPorts dirs that exist so Linux is not polluted
        // with Darwin-only prefixes like /opt/homebrew/bin.
        //
        // Ensure UTF-8 when the session would otherwise be C/POSIX. GUI Omnimux
        // often inherits LANG=C; macOS sshd rarely injects pam UTF-8 (Linux does).
        // Under C, zsh counts emoji by byte length (🌐 → 4) while the terminal
        // uses width 2, so Tab redraw leaves ghost text ("rm" → "rmrm"). Runs
        // inside remote `sh -c` too — client LANG is not SendEnv'd by default.
        let tmux_cmd = r##"case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
  *[Uu][Tt][Ff]*) ;;
  *)
    case "${LANG:-}" in
      ""|C|POSIX) LANG=en_US.UTF-8 ;;
      *.[Uu][Tt][Ff]*|*[Uu][Tt][Ff]8) ;;
      *.*) LANG="${LANG%.*}.UTF-8" ;;
      *) LANG="${LANG}.UTF-8" ;;
    esac
    LC_CTYPE=$LANG
    export LANG LC_CTYPE
    unset LC_ALL
    ;;
esac
for d in /opt/homebrew/bin /usr/local/bin /opt/local/bin; do
  [ -d "$d" ] && PATH="$d:$PATH"
done
if command -v tmux >/dev/null 2>&1; then
  session=$(tmux -u list-sessions -F "#{session_id}" 2>/dev/null | head -n 1)
  if [ -n "$session" ]; then
    exec tmux -u attach-session -t "$session" \; set -g mouse on
  fi
  exec tmux -u new-session \; set -g mouse on
elif [ -n "${SHELL:-}" ] && [ -x "$SHELL" ]; then
  exec "$SHELL" -l
elif [ -x /bin/zsh ]; then
  exec /bin/zsh -l
elif [ -x /bin/bash ]; then
  exec /bin/bash -l
else
  exec /bin/sh
fi"##;

        let mut cmd = if let Some(ref h) = host {
            if !crate::hosts::is_safe_ssh_destination(h) {
                eprintln!("omnimux: rejected unsafe SSH destination: {h:?}");
                return Self::failed_session(
                    host,
                    colors,
                    font_size,
                    osc52,
                    allow_program_title,
                    tabs,
                    "unsafe SSH destination rejected",
                    cx,
                );
            }
            if h == "localhost" || h == "127.0.0.1" {
                let mut cmd = CommandBuilder::new("sh");
                cmd.args(["-c", tmux_cmd]);
                cmd
            } else {
                let mut cmd = CommandBuilder::new("sh");
                cmd.arg("-c");
                // Wrap in sh so that if ssh is killed by a signal (e.g. OS sleep/network reset),
                // sh exits with 128+signal instead of portable_pty incorrectly reporting code 0.
                cmd.arg("ssh -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -t -- \"$1\" \"exec sh -c '$2'\"");
                cmd.arg("--");
                cmd.arg(h);
                cmd.arg(tmux_cmd);
                cmd
            }
        } else {
            let mut cmd = CommandBuilder::new("sh");
            cmd.args(["-c", tmux_cmd]);
            cmd
        };
        cmd.env("TERM", "xterm-256color");
        cmd.env("COLORTERM", "truecolor");
        // Fallback for TUIs that skip/fail OSC 11 (Cursor CLI documents COLORFGBG).
        cmd.env("COLORFGBG", colorfgbg_for_palette(&colors));
        apply_utf8_locale_env(&mut cmd);

        let child_proc = match pair.slave.spawn_command(cmd) {
            Ok(child) => child,
            Err(err) => {
                eprintln!("omnimux: failed to spawn session: {err}");
                let msg = err.to_string().replace('\'', "");
                let mut fallback = CommandBuilder::new("sh");
                fallback.args([
                    "-c",
                    &format!("printf '%s\\n' 'omnimux: failed to start session: {msg}' >&2; exit 1"),
                ]);
                match pair.slave.spawn_command(fallback) {
                    Ok(child) => child,
                    Err(err2) => {
                        eprintln!("omnimux: fallback spawn also failed: {err2}");
                        return Self::failed_session(
                            host,
                            colors,
                            font_size,
                            osc52,
                            allow_program_title,
                            tabs,
                            &format!("spawn failed: {err2}"),
                            cx,
                        );
                    }
                }
            }
        };
        drop(pair.slave);

        let child = std::sync::Arc::new(std::sync::Mutex::new(child_proc));

        let reader = match pair.master.try_clone_reader() {
            Ok(reader) => reader,
            Err(err) => {
                eprintln!("omnimux: failed to clone PTY reader: {err}");
                return Self::failed_session(
                    host,
                    colors,
                    font_size,
                    osc52,
                    allow_program_title,
                    tabs,
                    &format!("PTY reader: {err}"),
                    cx,
                );
            }
        };
        let writer = match pair.master.take_writer() {
            Ok(writer) => writer,
            Err(err) => {
                eprintln!("omnimux: failed to take PTY writer: {err}");
                return Self::failed_session(
                    host,
                    colors,
                    font_size,
                    osc52,
                    allow_program_title,
                    tabs,
                    &format!("PTY writer: {err}"),
                    cx,
                );
            }
        };

        let master = std::sync::Arc::new(std::sync::Mutex::new(pair.master));

        let config = TerminalConfig {
            cols: 80,
            rows: 24,
            font_family: terminal_font_family(cx),
            font_size,
            line_height_multiplier: 1.14,
            scrollback: 10000,
            padding: Edges::default(),
            colors,
            font_fallbacks: symbol_font_fallbacks(),
            osc52,
        };

        let terminal_view = cx.new(|cx| {
            let master_clone = master.clone();
            let session = session.clone();
            let tabs = tabs.clone();
            Self::wire_view(
                TerminalView::new(writer, reader, config, cx).with_resize_callback(
                    move |cols, rows| {
                        if let Ok(master) = master_clone.lock() {
                            let _ = master.resize(PtySize {
                                cols: cols as u16,
                                rows: rows as u16,
                                pixel_width: 0,
                                pixel_height: 0,
                            });
                        }
                    },
                ),
                session,
                allow_program_title,
                tabs,
            )
        });

        Self {
            terminal_view,
            child,
            has_exited: false,
            exit_status: None,
            host,
            title: None,
            program_title_allowed: allow_program_title,
            has_bell: false,
            reconnect_streak: 0,
            pending_reconnect_at: None,
        }
    }

    fn wire_view(
        view: TerminalView,
        session: WeakEntity<Self>,
        allow_program_title: bool,
        tabs: WeakEntity<TerminalTabs>,
    ) -> TerminalView {
        let session_for_title = session.clone();
        let tabs_for_title = tabs.clone();
        let session_for_bell = session.clone();
        let tabs_for_bell = tabs.clone();
        let session_for_exit = session.clone();
        let tabs_for_exit = tabs.clone();
        let tabs_for_link = tabs.clone();
        let tabs_for_menu = tabs.clone();

        view.with_title_callback(move |_window, cx, title| {
            if !allow_program_title {
                return;
            }
            let title = title.to_string();
            let updated = session_for_title
                .update(cx, |session, cx| {
                    if !session.program_title_allowed {
                        return false;
                    }
                    session.title = if title.is_empty() {
                        None
                    } else {
                        Some(title)
                    };
                    cx.notify();
                    true
                })
                .unwrap_or(false);
            if updated {
                let _ = tabs_for_title.update(cx, |_, cx| cx.notify());
            }
        })
        .with_bell_callback(move |_window, cx| {
            let _ = session_for_bell.update(cx, |session, cx| {
                session.has_bell = true;
                cx.notify();
            });
            let _ = tabs_for_bell.update(cx, |_, cx| cx.notify());
        })
        .with_link_click_callback(move |window, cx, url| {
            let url = url.to_string();
            let _ = tabs_for_link.update(cx, |tabs, cx| {
                tabs.request_open_url(url, window, cx);
            });
        })
        .with_context_menu_callback(move |window, cx, position, has_selection| {
            let _ = tabs_for_menu.update(cx, |tabs, cx| {
                tabs.show_terminal_context_menu(position, has_selection, window, cx);
            });
        })
        .with_exit_callback(move |_window, cx| {
            let _ = session_for_exit.update(cx, |session, cx| {
                session.on_pty_exit(cx);
            });
            let _ = tabs_for_exit.update(cx, |tabs, cx| {
                tabs.on_session_exited(session.clone(), cx);
            });
        })
    }

    /// Label for the tab bar: optional bell + title or host.
    pub fn tab_label(&self) -> String {
        let base = self
            .title
            .as_deref()
            .map(str::trim)
            .filter(|t| !t.is_empty())
            .map(|t| truncate_chars(t, 28))
            .unwrap_or_else(|| {
                self.host
                    .clone()
                    .unwrap_or_else(|| "localhost".to_string())
            });
        if self.has_bell {
            format!("! {base}")
        } else {
            base
        }
    }

    pub fn clear_bell(&mut self, cx: &mut Context<Self>) {
        if self.has_bell {
            self.has_bell = false;
            cx.notify();
        }
    }

    fn failed_session(
        host: Option<String>,
        colors: ColorPalette,
        font_size: Pixels,
        osc52: Osc52Policy,
        allow_program_title: bool,
        tabs: WeakEntity<TerminalTabs>,
        message: &str,
        cx: &mut Context<Self>,
    ) -> Self {
        let session = cx.entity().downgrade();
        let pty_system = NativePtySystem::default();
        let pair = pty_system
            .openpty(PtySize {
                rows: 24,
                cols: 80,
                pixel_width: 0,
                pixel_height: 0,
            })
            .expect("omnimux: cannot open fallback PTY");

        let msg = message.replace('\'', "");
        let mut cmd = CommandBuilder::new("sh");
        cmd.args([
            "-c",
            &format!("printf '%s\\n' 'omnimux: {msg}' >&2; sleep 1; exit 1"),
        ]);
        cmd.env("TERM", "xterm-256color");
        let child_proc = pair
            .slave
            .spawn_command(cmd)
            .expect("omnimux: cannot spawn fallback shell");

        drop(pair.slave);
        let child = std::sync::Arc::new(std::sync::Mutex::new(child_proc));
        let reader = pair.master.try_clone_reader().expect("fallback reader");
        let writer = pair.master.take_writer().expect("fallback writer");

        let config = TerminalConfig {
            cols: 80,
            rows: 24,
            font_family: terminal_font_family(cx),
            font_size,
            line_height_multiplier: 1.14,
            scrollback: 1000,
            padding: Edges::default(),
            colors,
            font_fallbacks: symbol_font_fallbacks(),
            osc52,
        };

        let terminal_view = cx.new(|cx| {
            Self::wire_view(
                TerminalView::new(writer, reader, config, cx),
                session.clone(),
                allow_program_title,
                tabs.clone(),
            )
        });

        Self {
            terminal_view,
            child,
            has_exited: false,
            exit_status: None,
            host,
            title: None,
            program_title_allowed: allow_program_title,
            has_bell: false,
            reconnect_streak: 0,
            pending_reconnect_at: None,
        }
    }

    /// Allow or block OSC 0/2 retitling for this session (live settings toggle).
    pub fn set_program_title_allowed(&mut self, allowed: bool, cx: &mut Context<Self>) {
        if self.program_title_allowed == allowed {
            return;
        }
        self.program_title_allowed = allowed;
        if !allowed {
            self.title = None;
        }
        cx.notify();
    }

    /// Kill the PTY child process (tab close, reconnect replacement).
    pub fn close(&mut self) {
        if let Ok(mut child) = self.child.lock() {
            let _ = child.kill();
        }
    }

    pub fn on_pty_exit(&mut self, cx: &mut Context<Self>) {
        if self.has_exited {
            return;
        }
        if let Ok(mut child) = self.child.lock() {
            match child.try_wait() {
                Ok(Some(status)) => {
                    self.has_exited = true;
                    self.exit_status = Some(status.exit_code());
                }
                Ok(None) => {
                    // PTY EOF can race slightly ahead of waitpid.
                    // Retry asynchronously so we never stall the UI thread.
                    let child_arc = self.child.clone();
                    let entity = cx.entity().downgrade();
                    cx.spawn(async move |_, cx| {
                        for _ in 0..20 {
                            cx.background_executor()
                                .timer(std::time::Duration::from_millis(1))
                                .await;
                            if let Ok(mut child) = child_arc.lock() {
                                if let Ok(Some(status)) = child.try_wait() {
                                    let code = status.exit_code();
                                    let _ = entity.update(cx, |session: &mut Self, cx| {
                                        if !session.has_exited {
                                            session.has_exited = true;
                                            session.exit_status = Some(code);
                                            if code == 0 {
                                                session.reconnect_streak = 0;
                                                session.pending_reconnect_at = None;
                                            }
                                            cx.notify();
                                        }
                                    });
                                    return;
                                }
                            }
                        }
                        // 20 ms elapsed — give up and assume non-zero exit.
                        let _ = entity.update(cx, |session: &mut Self, cx| {
                            if !session.has_exited {
                                session.has_exited = true;
                                session.exit_status = Some(255);
                                cx.notify();
                            }
                        });
                    })
                    .detach();
                    return; // exit_status stays None until the task resolves
                }
                Err(_) => {
                    self.has_exited = true;
                    self.exit_status = Some(255);
                }
            }
        } else {
            self.has_exited = true;
            self.exit_status = Some(255);
        }
        if self.exit_status == Some(0) {
            self.reconnect_streak = 0;
            self.pending_reconnect_at = None;
        }
        cx.notify();
    }
}

impl Render for TerminalSession {
    fn render(&mut self, _window: &mut Window, _cx: &mut Context<Self>) -> impl IntoElement {
        div()
            .size_full()
            .key_context("omnimux_terminal")
            .child(self.terminal_view.clone())
    }
}

/// If the process environment has no UTF-8 locale (common for macOS GUI apps),
/// set LANG/LC_CTYPE so local shells and ssh inherit a sane default. The remote
/// startup script applies the same fix (client LANG is not SendEnv'd).
fn apply_utf8_locale_env(cmd: &mut CommandBuilder) {
    let lc_all = std::env::var("LC_ALL").ok();
    let lc_ctype = std::env::var("LC_CTYPE").ok();
    let lang = std::env::var("LANG").ok();
    let effective = lc_all
        .as_deref()
        .or(lc_ctype.as_deref())
        .or(lang.as_deref())
        .unwrap_or("");
    let lower = effective.to_ascii_lowercase();
    if lower.contains("utf-8") || lower.contains("utf8") {
        return;
    }

    let utf8 = match lang.as_deref() {
        None | Some("") | Some("C") | Some("POSIX") => "en_US.UTF-8".to_owned(),
        Some(l) => match l.rsplit_once('.') {
            Some((base, _)) => format!("{base}.UTF-8"),
            None => format!("{l}.UTF-8"),
        },
    };
    cmd.env("LANG", &utf8);
    cmd.env("LC_CTYPE", &utf8);
    // LC_ALL overrides LANG/LC_CTYPE; replace a non-UTF-8 value if present.
    if lc_all.is_some() {
        cmd.env("LC_ALL", &utf8);
    }
}

impl Drop for TerminalSession {
    fn drop(&mut self) {
        self.close();
    }
}

fn truncate_chars(s: &str, max: usize) -> String {
    let mut count = 0;
    let mut truncated = String::new();
    let mut prev_was_zwj = false;
    let mut iter = s.chars().peekable();
    
    while let Some(c) = iter.next() {
        let is_modifier = matches!(c, '\u{0300}'..='\u{036F}' | '\u{200D}' | '\u{FE00}'..='\u{FE0F}' | '\u{1F3FB}'..='\u{1F3FF}');
        let is_new_cluster = !is_modifier && !prev_was_zwj;
        
        if is_new_cluster {
            if count >= max {
                return format!("{truncated}…");
            }
            count += 1;
        }
        
        truncated.push(c);
        prev_was_zwj = c == '\u{200D}';
    }
    
    truncated
}

#[cfg(test)]
mod tests {
    use super::truncate_chars;

    #[test]
    fn test_truncate_chars() {
        assert_eq!(truncate_chars("abc", 2), "ab…");
        assert_eq!(truncate_chars("👨‍👩‍👦", 1), "👨‍👩‍👦");
        assert_eq!(truncate_chars("👨‍👩‍👦x", 1), "👨‍👩‍👦…");
        assert_eq!(truncate_chars("👨‍👩‍👦x", 2), "👨‍👩‍👦x");
        assert_eq!(truncate_chars("a👨‍👩‍👦", 1), "a…");
        assert_eq!(truncate_chars("a👨‍👩‍👦", 2), "a👨‍👩‍👦");
    }
}
