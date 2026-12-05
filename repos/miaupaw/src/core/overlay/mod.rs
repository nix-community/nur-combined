/// - `primitives.rs` — draw_rect, draw_filled_rect, set_pixel, copy_region
///
/// Overlay — full-screen magnifier overlay module.
///
/// Structure:
/// - `mod.rs` — OverlayApp (public API, state, render, handle_action, spring physics)
/// - `hud.rs` — HUD: self-contained entity (state + animation + rendering)
/// - `magnifier.rs` — zoomed pixel rendering, grid, crosshair, HEX text
/// - `glass.rs` — glassmorphism effect (box blur + frosted tint)
/// - `primitives.rs` — draw_rect, draw_filled_rect, set_pixel, copy_region
/// - `glow.rs` — firefly sprite (white core, coloured halo) for the blink effect
mod glass;
mod glow;
pub mod hud;
mod magnifier;
pub mod primitives;
pub mod shapes;

// State-machine tests (handle_action / take_session) live in overlay_tests.rs.
#[cfg(test)]
#[path = "overlay_tests.rs"]
mod tests;

// Re-export shared rendering primitives for other core modules (e.g. About window)
pub use glass::draw_frosted_rect;

use crate::core::capture::PhysicalCanvas;
#[cfg(unix)]
use crate::core::capture::ScreenCapture;
use crate::core::config::Config;
use image::Rgba;
#[cfg(unix)]
use wayland_client::protocol::wl_output;
use std::collections::HashMap;
use std::time::Instant;

use primitives::copy_region;

// ── Render-loop invariant constants ──────────────────────────────────────────

/// SHM buffer rotation depth (Wayland triple buffering; worst case for others).
pub const SHM_BUFFER_ROTATION: usize = 3;

/// Max dirty rects born per frame: satellite + magnifier∪deck + HUD.
/// Adding a new rect source? INCREASE this — otherwise history shrinks below
/// the rotation depth and stale buffers stop restoring background (ghosts).
pub const MAX_DIRTY_RECTS_PER_FRAME: usize = 3;

/// The dirty deque is NOT cleared after restore — it is a sliding history:
/// every buffer in the rotation must get to restore background from ITS old
/// rects when it returns from the pool.
pub const DIRTY_RECT_HISTORY: usize = SHM_BUFFER_ROTATION * MAX_DIRTY_RECTS_PER_FRAME + 1;

/// Seconds before auto_cancel when the frame starts pulsing (and main.rs
/// kicks the idle overlay's render — see the run_wayland_daemon timer).
pub const WATCHDOG_WARNING_WINDOW_SECS: u64 = 10;

pub struct RepeatState {
    pub dx: i32,
    pub dy: i32,
    pub is_jump: bool,
    pub started: Instant,
    pub last_repeat: Instant,
}

/// One pick: color + pick-time coordinate in per-tile-physical form.
#[derive(Clone, Copy)]
pub struct Pick {
    pub color: Rgba<u8>,
    pub tile: usize,
    pub phys_x: i32,
    pub phys_y: i32,
}

/// Overlay session outcome — everything the finalizers (daemon / --pick)
/// need, from a single `take_session()` call. The "derive logical BEFORE
/// take" ordering invariant is encapsulated inside — callers have no
/// ordering left to get wrong.
pub struct SessionResult {
    pub colors: Vec<Rgba<u8>>,
    /// Absolute-logical view (compositor space) — derived from phys_coords via canvas.
    pub coords: Vec<(i32, i32)>,
    /// Per-tile physical (monitor_idx, phys_x, phys_y) — source of truth.
    pub phys_coords: Vec<(usize, i32, i32)>,
    /// Config snapshot — the session may have mutated it (zoom, format, HUD).
    pub config: Config,
}

pub struct OverlayApp {
    /// Pixel mosaic of all captured monitors. 
    /// Coordinates asked from it must be in the active tile's local physical space.
    pub canvas: PhysicalCanvas,

    // aim_pos — the logical AIM (arrows/jump move it independently of the mouse);
    // cursor_pos — the OS hardware cursor. They diverge during keyboard
    // navigation — a satellite is drawn at the aim point then.
    pub buf_width: u32,
    pub buf_height: u32,
    pub aim_pos: Option<(f64, f64)>,
    pub cursor_pos: Option<(f64, f64)>,
    pub scale_factor: f64,

    // Config holds all settings (aperture, size, colors, offsets)
    pub config: Config,

    pub backend_name: String,

    // Collected picks (serial mode): color + per-tile-physical coordinate as
    // one record — the "decks stay in lockstep" invariant is expressed by the
    // type, nothing to keep in sync. The logical coord view is derived on the
    // way out in `take_session()`.
    pub deck: Vec<Pick>,
    // Shutdown flag
    pub should_exit: bool,
    // Timing for first redraw
    first_redraw_time: Option<Instant>,

    // --- Core State ---
    pub last_frame_time: Option<Instant>,
    pub needs_redraw: bool,

    // --- Dirty Rect Optimization ---
    pub dirty_rects: std::collections::VecDeque<(i32, i32, usize, usize)>,
    /// ptr → tile_idx: which tile last performed a full copy into this SHM address.
    /// On dirty-path renders we verify the tile hasn't changed — otherwise foreign content
    /// could have overwritten the buffer while it was in SlotPool of another overlay.
    pub(crate) warmed_buffers: HashMap<usize, usize>,

    // --- Glassmorphism Scratchpads (shared between magnifier and HUD) ---
    pub blur_buf_1: Vec<u32>,
    pub blur_buf_2: Vec<u32>,

    // --- Sub-Entities ---
    pub magnifier: magnifier::Magnifier,
    pub hud: hud::Hud,

    // --- Visual Feedback ---
    pub flash_intensity: f32,

    // --- Keyboard Repeat Tracker ---
    pub repeat_tracker: Option<RepeatState>,

    // --- Final Blink Animation ---
    pub blink: Option<BlinkState>,

    // --- Watchdog (auto-exit on inactivity) ---
    pub last_activity: Instant,

    // Current monitor bounds in canvas-local coordinates (x, y, w, h).
    // Used by magnifier for edge-reflection and clamping on multi-monitor setups.
    // None = use canvas bounds (correct for Wayland per-output surfaces).
    pub monitor_rect: Option<(i32, i32, i32, i32)>,

    // --- update() → paint() bridge ---
    /// Magnifier frame color for this frame (watchdog pulse). update() writes, paint() reads.
    pub border_color: u32,
    /// Magnifier layout computed by update() for paint(). None — magnifier not drawn.
    magnifier_layout: Option<magnifier::Layout>,
}

/// State for the final color-capture animation.
/// While active, the magnifier is hidden; the overlay closes when the animation ends.
/// A single square in the blink animation train.
pub struct BlinkSquare {
    pub color: u32,
    pub delay: f32,             // stagger offset from train start (seconds)
}

/// Visual style of the blink. Flight mechanics (origin → cursor, stagger, arc,
/// easing) are shared; the style only decides HOW each particle is drawn.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BlinkStyle {
    /// Coloured squares with a white frame, shrinking towards the cursor. The classic.
    Converge,
    /// Fireflies: white core, coloured halo, a short trail. See `glow.rs`.
    Fireflies,
}

impl BlinkStyle {
    /// `physics.blink_effect` key → style. `None` = effect off (including an
    /// unknown value: better silently no animation than a panic on a typo).
    pub fn from_config(key: &str) -> Option<Self> {
        match key {
            "converge" => Some(Self::Converge),
            "fireflies" => Some(Self::Fireflies),
            _ => None,
        }
    }
}

// ---------------------------------------------------------------------------
// Flight constants. Tuned by the author on the blink bench (an HTML stand mirroring this math)
// (2026-11-29); its "as in code" preset must match these numbers. Shared ones
// apply to every style, private ones sit under each painter. Constants for
// now; they become `[blink]` / `[blink.fireflies]` keys once a second home for
// them exists (the operator's config), not before.
// ---------------------------------------------------------------------------

/// Seconds per particle; distance does not change it.
const BLINK_FLY_TIME: f32 = 0.5;
/// Launch stagger between the first and the last particle, seconds.
const BLINK_SPREAD: f32 = 0.21;
/// Horizontal ease-out power: 1 = even speed, higher = burst then braking.
const BLINK_H_POW: f32 = 1.65;
/// Arc height = ARC_K·|dx| + ARC_MIN (buffer pixels).
const BLINK_ARC_K: f32 = 0.19;
const BLINK_ARC_MIN: f32 = 13.0;
/// Fraction of the flight at which the apex is reached.
const BLINK_APEX_AT: f32 = 0.4;
/// Rise and fall powers: higher = lingers longer at the apex (hang time).
const BLINK_RISE_POW: f32 = 4.0;
const BLINK_FALL_POW: f32 = 3.0;
/// Anticipation: share of the flight before launch, during which the particle
/// backs off by ANTIC_PULL pixels. With PULL = 0 it is a plain pause before the jump.
const BLINK_ANTIC: f32 = 0.15;
const BLINK_ANTIC_PULL: f32 = 0.0;
/// Shrink window: size holds the start value until `.0`, reaches the end by `.1` (flight share).
const BLINK_SHRINK: (f32, f32) = (0.0, 0.75);

/// Converge: final square size, pixels.
const CONVERGE_END_SIZE: f32 = 4.0;

/// Fireflies: end radius; flicker (depth, Hz); trail (ghosts, lag ms,
/// brightness of each relative to the previous, radius relative to the particle).
const FIREFLY_END_RADIUS: f32 = 5.0;
const FIREFLY_FLICKER_AMP: f32 = 0.15;
const FIREFLY_FLICKER_HZ: f32 = 16.5;
const FIREFLY_TRAIL_GHOSTS: usize = 0;
const FIREFLY_TRAIL_LAG: f32 = 0.035;
const FIREFLY_TRAIL_DIM: f32 = 0.45;
const FIREFLY_TRAIL_RADIUS: f32 = 0.8;

/// A train of coloured particles converging from magnifier to cursor.
pub struct BlinkState {
    pub style: BlinkStyle,
    pub origin: (f32, f32),     // center of the magnifier grid area (animation start)
    pub squares: Vec<BlinkSquare>,
    pub start_size: f32,        // initial square size (magnifier grid size)
    pub started: Instant,       // start timestamp
    pub duration: f32,          // total duration for the entire train (seconds)
    pub fly_time: f32,          // flight time per individual square (seconds)
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub enum UserAction {
    Zoom(i32),
    ResizeMagnifier(i32),
    Nudge(i32, i32),
    Jump(i32, i32),
    ChangeFontSize(i32),
    ChangeAimSize(i32),
    SelectFormatDigit(usize),
    ToggleHud,
    /// Pick color under cursor.
    /// `serial: true` — add to deck (Shift+Click, Middle, Shift+Enter)
    /// `serial: false` — final pick, close overlay (Click, Enter)
    PickColor { serial: bool },
    /// Cancel operation (Esc, RMB). Clears the deck and closes the overlay.
    Cancel,
    /// Key release event (needed to stop keyboard auto-repeat movement).
    KeyRelease { dx: i32, dy: i32 },
}

impl OverlayApp {
    /// **Application initialization**
    ///
    /// Accepts a `PhysicalCanvas` (all monitors). Active tile = monitor under cursor.
    /// `background_buffer` mirrors the active tile's buffer — zero-copy, same Vec.
    pub fn new(
        canvas: PhysicalCanvas,
        mut config: Config,
        font_data: std::sync::Arc<Vec<u8>>,
        hud_font_data: std::sync::Arc<Vec<u8>>,
        backend_name: String,
        scale_factor: f64,
    ) -> Self {
        // Guarantee odd numbers for aperture and size (Optical Monolith foundation).
        // Critical for perfect centering of the central pixel.
        config.magnifier.aperture = magnifier::ensure_odd(config.magnifier.aperture as i32) as u32;
        config.magnifier.size = magnifier::ensure_odd(config.magnifier.size as i32) as u32;
        // --pick --average N override: applied BEFORE ensure_odd / aperture
        // clamp, so the CLI value still goes through the same normalisation
        // path as config-driven aim_size. Daemon path never sets this.
        if let Some(cli_avg) = crate::core::config::get_pick_average_override() {
            config.magnifier.aim_size = cli_avg;
        }
        config.magnifier.aim_size = magnifier::ensure_odd(config.magnifier.aim_size.max(1) as i32) as u32;
        if config.magnifier.aim_size > config.magnifier.aperture {
            config.magnifier.aim_size = config.magnifier.aperture;
        }

        let magnifier_font_size = config.font.size;
        let magnifier = magnifier::Magnifier::new(font_data, magnifier_font_size);
        let hud = hud::Hud::new(hud_font_data, scale_factor, config.hud.show);

        let active = canvas.active();
        let buf_width = active.capture.width;
        let buf_height = active.capture.height;
        let border_color = config.colors.frame;

        Self {
            canvas,
            buf_width,
            buf_height,
            aim_pos: None,
            cursor_pos: None,
            scale_factor,
            config,
            backend_name,
            deck: Vec::new(),
            should_exit: false,
            first_redraw_time: Some(Instant::now()),
            last_frame_time: None,
            needs_redraw: false,
            dirty_rects: std::collections::VecDeque::with_capacity(DIRTY_RECT_HISTORY + 2),
            warmed_buffers: HashMap::new(),
            blur_buf_1: Vec::new(),
            blur_buf_2: Vec::new(),
            magnifier,
            hud,
            flash_intensity: 0.0,
            repeat_tracker: None,
            blink: None,
            last_activity: Instant::now(),
            monitor_rect: None,
            border_color,
            magnifier_layout: None,
        }
    }

    /// Convenience: create from single-monitor ScreenCapture (Portal / KWin fallback).
    #[cfg(unix)]
    pub fn from_capture(
        capture: ScreenCapture,
        output: Option<wl_output::WlOutput>,
        config: Config,
        font_data: std::sync::Arc<Vec<u8>>,
        hud_font_data: std::sync::Arc<Vec<u8>>,
        backend_name: String,
        scale_factor: f64,
    ) -> Self {
        // X11-root path only — the root window's origin is (0,0) by protocol.
        Self::new(PhysicalCanvas::from_single(capture, output, (0, 0)), config, font_data, hud_font_data, backend_name, scale_factor)
    }

    /// Updates the physical mouse position from OS connectors.
    /// `x, y` — physical coordinates in the active tile's local space (not world).
    /// `world_x, world_y` — world coordinates for cross-monitor pixel sampling.
    pub fn update_cursor(&mut self, x: f64, y: f64) {
        self.last_activity = Instant::now();
        self.cursor_pos = Some((x, y));
        self.aim_pos = Some((x, y));
        self.needs_redraw = true;
    }

    /// Takes the session outcome: colors + both coord forms + config snapshot.
    /// The canvas stays put — the derive/take ordering is encapsulated here.
    pub fn take_session(&mut self) -> SessionResult {
        let picks = std::mem::take(&mut self.deck);
        let phys_coords: Vec<(usize, i32, i32)> =
            picks.iter().map(|p| (p.tile, p.phys_x, p.phys_y)).collect();
        let coords = self.canvas.logical_coords_for(&phys_coords);
        let colors = picks.iter().map(|p| p.color).collect();
        SessionResult { colors, coords, phys_coords, config: self.config.clone() }
    }

    /// Extract RGB from the XRGB u32 buffer of the active tile.
    pub fn get_pixel_rgba(&self, x: u32, y: u32) -> Rgba<u8> {
        let active = self.canvas.active();
        let idx = y as usize * active.capture.width as usize + x as usize;
        let val = active.capture.xrgb_buffer.get(idx).copied().unwrap_or(0);
        let r = ((val >> 16) & 0xFF) as u8;
        let g = ((val >> 8) & 0xFF) as u8;
        let b = (val & 0xFF) as u8;
        Rgba([r, g, b, 255])
    }

    pub fn sample_aim_color(&self, x: u32, y: u32) -> Rgba<u8> {
        let aim_radius = self.config.magnifier.aim_size.max(1) as i32 / 2;
        let (r, g, b) = self.canvas.sample_average(x as i32, y as i32, aim_radius);
        Rgba([r, g, b, 255])
    }

    /// Fast search for the next significant color change (Jump Target).
    /// Cuts through gradients and noise using a configurable sensitivity threshold.
    pub fn find_jump_target(&self, start_x: u32, start_y: u32, dx: i32, dy: i32) -> (f64, f64) {
        let base_color = self.get_pixel_rgba(start_x, start_y);
        let mut curr_x = start_x as i32;
        let mut curr_y = start_y as i32;
        let active = self.canvas.active();
        let w = active.capture.width as i32;
        let h = active.capture.height as i32;

        // Sensitivity threshold (radar sense). Configurable.
        let threshold = self.config.magnifier.jump_threshold;

        curr_x += dx;
        curr_y += dy;

        while curr_x >= 0 && curr_x < w && curr_y >= 0 && curr_y < h {
            let color = self.get_pixel_rgba(curr_x as u32, curr_y as u32);
            let diff_r = (base_color.0[0] as i32 - color.0[0] as i32).abs();
            let diff_g = (base_color.0[1] as i32 - color.0[1] as i32).abs();
            let diff_b = (base_color.0[2] as i32 - color.0[2] as i32).abs();
            
            // Use the maximum channel difference (Chebyshev distance for colors).
            let max_diff = diff_r.max(diff_g).max(diff_b);
            
            if max_diff > threshold {
                 break;
            }

            curr_x += dx;
            curr_y += dy;
        }

        // Clamp back to safe bounds in case we hit the screen edge.
        curr_x = curr_x.clamp(0, w - 1);
        curr_y = curr_y.clamp(0, h - 1);

        (curr_x as f64, curr_y as f64)
    }

    /// Minimum magnifier window size so text does not overflow the frame.
    /// Includes a 10 px margin top and bottom.
    fn min_window_for_text(&self) -> i32 {
        let h = self.magnifier.estimate_text_height(&self.config, None).ceil() as i32;
        if h > 0 { h + 20 } else { 0 }
    }

    /// Full render cache reset: all buffers are marked as "cold",
    /// dirty rects are cleared → next frame will be a full memcpy.
    /// Call only on complete background change (new capture, overlay exit).
    fn invalidate_render(&mut self) {
        self.warmed_buffers.clear();
        self.dirty_rects.clear();
    }

    /// Synchronizes buf_width/buf_height when the active monitor changes.
    /// Called from redraw() before each render in the Mirror architecture.
    ///
    /// Does NOT touch dirty_rects — managed by the connector via per-overlay swap.
    /// Does NOT touch warmed_buffers — keyed by SHM ptr address, unique per monitor.
    /// Entries for other monitors remain valid.
    pub fn sync_active_tile(&mut self) {
        let tile = self.canvas.active();
        self.buf_width = tile.capture.width;
        self.buf_height = tile.capture.height;
        
        // Dynamically adopt the scale of the active monitor.
        // This solves the problem of "huge HUD on 1:1 monitors".
        if (self.scale_factor - tile.scale).abs() > 0.01 {
            self.scale_factor = tile.scale;
            self.hud.update_scale(self.scale_factor);
            // Re-apply font size to recalculate properly scaled glyphs
            self.magnifier.update_scale(self.config.font.size);
        }
    }

    /// Universal entry point for user events from all platforms.
    /// Mutates overlay state in response to user intent.
    pub fn handle_action(&mut self, action: UserAction) {
        self.last_activity = Instant::now();
        match action {
            UserAction::Zoom(delta) => {
                // Adjust aperture (field of view).
                // Pure math: 10% step, minimum 2 pixels.
                // At current < 20, the curve matches the standard step 2 (micro-level).
                // Step is always even (bitwise & !1) to preserve the odd size invariant (Optical Monolith).
                let current = self.config.magnifier.aperture as i32;
                let limit = self.config.magnifier.size as i32;
                let step = (current / 10).max(2) & !1;
                let new_aperture = (current - delta * step).clamp(1, limit);

                if new_aperture as u32 != self.config.magnifier.aperture {
                    self.config.magnifier.aperture = new_aperture as u32;
                    // aim_size cannot exceed aperture
                    if self.config.magnifier.aim_size > self.config.magnifier.aperture {
                        self.config.magnifier.aim_size = self.config.magnifier.aperture;
                    }
                    self.invalidate_render();
                }
            }
            UserAction::ResizeMagnifier(delta) => {
                // Change the physical window size on screen.
                // Pure math: 10% step, minimum 2 pixels.
                // Step is always even (bitwise & !1) to preserve the odd size invariant (Optical Monolith).
                let current = self.config.magnifier.size as i32;
                let step = (current / 10).max(2) & !1;
                let mut new_size = (current + delta * step).clamp(15, 901);
                new_size = magnifier::ensure_odd(new_size);

                // --- Text floor (The Wall) ---
                // The magnifier window cannot shrink below the size of the text inside it.
                let min_text = self.min_window_for_text();
                if new_size < min_text {
                    new_size = min_text;
                    // Optical Monolith guarantee: even at the floor, size must remain odd.
                    new_size = magnifier::ensure_odd(new_size);
                }

                if new_size as u32 != self.config.magnifier.size {
                    self.config.magnifier.size = new_size as u32;

                    // If window shrank — pull aperture in so there's no "reducing glass" effect.
                    // Both values are odd, so centering stays intact.
                    if self.config.magnifier.aperture > self.config.magnifier.size {
                        self.config.magnifier.aperture = self.config.magnifier.size;
                    }
                    // aim_size cannot exceed aperture (cascading clamp following aperture).
                    if self.config.magnifier.aim_size > self.config.magnifier.aperture {
                        self.config.magnifier.aim_size = self.config.magnifier.aperture;
                    }

                    self.invalidate_render();
                }
            }
            UserAction::Nudge(dx, dy) => {
                // Precision 1-pixel aim nudge (Sniper mode).
                if let Some((x, y)) = self.aim_pos {
                    let active = self.canvas.active();
                    let new_x = (x + dx as f64).clamp(0.0, active.capture.width as f64 - 1.0);
                    let new_y = (y + dy as f64).clamp(0.0, active.capture.height as f64 - 1.0);
                    self.aim_pos = Some((new_x, new_y));
                    self.needs_redraw = true;

                    // Start repeat tracker only if the direction has changed.
                    // Otherwise the system repeat_key would reset our timer.
                    if !matches!(self.repeat_tracker, Some(ref r) if r.dx == dx && r.dy == dy && !r.is_jump) {
                        let now = Instant::now();
                        self.repeat_tracker = Some(RepeatState { dx, dy, is_jump: false, started: now, last_repeat: now });
                    }
                }
            }
            UserAction::Jump(dx, dy) => {
                // Hyperspace jump (to the next visual boundary).
                if let Some((x, y)) = self.aim_pos {
                    let target = self.find_jump_target(x as u32, y as u32, dx, dy);
                    self.aim_pos = Some(target);
                    self.needs_redraw = true;

                    // Start repeat tracker only if the direction has changed.
                    if !matches!(self.repeat_tracker, Some(ref r) if r.dx == dx && r.dy == dy && r.is_jump) {
                        let now = Instant::now();
                        self.repeat_tracker = Some(RepeatState { dx, dy, is_jump: true, started: now, last_repeat: now });
                    }
                }
            }
            UserAction::KeyRelease { dx, dy } => {
                // If the released key matches the currently running repeat — stop it.
                if matches!(self.repeat_tracker, Some(ref r) if r.dx == dx && r.dy == dy) {
                    self.repeat_tracker = None;
                }
            }
            UserAction::ChangeFontSize(delta) => {
                self.repeat_tracker = None; // Emergency stop: any font-size change halts movement
                // Change font size on the fly.
                // Renderer recalculates metrics without re-reading from disk.
                let current = self.config.font.size;
                
                #[allow(clippy::if_same_then_else)]
                let new_size = if current == 0.0 && delta > 0 {
                    10.0 // Wake from collapsed mode (Collapse -> Show)
                } else if current == 10.0 && delta < 0 {
                    0.0  // Collapse into hidden mode (Show -> Collapse)
                } else if current == 0.0 && delta < 0 {
                    0.0  // Already hidden
                } else {
                    (current + delta as f32 * 2.0).clamp(10.0, 200.0)
                };

                if (new_size - current).abs() > 0.1 {
                    self.config.font.size = new_size;
                    self.magnifier.update_scale(new_size);

                    // --- Organic text-pushes-frame floor ---
                    // If the new font is larger than the current window, text "pushes" the frame.
                    let min_text = self.min_window_for_text();
                    if min_text > self.config.magnifier.size as i32 {
                        self.config.magnifier.size = magnifier::ensure_odd(min_text) as u32;
                    }

                    self.invalidate_render();
                    self.hud.invalidate_cache();
                }
            }
            UserAction::ChangeAimSize(delta) => {
                // Pure math: 10% step, minimum 2 pixels.
                // Step is always even (bitwise & !1) to preserve the odd size invariant (Optical Monolith).
                // Capped at aperture — cannot average pixels that aren't displayed.
                let current = self.config.magnifier.aim_size as i32;
                let limit = self.config.magnifier.aperture as i32;
                let step = (current / 10).max(2) & !1;
                let mut new_aim = current + delta * step;
                new_aim = new_aim.clamp(1, limit);
                new_aim = magnifier::ensure_odd(new_aim);
                
                if new_aim as u32 != self.config.magnifier.aim_size {
                    self.config.magnifier.aim_size = new_aim as u32;
                    self.invalidate_render();
                }
            }
            UserAction::SelectFormatDigit(digit) => {
                self.repeat_tracker = None;
                // Digit → format via the `templates.keys` list (1..9, 0 → the first ten).
                // Outside the list — nothing: spare digits leave the selection alone.
                if let Some(key) = self.config.templates.digit_key(digit).map(str::to_string) {
                    self.config.templates.selected = key;
                    self.needs_redraw = true;
                    // Clear dirty rects to force a full magnifier redraw in case text length changed.
                    self.invalidate_render();
                    self.hud.invalidate_cache();
                }
            }
            UserAction::ToggleHud => {
                self.repeat_tracker = None;
                self.config.hud.show = !self.config.hud.show;
                self.hud.toggle(self.config.hud.show);
                self.needs_redraw = true;
            }
            UserAction::PickColor { serial } => {
                // Pick-disabled mode: every sample gesture is a no-op.
                // Esc/Cancel still works — overlay can be used as a read-only magnifier.
                if !self.config.pick.enabled { return; }
                self.repeat_tracker = None; // Emergency stop: picking a color interrupts movement
                if let Some((x, y)) = self.aim_pos {
                    let color = self.sample_aim_color(x as u32, y as u32);
                    // aim_pos = per-tile physical of the active tile —
                    // store as-is. Logical view derives on the way out in
                    // `take_session()` (canvas physical_to_logical).
                    self.deck.push(Pick {
                        color,
                        tile: self.canvas.active_idx,
                        phys_x: x as i32,
                        phys_y: y as i32,
                    });

                    if serial {
                        // Serial mode: flash + continue working.
                        self.flash_intensity = 1.0;
                        self.needs_redraw = true;
                    } else {
                        // Final pick: pick coordinates are logged inline in
                        // `ColorService::copy_color` (gray prefix before swatch,
                        // aligned per-deck) — color and coordinate travel as one Pick.
                        // Launch blink effect or exit immediately.
                        if let Some(style) = BlinkStyle::from_config(&self.config.physics.blink_effect) {
                            let target_size = self.config.magnifier.size as f64;
                            let grid_size = magnifier::ensure_odd(target_size.round() as i32) as f32;

                            // Grab the TRUE visual center of the magnifier from its state, to avoid
                            // "Desync State" during edge reflections or high animation speeds.
                            let (center_x, center_y) = self.magnifier.get_aperture_center()
                                .unwrap_or((x as f32, y as f32));

                            // Build the train: all colors from the deck (including the final pick).
                            // Stagger between launches is BLINK_SPREAD in total, evenly divided.
                            // Each particle flies the full BLINK_FLY_TIME — same speed regardless of count.
                            let count = self.deck.len();
                            // Fixed spread, evenly divided between particles:
                            // 2 colors — the whole gap, 10 — a dense tail.
                            let spread = if count <= 1 { 0.0 } else { BLINK_SPREAD };
                            let stagger_step = if count > 1 { spread / (count - 1) as f32 } else { 0.0 };

                            let squares: Vec<BlinkSquare> = self.deck.iter().enumerate().map(|(i, p)| {
                                let c = p.color;
                                let rgb = ((c.0[0] as u32) << 16)
                                         | ((c.0[1] as u32) << 8)
                                         | (c.0[2] as u32);
                                BlinkSquare { color: rgb, delay: i as f32 * stagger_step }
                            }).collect();

                            let fly_time = BLINK_FLY_TIME; // same speed as a single particle

                            // IMPORTANT: reset background caches and dirty regions.
                            self.invalidate_render();

                            self.blink = Some(BlinkState {
                                style,
                                origin: (center_x, center_y),
                                squares,
                                start_size: grid_size,
                                started: Instant::now(),
                                duration: fly_time + spread, // 1 color: FLY_TIME, many: + SPREAD
                                fly_time,
                            });
                            self.needs_redraw = true;
                        } else {
                            self.should_exit = true;
                        }
                    }
                }
            }
            UserAction::Cancel => {
                self.repeat_tracker = None;
                self.deck.clear();
                self.should_exit = true;
            }
        }
    }

    pub fn update_scale(&mut self, scale: f64) {
        self.scale_factor = scale;
        self.magnifier.update_scale(self.config.font.size);
        self.hud.update_scale(scale);
        self.invalidate_render();
    }

    /// dt from last_frame_time: defaults to 0.016 (first frame); anything
    /// above 100ms clamps to 0.016 (protects animations from idle spikes).
    /// The single frame-time source.
    fn tick_dt(&mut self) -> f64 {
        let now = Instant::now();
        let mut dt = self
            .last_frame_time
            .map(|t| t.elapsed().as_secs_f64())
            .unwrap_or(0.016);
        if dt > 0.1 {
            dt = 0.016;
        }
        self.last_frame_time = Some(now);
        dt
    }

    /// **Simulation phase: state tick without touching a single pixel.**
    ///
    /// The Hud pattern (update/render "intentionally separated") promoted to
    /// the orchestrator level. The internal order is an invariant:
    ///   1. needs_redraw = false (reset BEFORE animations — they re-arm it)
    ///   2. watchdog auto-cancel (→ should_exit)
    ///   3. flash decay
    ///   4. keyboard auto-repeat (moves the aim; refreshes last_activity)
    ///   5. blink lifecycle (train landed → blink=None + should_exit)
    ///   6. no blink: watchdog border pulse (→ border_color) + magnifier.step
    ///      (→ magnifier_layout) + hud.update
    ///
    /// Testable headless: no buffer, no display.
    pub fn update(&mut self, dt: f64) {
        // Reset the animation flag BEFORE the ticks — repeat/flash/blink re-arm it.
        // (Historical invariant: "repeat logic AFTER the needs_redraw reset".)
        self.needs_redraw = false;

        // --- Watchdog: auto-cancel on inactivity ---
        let inactive_secs_f = self.last_activity.elapsed().as_secs_f32();
        let timeout = self.config.system.auto_cancel;

        if timeout > 0 && inactive_secs_f >= timeout as f32 {
            self.should_exit = true;
            crate::core::terminal::log_step("System", "Watchdog: Auto-cancel triggered due to inactivity.");
        }

        // --- Flash Feedback Decay ---
        if self.flash_intensity > 0.0 {
            self.flash_intensity -= (dt as f32 * 5.0).max(0.1);
            if self.flash_intensity < 0.0 {
                self.flash_intensity = 0.0;
            }
            // Require redraw while flash is actively decaying
            self.needs_redraw = true;
        }

        // --- Custom keyboard auto-repeat (independent of OS) ---
        // Wayland's system key-repeat is unreliable. Our tracker:
        //   - set on first press (Nudge / Jump)
        //   - delay=350ms pause, rate=30ms (nudge) / 120ms (jump)
        //   - any other action resets the tracker
        if let Some(ref repeat) = self.repeat_tracker {
            // While the key is held — keep the loop alive so the timer ticks.
            self.needs_redraw = true;
            self.last_activity = Instant::now();

            let elapsed = repeat.started.elapsed().as_millis() as u64;
            let delay = 350; // Initial pause before repeat kicks in
            let rate = if repeat.is_jump { 120 } else { 30 }; // Interval between steps (ms)
            let (rdx, rdy, is_jump) = (repeat.dx, repeat.dy, repeat.is_jump);

            if elapsed > delay && repeat.last_repeat.elapsed().as_millis() as u64 >= rate
                && let Some((x, y)) = self.aim_pos {
                    if is_jump {
                        let target = self.find_jump_target(x as u32, y as u32, rdx, rdy);
                        self.aim_pos = Some(target);
                    } else {
                        let new_x = (x + rdx as f64).clamp(0.0, self.buf_width as f64 - 1.0);
                        let new_y = (y + rdy as f64).clamp(0.0, self.buf_height as f64 - 1.0);
                        self.aim_pos = Some((new_x, new_y));
                    }
                    // Safely update after releasing the immutable borrow.
                    self.repeat_tracker.as_mut().unwrap().last_repeat = Instant::now();
                }
        }

        // --- Blink lifecycle (the train is flying / has landed) ---
        if let Some(ref blink) = self.blink {
            if blink.started.elapsed().as_secs_f32() >= blink.duration {
                self.blink = None;
                self.should_exit = true;
            } else {
                self.needs_redraw = true;
            }
        }

        if self.blink.is_some() {
            // While blink is active: magnifier and HUD neither tick nor draw.
            self.magnifier_layout = None;
            return;
        }

        // --- Magnifier: border pulse + physics/geometry (only with a live aim) ---
        if let Some(pos) = self.aim_pos {
            // Border pulse as the timeout nears: theme → red, 0.5Hz → 2.5Hz.
            let timeout_f = timeout as f32;
            let warning_start = (timeout_f - WATCHDOG_WARNING_WINDOW_SECS as f32).max(0.0);

            self.border_color = if timeout > 0 && inactive_secs_f > warning_start {
                self.needs_redraw = true; // keep the loop alive for the animation
                let progress = (inactive_secs_f - warning_start) / WATCHDOG_WARNING_WINDOW_SECS as f32; // 0.0 -> 1.0
                let freq = 0.5 + progress * 2.0;
                let pulse = (inactive_secs_f * std::f32::consts::PI * 2.0 * freq).sin() * 0.5 + 0.5;

                let r_base = ((self.config.colors.frame >> 16) & 0xFF) as f32;
                let g_base = ((self.config.colors.frame >> 8) & 0xFF) as f32;
                let b_base = (self.config.colors.frame & 0xFF) as f32;

                let r = (r_base * (1.0 - pulse) + 255.0 * pulse) as u32;
                let g = (g_base * (1.0 - pulse) + 30.0 * pulse) as u32; // cleaner red
                let b = (b_base * (1.0 - pulse) + 30.0 * pulse) as u32;

                (0xFF << 24) | (r << 16) | (g << 8) | b
            } else {
                self.config.colors.frame
            };

            let ctx = magnifier::StepCtx {
                config: &self.config,
                canvas: &self.canvas,
                aim_pos: pos,
                local_mx: pos.0 as i32,
                local_my: pos.1 as i32,
                buf_w: self.buf_width as usize,
                buf_h: self.buf_height as usize,
                monitor_rect: self.monitor_rect,
            };
            let layout = self.magnifier.step(dt, &ctx);
            if layout.animating {
                self.needs_redraw = true;
            }
            self.magnifier_layout = Some(layout);
        } else {
            self.magnifier_layout = None;
        }

        // --- HUD: physics always ticks (even a hidden HUD slides out smoothly) ---
        if self.hud.update(dt, self.aim_pos, self.config.hud.show, self.scale_factor) {
            self.needs_redraw = true;
        }
    }

    /// **Paint phase: pixels from prepared state.**
    ///
    /// Order: dirty-restore/full copy → exit gate (no ghost frames) →
    /// blink squares OR (satellite → magnifier from Layout → deck → dirty
    /// bookkeeping → HUD). Returns `true` = partial damage.
    ///
    /// Purity exception: matrix rain (digital rain past the screen edge) is
    /// only discovered while drawing pixels — paint re-arms needs_redraw so
    /// the rain keeps falling.
    pub fn paint(&mut self, canvas: &mut [u32], width: u32, height: u32) -> bool {
        if width == 0 || height == 0 {
            return false;
        }

        let w = width as usize;
        let h = height as usize;

        // --- Dirty Rect / Buffer Warming ---
        // Wayland uses several SHM buffers (round-robin). "Warming" = the buffer
        // has received at least one full background copy. Only a warm buffer may
        // be updated partially (restore via the previous frame's dirty_rects
        // instead of a full ~32MB memcpy). A cold address ALWAYS gets a full copy.
        let active = self.canvas.active();
        let background = &active.capture.xrgb_buffer;

        let ptr = canvas.as_ptr() as usize;
        let tile_idx = self.canvas.active_idx;
        let is_warmed = self.warmed_buffers.get(&ptr) == Some(&tile_idx);

        let use_dirty = is_warmed && self.aim_pos.is_some() && !self.dirty_rects.is_empty();

        if use_dirty {
            // Fast path: restore only previous dirty regions from background
            for &(dx, dy, dw, dh) in &self.dirty_rects {
                copy_region(canvas, background, w, h, dx, dy, dw, dh);
            }
        } else {
            // Slow path: full background copy (first time seeing this buffer address for this monitor)
            let copy_len = background.len().min(canvas.len());
            if copy_len < canvas.len() {
                canvas.fill(0xFF000000); // Black letterbox for uninitialized SHM areas
            }
            canvas[..copy_len].copy_from_slice(&background[..copy_len]);
            self.warmed_buffers.insert(ptr, tile_idx);
        }

        // The app is exiting (watchdog / blink landed / Cancel) — background
        // restored, no UI drawn. No ghost frames!
        if self.should_exit {
            return use_dirty;
        }

        if let Some(ref blink) = self.blink {
            // =====================================================================
            // --- FINAL BLINK ANIMATION (replaces magnifier and HUD) ---
            // =====================================================================
            // Square positions are a pure function of time (lifecycle is in update()).
            let global_t = blink.started.elapsed().as_secs_f32();

            // Target = current mouse position (the cursor may have moved!).
            let target = self.aim_pos
                .map(|p| (p.0 as f32, p.1 as f32))
                .unwrap_or(blink.origin);

            // Particle position at t ∈ [0, 1) — one formula for both styles, the same
            // as `flight()` on the author's blink bench:
            //   anticipation: t < ANTIC → back off along the flight line, tt = the rest;
            //   horizontal:   xe = 1 − (1 − tt)^H_POW;
            //   arc:          rise 1 − (1 − u)^RISE_POW until APEX_AT, fall 1 − u^FALL_POW;
            //   size:         shrink ∈ [1 → 0] via smoothstep(SHRINK.0, SHRINK.1, tt).
            // Returns (x, y, shrink): 1 = start size, 0 = end size.
            let origin = blink.origin;
            let place = move |t: f32| -> (f32, f32, f32) {
                let dx = target.0 - origin.0;
                let dy = target.1 - origin.1;
                let dist = (dx * dx + dy * dy).sqrt().max(1.0);

                let (tt, back) = if BLINK_ANTIC > 0.0 && t < BLINK_ANTIC {
                    (0.0, BLINK_ANTIC_PULL * (t / BLINK_ANTIC * std::f32::consts::PI).sin())
                } else if BLINK_ANTIC > 0.0 {
                    ((t - BLINK_ANTIC) / (1.0 - BLINK_ANTIC), 0.0)
                } else {
                    (t, 0.0)
                };

                let xe = 1.0 - (1.0 - tt).powf(BLINK_H_POW);
                let height = dx.abs() * BLINK_ARC_K + BLINK_ARC_MIN;
                let lift = if tt < BLINK_APEX_AT {
                    1.0 - (1.0 - tt / BLINK_APEX_AT).powf(BLINK_RISE_POW)
                } else {
                    1.0 - ((tt - BLINK_APEX_AT) / (1.0 - BLINK_APEX_AT)).powf(BLINK_FALL_POW)
                };
                let shrink = 1.0 - glow::smoothstep(BLINK_SHRINK.0, BLINK_SHRINK.1, tt);

                let x = origin.0 + dx * xe - dx / dist * back;
                let y = origin.1 + dy * xe - dy / dist * back - height * lift;
                (x, y, shrink)
            };

            // Draw each train particle (earlier ones underneath later ones).
            for (i, sq) in blink.squares.iter().enumerate() {
                let local_t = global_t - sq.delay;
                if local_t < 0.0 { continue; } // hasn't launched yet
                let t = (local_t / blink.fly_time).min(1.0);
                if t >= 1.0 { continue; } // already landed

                match blink.style {
                    BlinkStyle::Converge => {
                        let (px, py, shrink) = place(t);

                        // Size: from start_size down to CONVERGE_END_SIZE via the shared shrink window.
                        let size = (CONVERGE_END_SIZE + (blink.start_size - CONVERGE_END_SIZE) * shrink).round() as i32;
                        let border = shrink.round() as i32;
                        let border = border.clamp(1, (size - 2).max(2) / 2);

                        let half = size / 2;
                        let bx = px as i32 - half;
                        let by = py as i32 - half;

                        // Border + fill as two filled rects (SIMD fill in primitives)
                        // instead of a per-pixel loop with a branch per pixel.
                        primitives::draw_filled_rect(canvas, w, h, bx, by, size as usize, size as usize, 0x00FFFFFF);
                        let inner = (size - 2 * border).max(0) as usize;
                        primitives::draw_filled_rect(canvas, w, h, bx + border, by + border, inner, inner, sq.color);
                    }
                    BlinkStyle::Fireflies => {
                        // Radius: from half the magnifier grid down to FIREFLY_END_RADIUS via the
                        // shared shrink window. The firefly is born magnifier-sized — it is the
                        // loupe collapsing into a spark.
                        let radius_at = |shrink: f32| {
                            FIREFLY_END_RADIUS + (blink.start_size * 0.5 - FIREFLY_END_RADIUS) * shrink
                        };

                        // Flicker: a brightness tremor, each with its own phase —
                        // the train does not pulse in unison.
                        let flicker = 1.0 - FIREFLY_FLICKER_AMP
                            + FIREFLY_FLICKER_AMP
                                * (local_t * FIREFLY_FLICKER_HZ * std::f32::consts::TAU + i as f32 * 2.3).sin();

                        // Trail: ghosts from the recent past, dimmer and smaller. Motion blur
                        // without a second buffer — past positions are a pure function of t.
                        // Ghost k sits k·LAG seconds behind at brightness DIM^k. GHOSTS = 0 = no trail.
                        for k in (0..FIREFLY_TRAIL_GHOSTS).rev().map(|k| k + 1) {
                            let tt = t - k as f32 * FIREFLY_TRAIL_LAG / blink.fly_time;
                            if tt <= 0.0 { continue; }
                            let (gx, gy, gshrink) = place(tt);
                            let dim = FIREFLY_TRAIL_DIM.powi(k as i32);
                            glow::draw_firefly(canvas, w, h, gx, gy, radius_at(gshrink) * FIREFLY_TRAIL_RADIUS, sq.color, dim * flicker);
                        }

                        let (px, py, shrink) = place(t);
                        glow::draw_firefly(canvas, w, h, px, py, radius_at(shrink), sq.color, flicker);
                    }
                }
            }

            // Dirty rect for the full train (origin → target, max size).
            let full_size = blink.start_size as i32;
            let ox = blink.origin.0 as i32;
            let oy = blink.origin.1 as i32;
            let tx = target.0 as i32;
            let ty = target.1 as i32;
            // 6px slack: a firefly starts with radius start_size/2 + END_RADIUS, and
            // its edge must not poke outside the rectangle that gets restored. On top —
            // the arc height by the same formula as place(): on a long flight it exceeds
            // the magnifier, and "full_size" alone would not cover it.
            let arc_height = ((tx - ox).abs() as f32 * BLINK_ARC_K + BLINK_ARC_MIN).ceil() as i32;
            let drx = (ox.min(tx) - full_size / 2 - 6).max(0);
            let dry = (oy.min(ty) - full_size / 2 - arc_height - 6).max(0);
            let drx2 = (ox.max(tx) + full_size / 2 + 6).min(w as i32);
            let dry2 = (oy.max(ty) + full_size / 2 + 6).min(h as i32);
            // The HUD is not drawn in the blink branch and cannot fend for
            // itself: its last position enters the deque as a one-shot goodbye
            // rect — otherwise, with the static damage narrowed, the HUD
            // lingers as a phantom until the animation ends.
            if let Some(hud_rect) = self.hud.take_prev_rect() {
                while self.dirty_rects.len() >= DIRTY_RECT_HISTORY {
                    self.dirty_rects.pop_front();
                }
                self.dirty_rects.push_back(hud_rect);
            }

            // History rotation — same as the normal path: without it the deque
            // grows for the whole blink (~one push per frame) and every paint
            // restores the entire accumulated tail. The train rect covers the
            // full trajectory every frame, so HISTORY depth is enough for the
            // round-robin buffers.
            while self.dirty_rects.len() >= DIRTY_RECT_HISTORY {
                self.dirty_rects.pop_front();
            }
            self.dirty_rects.push_back((drx, dry, (drx2 - drx) as usize, (dry2 - dry) as usize));
        } else {
            // =====================================================================
            // --- NORMAL RENDERING (magnifier, satellite cursor, color deck, HUD) ---
            // =====================================================================
            if let Some(pos) = self.aim_pos {
                let mut satellite_bounds = None;
                if let Some(phys) = self.cursor_pos {
                    let dx = pos.0 - phys.0;
                    let dy = pos.1 - phys.1;
                    let dist = (dx * dx + dy * dy).sqrt();
                    // Satellite when the system cursor lags the logical aim.
                    // The magnifier draws on top and cleanly covers it on overlap.
                    if dist > 10.0 {
                        satellite_bounds = Some(shapes::draw_satellite_cursor(
                            canvas, w, h, pos.0 as i32, pos.1 as i32
                        ));
                    }
                }

                if let Some(layout) = self.magnifier_layout.take() {
                    let ctx = magnifier::DrawCtx {
                        config: &self.config,
                        theme: &self.config.colors,
                        canvas: &self.canvas,
                        local_mx: pos.0 as i32,
                        local_my: pos.1 as i32,
                        flash_intensity: self.flash_intensity,
                        frame_color: self.border_color,
                    };
                    let (bounds, matrix_active) = self.magnifier.draw(
                        canvas, w, h, &layout, &ctx,
                        &mut self.blur_buf_1, &mut self.blur_buf_2,
                    );

                    // Matrix rain is visible → the rain must keep falling next frame.
                    if matrix_active {
                        self.needs_redraw = true;
                    }

                    let mut final_bounds = bounds;

                    // --- DRAW COLOR DECK ---
                    if !self.deck.is_empty() {
                        let (mag_start_x, mag_start_y, mag_total_w, mag_h) = bounds;
                        let mag_w = mag_h; // Since magnifier is always square, its outer width = outer height

                        // The deck lives below the magnifier; pinned to the bottom edge it
                        // temporarily hops above (decided in shapes::deck_origin_y).
                        let deck_y = shapes::deck_origin_y(mag_start_y, mag_h, h);
                        let deck_bounds = shapes::draw_color_deck(
                            canvas,
                            w,
                            h,
                            mag_start_x,
                            deck_y,
                            mag_w,
                            &self.deck,
                            self.border_color,
                        );

                        // Merge bounds (Union of Magnifier rect and Deck rect)
                        let f_x = mag_start_x.min(deck_bounds.0);
                        let f_y = mag_start_y.min(deck_bounds.1);

                        let f_w = (mag_start_x + mag_total_w as i32).max(deck_bounds.0 + deck_bounds.2 as i32) - f_x;
                        let f_h = (mag_start_y + mag_h as i32).max(deck_bounds.1 + deck_bounds.3 as i32) - f_y;

                        final_bounds = (f_x, f_y, f_w as usize, f_h as usize);
                    }

                    while self.dirty_rects.len() >= DIRTY_RECT_HISTORY {
                        self.dirty_rects.pop_front();
                    }
                    if let Some(sb) = satellite_bounds {
                        self.dirty_rects.push_back(sb);
                    }
                    self.dirty_rects.push_back(final_bounds);
                }

            } else if !self.dirty_rects.is_empty() {
                // The mouse left the overlay: the old magnifier was already restored
                // above — clean up. (Stays in paint: clearing BEFORE restore would
                // leave a ghost.)
                self.dirty_rects.clear();
                self.magnifier.reset();
                self.last_frame_time = None;
                self.hud.reset(self.config.hud.show);
            }

            // HUD: render draws only when at least partially visible;
            // physics already ticked in update().
            let active_tile = self.canvas.active();
            if let Some(hud_bounds) = self.hud.render(
                canvas, w, h, &active_tile.capture.xrgb_buffer,
                &mut self.blur_buf_1, &mut self.blur_buf_2,
                &self.config, &self.config.colors, &self.backend_name, self.scale_factor,
            ) {
                self.dirty_rects.push_back(hud_bounds);
            }
        }

        if let Some(start) = self.first_redraw_time.take() {
            let elapsed = start.elapsed().as_millis();
            crate::core::terminal::log_step("Perf", &format!("First Redraw completed in {}ms", elapsed));
        }

        use_dirty
    }

    /// **Main overlay render loop** — the connectors' public API, as before.
    /// Now a thin wrapper: time → [`update`] (simulation) → [`paint`] (pixels).
    /// Returns `true` (partial damage) / `false` (full damage).
    pub fn render(&mut self, canvas: &mut [u32], width: u32, height: u32) -> bool {
        let dt = self.tick_dt();
        self.update(dt);
        self.paint(canvas, width, height)
    }

}
