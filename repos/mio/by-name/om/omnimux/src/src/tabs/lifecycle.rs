use super::TerminalTabs;
use crate::hosts::{resolve_host, validate_host_option};
use crate::session::TerminalSession;
use crate::settings::save_session;
use gpui::prelude::*;
use gpui::*;
use std::time::{Duration, Instant};

impl TerminalTabs {
    pub fn on_session_exited(
        &mut self,
        session: WeakEntity<TerminalSession>,
        cx: &mut Context<Self>,
    ) {
        let Some(index) = self.tab_index_for(&session) else {
            return;
        };

        let session_ref = self.tabs[index].read(cx);
        if !session_ref.has_exited {
            return;
        }
        let success = session_ref.exit_status == Some(0);

        if !success && self.auto_reconnect {
            self.schedule_reconnect(index, cx);
        } else if !self.keep_tab_after_exit
            && Self::should_close_exited_tab(Some(session_ref), self.auto_reconnect)
        {
            self.close_tab_at(index, cx);
        }

        cx.notify();
    }

    fn tab_index_for(&self, session: &WeakEntity<TerminalSession>) -> Option<usize> {
        let id = session.entity_id();
        self.tabs.iter().position(|t| t.entity_id() == id)
    }

    pub(crate) fn should_close_exited_tab(
        session: Option<&TerminalSession>,
        auto_reconnect: bool,
    ) -> bool {
        let Some(session) = session else {
            return false;
        };
        Self::session_exit_should_close(session.has_exited, session.exit_status, auto_reconnect)
    }

    pub(crate) fn session_exit_should_close(
        has_exited: bool,
        exit_status: Option<u32>,
        auto_reconnect: bool,
    ) -> bool {
        if !has_exited {
            return false;
        }
        let success = exit_status == Some(0);
        !(auto_reconnect && !success)
    }

    pub(crate) fn kill_all_sessions(&mut self, cx: &mut Context<Self>) {
        for tab in &self.tabs {
            tab.update(cx, |session, _| session.close());
        }
    }

    fn schedule_reconnect(&mut self, index: usize, cx: &mut Context<Self>) {
        let Some(session) = self.tabs.get(index).cloned() else {
            return;
        };
        let session_weak = session.downgrade();
        let (ready, host, streak, wait) = session.update(cx, |session, _| {
            if session.pending_reconnect_at.is_none() {
                let shift = session.reconnect_streak.min(6);
                let delay_ms = 250u64.saturating_mul(1u64 << shift);
                session.pending_reconnect_at =
                    Some(Instant::now() + Duration::from_millis(delay_ms));
                session.reconnect_streak = session.reconnect_streak.saturating_add(1);
            }
            let deadline = session.pending_reconnect_at.unwrap();
            let ready = Instant::now() >= deadline;
            let wait = if ready {
                Duration::ZERO
            } else {
                deadline.saturating_duration_since(Instant::now())
            };
            (
                ready,
                session.host.clone(),
                session.reconnect_streak,
                wait,
            )
        });

        // Resolve index by entity id — tabs may have closed/moved during the wait.
        let Some(index) = self.tab_index_for(&session_weak) else {
            return;
        };

        if ready {
            self.reconnect_tab_at(index, host, streak, cx);
            return;
        }

        let tabs = cx.entity().downgrade();
        cx.spawn(async move |_, cx| {
            cx.background_executor().timer(wait).await;
            let _ = tabs.update(cx, |tabs, cx| {
                if let Some(index) = tabs.tab_index_for(&session_weak) {
                    tabs.schedule_reconnect(index, cx);
                }
            });
        })
        .detach();
    }

    pub(crate) fn reconnect_tab_at(
        &mut self,
        index: usize,
        host: Option<String>,
        streak: u32,
        cx: &mut Context<Self>,
    ) {
        if let Some(session) = self.tabs.get(index) {
            session.update(cx, |session, _| session.close());
        }
        let colors = self.terminal_palette.clone();
        let font_size = self.font_size;
        let osc52 = self.osc52.into();
        let dynamic_tab_title = self.dynamic_tab_title;
        let tabs_weak = cx.entity().downgrade();
        self.tabs[index] = cx.new(|cx| {
            let mut session = TerminalSession::new(
                host,
                colors,
                font_size,
                osc52,
                dynamic_tab_title,
                tabs_weak,
                cx,
            );
            session.reconnect_streak = streak;
            session
        });
        if self.active_tab == index {
            self.focus_active_terminal = true;
        }
        self.persist_sessions_if_enabled(cx);
        cx.notify();
    }

    /// Index that should stay active after the tab at `closed` is removed from
    /// a strip of `remaining` tabs (i.e. the post-removal length) whose active
    /// tab was `active` before the removal. Closing a tab before the active one
    /// shifts that tab left, so the active index must shift with it.
    pub(crate) fn active_tab_after_close(active: usize, closed: usize, remaining: usize) -> usize {
        if remaining == 0 {
            return 0;
        }
        if closed < active {
            active - 1
        } else {
            active.min(remaining - 1)
        }
    }

    pub(crate) fn close_tab_at(&mut self, index: usize, cx: &mut Context<Self>) {
        if index >= self.tabs.len() {
            return;
        }
        self.tabs[index].update(cx, |session, _| session.close());
        self.tabs.remove(index);
        self.active_tab = Self::active_tab_after_close(self.active_tab, index, self.tabs.len());
        if self.tabs.is_empty() {
            self.show_host_prompt = true;
            self.selected_host_index = 0;
            self.ssh_hosts = Self::get_available_hosts(&self.tabs, cx);
            self.focus_ui = true;
        } else {
            self.focus_active_terminal = true;
        }
        self.persist_sessions_if_enabled(cx);
        cx.notify();
    }

    pub(crate) fn open_host_prompt(&mut self, window: &mut Window, cx: &mut Context<Self>) {
        self.show_host_prompt = true;
        self.selected_host_index = 0;
        self.ssh_hosts = Self::get_available_hosts(&self.tabs, cx);
        self.host_input.update(cx, |input, cx| {
            input.set_value("", window, cx);
        });
        self.focus_ui = true;
        cx.notify();
    }

    pub(crate) fn open_tab_for_host(
        &mut self,
        host_opt: Option<String>,
        window: &mut Window,
        cx: &mut Context<Self>,
    ) {
        crate::settings::add_recent_host(host_opt.as_deref().unwrap_or("localhost"));
        if let Some(ref target_host) = host_opt {
            let mut to_remove = None;
            for (i, tab) in self.tabs.iter().enumerate() {
                if tab.read(cx).host.as_ref() == Some(target_host) {
                    to_remove = Some(i);
                    break;
                }
            }
            if let Some(i) = to_remove {
                self.close_tab_at(i, cx);
            }
        }

        let colors = self.terminal_palette.clone();
        let font_size = self.font_size;
        let osc52 = self.osc52.into();
        let dynamic_tab_title = self.dynamic_tab_title;
        let tabs_weak = cx.entity().downgrade();
        let new_tab = cx.new(|cx| {
            TerminalSession::new(
                host_opt,
                colors,
                font_size,
                osc52,
                dynamic_tab_title,
                tabs_weak,
                cx,
            )
        });
        self.tabs.push(new_tab);
        self.active_tab = self.tabs.len() - 1;
        self.show_host_prompt = false;
        self.focus_active_session(window, cx);
        self.persist_sessions_if_enabled(cx);
        cx.notify();
    }

    pub(crate) fn submit_host_prompt(&mut self, window: &mut Window, cx: &mut Context<Self>) {
        let visible = self.get_visible_hosts(cx);
        let selected = visible
            .get(self.selected_host_index.min(visible.len().saturating_sub(1)))
            .map(|s| s.host.as_str());
        let input = self.host_input.read(cx).value().to_string();
        let final_host = resolve_host(&input, selected);
        if let Ok(host_opt) = validate_host_option(&final_host) {
            self.open_tab_for_host(host_opt, window, cx);
        } else {
            cx.notify();
        }
    }

    pub(crate) fn persist_sessions_if_enabled(&self, cx: &App) {
        if self.remember_session {
            let hosts: Vec<Option<String>> =
                self.tabs.iter().map(|t| t.read(cx).host.clone()).collect();
            save_session(&hosts);
        }
    }

    pub(crate) fn remove_exited_tabs(&mut self, cx: &mut Context<Self>) {
        if self.keep_tab_after_exit {
            return;
        }
        let auto_reconnect = self.auto_reconnect;
        let mut to_close = Vec::new();
        for (i, tab) in self.tabs.iter().enumerate() {
            if Self::should_close_exited_tab(Some(tab.read(cx)), auto_reconnect) {
                to_close.push(i);
            }
        }
        for i in to_close.into_iter().rev() {
            self.close_tab_at(i, cx);
        }
    }

    pub(crate) fn refresh_appearance(
        &mut self,
        window: &mut Window,
        cx: &mut Context<Self>,
    ) {
        self.last_appearance = None;
        let appearance =
            crate::palette::effective_appearance(self.appearance_mode, window.appearance());
        self.sync_appearance(appearance, window, cx);
    }

    pub(crate) fn set_appearance_mode(
        &mut self,
        mode: crate::settings::AppearanceMode,
        window: &mut Window,
        cx: &mut Context<Self>,
    ) {
        self.appearance_mode = mode;
        crate::settings::save_settings_from_tabs(self);
        self.refresh_appearance(window, cx);
        cx.notify();
    }

    pub(crate) fn sync_appearance(
        &mut self,
        appearance: WindowAppearance,
        window: &mut Window,
        cx: &mut Context<Self>,
    ) {
        if self.last_appearance == Some(appearance) {
            return;
        }
        self.last_appearance = Some(appearance);
        gpui_component::theme::Theme::change(appearance, Some(window), cx);
        self.terminal_palette = crate::palette::palette_for_appearance(appearance);
        let palette_clone = self.terminal_palette.clone();
        for tab in &self.tabs {
            tab.update(cx, |session, cx| {
                session.terminal_view.update(cx, |tv, cx| {
                    let mut config = tv.config().clone();
                    config.colors = palette_clone.clone();
                    tv.update_config(config, cx);
                });
            });
        }
        cx.notify();
    }
}

#[cfg(test)]
mod tests {
    use super::TerminalTabs;

    #[test]
    fn should_close_exited_tab_when_not_keeping() {
        assert!(TerminalTabs::session_exit_should_close(true, Some(1), false));
    }

    #[test]
    fn should_close_successful_exit_with_auto_reconnect() {
        assert!(TerminalTabs::session_exit_should_close(true, Some(0), true));
    }

    #[test]
    fn should_not_close_failed_exit_with_auto_reconnect() {
        assert!(!TerminalTabs::session_exit_should_close(true, Some(1), true));
    }

    #[test]
    fn should_not_close_running_session() {
        assert!(!TerminalTabs::session_exit_should_close(false, None, false));
    }

    #[test]
    fn closing_tab_before_active_keeps_the_same_tab_active() {
        // Tabs [0, 1, 2], tab 2 active; closing tab 0 leaves [1, 2] and the
        // formerly active tab 2 now lives at index 1.
        assert_eq!(TerminalTabs::active_tab_after_close(2, 0, 2), 1);
        assert_eq!(TerminalTabs::active_tab_after_close(1, 0, 2), 0);
    }

    #[test]
    fn closing_active_tab_activates_the_next_one() {
        assert_eq!(TerminalTabs::active_tab_after_close(1, 1, 2), 1);
    }

    #[test]
    fn closing_last_active_tab_falls_back_to_previous() {
        assert_eq!(TerminalTabs::active_tab_after_close(2, 2, 2), 1);
    }

    #[test]
    fn closing_tab_after_active_leaves_active_unchanged() {
        assert_eq!(TerminalTabs::active_tab_after_close(0, 1, 2), 0);
        assert_eq!(TerminalTabs::active_tab_after_close(1, 2, 2), 1);
    }

    #[test]
    fn closing_only_tab_resets_to_zero() {
        assert_eq!(TerminalTabs::active_tab_after_close(0, 0, 0), 0);
    }
}
