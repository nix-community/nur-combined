use super::ChromeColors;
use super::TerminalTabs;
use crate::settings::save_session;
use gpui::prelude::*;
use gpui::*;

#[derive(Clone)]
struct TabDrag {
    index: usize,
    label: SharedString,
}

impl Render for TabDrag {
    fn render(&mut self, _: &mut Window, _: &mut Context<Self>) -> impl IntoElement {
        div()
            .px_3()
            .py_1()
            .rounded_sm()
            .bg(rgb(0x3b82f6))
            .text_color(rgb(0xffffff))
            .text_sm()
            .child(self.label.clone())
    }
}

pub fn render_tab_bar(
    this: &TerminalTabs,
    colors: ChromeColors,
    cx: &mut Context<TerminalTabs>,
) -> impl IntoElement {
    let mut tab_bar = div()
        .id("tab_bar")
        .flex()
        .flex_row()
        .flex_1()
        .min_w(px(0.0))
        .h_full()
        .overflow_x_scroll()
        .track_scroll(&this.tab_scroll_handle)
        .items_center();

    for (i, session) in this.tabs.iter().enumerate() {
        let bg_color = if i == this.active_tab {
            colors.active
        } else {
            colors.bar
        };
        let session_read = session.read(cx);
        let has_bell = session_read.has_bell;
        let tab_label = session_read.tab_label();
        let drag = TabDrag {
            index: i,
            label: tab_label.clone().into(),
        };

        let is_active = i == this.active_tab;
        let host_clone = session_read.host.clone();
        let show_refresh = is_active && host_clone.is_some();

        let tab = div()
            .id(("tab", i))
            .flex()
            .flex_row()
            .flex_shrink_0()
            .items_center()
            .px_4()
            .h_full()
            .bg(bg_color)
            .border_r_1()
            .border_color(colors.border)
            .cursor_pointer()
            .on_click(cx.listener(move |this, _, window, cx| {
                this.activate_tab_at(i, window, cx);
            }))
            .on_drag(drag, |drag, _, _, cx| cx.new(|_| drag.clone()))
            .drag_over::<TabDrag>({
                let active_border = colors.active;
                move |style, drag, _, _| {
                    if drag.index < i {
                        // Drop goes after target -> highlight right edge
                        style.border_r_2().border_color(active_border)
                    } else if drag.index > i {
                        // Drop goes before target -> highlight left edge
                        style.border_l_2().border_r_0().border_color(active_border)
                    } else {
                        style
                    }
                }
            })
            .on_drop(cx.listener(move |this, drag: &TabDrag, window, cx| {
                let from = drag.index;
                let to = i;
                if from == to || from >= this.tabs.len() || to >= this.tabs.len() {
                    return;
                }
                let tab = this.tabs.remove(from);
                let insert_at = to;
                this.tabs.insert(insert_at, tab);
                if this.remember_session {
                    let hosts: Vec<Option<String>> =
                        this.tabs.iter().map(|t| t.read(cx).host.clone()).collect();
                    save_session(&hosts);
                }
                this.activate_tab_at(insert_at, window, cx);
            }))
            .child(
                div()
                    .when(has_bell, |d| d.text_color(rgb(0xf59e0b)))
                    .when(!has_bell, |d| d.text_color(colors.text))
                    .text_sm()
                    .child(tab_label),
            )
            .when(show_refresh, |tab_div| {
                tab_div.child(
                    div()
                        .id(("refresh_tab", i))
                        .flex_shrink_0()
                        .flex()
                        .items_center()
                        .justify_center()
                        .w(px(20.0))
                        .h(px(20.0))
                        .ml_1()
                        .hover(|style| style.bg(colors.hover).rounded_sm())
                        .on_mouse_down(MouseButton::Left, |_, window, cx| {
                            window.prevent_default();
                            cx.stop_propagation();
                        })
                        .child(
                            div()
                                .child("\u{f021}") // FA refresh
                                .font_family("Symbols Nerd Font Mono")
                                .text_color(colors.muted)
                                .text_xs(),
                        )
                        .on_click(cx.listener({
                            let host_clone = host_clone.clone();
                            move |this, _, _, cx| {
                                cx.stop_propagation();
                                this.reconnect_tab_at(i, host_clone.clone(), 0, cx);
                            }
                        })),
                )
            })
            .child(
                div()
                    .id(("close_tab", i))
                    .flex_shrink_0()
                    .flex()
                    .items_center()
                    .justify_center()
                    .w(px(20.0))
                    .h(px(20.0))
                    .ml_1()
                    .hover(|style| style.bg(colors.hover).rounded_sm())
                    .on_mouse_down(MouseButton::Left, |_, window, cx| {
                        window.prevent_default();
                        cx.stop_propagation();
                    })
                    .child(
                        div()
                            .child("\u{f00d}") // FA times — avoid color-emoji ✕
                            .font_family("Symbols Nerd Font Mono")
                            .text_color(colors.muted)
                            .text_xs(),
                    )
                    .on_click(cx.listener(move |this, _, _, cx| {
                        cx.stop_propagation();
                        this.close_tab_at(i, cx);
                    })),
            );

        tab_bar = tab_bar.child(tab);
    }

    let action_button = |id: &'static str, glyph: &'static str| {
        div()
            .id(id)
            .flex()
            .flex_shrink_0()
            .items_center()
            .justify_center()
            .h(px(28.0))
            .w(px(32.0))
            .rounded_sm()
            .cursor_pointer()
            .hover(|style| style.bg(colors.hover))
            .on_mouse_down(MouseButton::Left, |_, window, cx| {
                window.prevent_default();
                cx.stop_propagation();
            })
            .child(
                div()
                    .child(glyph)
                    .font_family("Symbols Nerd Font Mono")
                    .text_color(colors.text),
            )
    };

    div()
        .flex()
        .flex_shrink_0()
        .items_center()
        .w_full()
        .h(px(32.0))
        .bg(colors.bar)
        .border_b_1()
        .border_color(colors.border)
        .occlude()
        .child(tab_bar)
        .child(action_button("new_tab_btn", "\u{f067}").on_click(cx.listener(
            |this, _, window, cx| {
                cx.stop_propagation();
                this.open_host_prompt(window, cx);
            },
        )))
        // Search stays available on Ctrl/Cmd+F; the tab-bar button is hidden by
        // default so the appearance toggle (light/dark/auto) takes its place.
        .child(
            action_button(
                "appearance_btn",
                match this.appearance_mode {
                    crate::settings::AppearanceMode::Light => "\u{f185}", // sun
                    crate::settings::AppearanceMode::Dark => "\u{f186}",  // moon
                    crate::settings::AppearanceMode::Auto => "\u{f042}",  // half circle
                },
            )
            .on_click(cx.listener(|this, _, window, cx| {
                cx.stop_propagation();
                let next = this.appearance_mode.next();
                this.set_appearance_mode(next, window, cx);
            })),
        )
        .child(action_button("settings_btn", "\u{f013}").on_click(cx.listener(
            |this, _, _, cx| {
                cx.stop_propagation();
                this.show_settings = true;
                this.focus_ui = true;
                cx.notify();
            },
        )))
}
