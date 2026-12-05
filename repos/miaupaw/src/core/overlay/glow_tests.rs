//!
//! Firefly tests: white core, coloured band, clean edge, any background.
//! Sample points are taken relative to the zone constants, not as bare numbers —
//! retuning the constants on the bench must not break the tests.

use super::*;

const W: usize = 128;
const H: usize = 128;
const CX: f32 = 64.0;
const CY: f32 = 64.0;
const R: f32 = 60.0;

fn canvas(fill: u32) -> Vec<u32> {
    vec![fill; W * H]
}

/// Pixel at radius `r` (share of R) to the right of the centre.
fn at(c: &[u32], r: f32) -> (u32, u32, u32) {
    let x = (CX + r * R).floor() as usize;
    let v = c[(CY as usize) * W + x];
    ((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF)
}

#[test]
fn test_core_is_white_on_black() {
    // Inside the plateau the core is white regardless of colour.
    let mut c = canvas(0);
    draw_firefly(&mut c, W, H, CX, CY, R, 0xFF0000, 1.0);
    let (r, g, b) = at(&c, CORE_SOLID * 0.5);
    assert!(r >= 250 && g >= 250 && b >= 250, "core must be white, got ({r},{g},{b})");
}

#[test]
fn test_band_is_pure_colour() {
    // Between the core's end and the band's end — pure colour: no white, no background.
    let mut c = canvas(0);
    draw_firefly(&mut c, W, H, CX, CY, R, 0xFF0000, 1.0);
    let (r, g, b) = at(&c, (CORE_EDGE + BAND_END) * 0.5);
    assert!(r >= 250, "band must be fully red: r={r}");
    assert!(g <= 5 && b <= 5, "band must not be whitened: g={g} b={b}");
}

#[test]
fn test_fade_reaches_background_at_the_edge() {
    let bg = 0x0012_3456;
    let mut c = canvas(bg);
    draw_firefly(&mut c, W, H, CX, CY, R, 0x00FF00, 1.0);
    assert_eq!(c[(CY as usize) * W + (CX + R + 1.0) as usize], bg, "pixel just outside the radius");
    assert_eq!(c[0], bg, "far corner");
    // At 97 % of the radius the halo has almost died out: within a small step of the background.
    let (r, g, b) = at(&c, 0.97);
    assert!(r.abs_diff(0x12) <= 12 && g.abs_diff(0x34) <= 12 && b.abs_diff(0x56) <= 12,
        "edge must blend into background, got ({r},{g},{b})");
}

#[test]
fn test_readable_on_white_background() {
    // On white the core is invisible by definition, but the band MUST take on
    // colour: the picker runs over arbitrary pages, an additive variant would vanish.
    let mut c = canvas(0x00FF_FFFF);
    draw_firefly(&mut c, W, H, CX, CY, R, 0x0000FF, 1.0);
    let (r, g, b) = at(&c, (CORE_EDGE + BAND_END) * 0.5);
    assert_eq!(b, 255);
    assert!(r <= 5 && g <= 5, "band must be pure blue over white: r={r} g={g}");
    let (r, g, b) = at(&c, 0.0);
    assert!(r >= 250 && g >= 250 && b >= 250, "core stays white on white");
}

#[test]
fn test_intensity_scales_everything() {
    let mut full = canvas(0);
    let mut half = canvas(0);
    draw_firefly(&mut full, W, H, CX, CY, R, 0x00FF00, 1.0);
    draw_firefly(&mut half, W, H, CX, CY, R, 0x00FF00, 0.5);
    let probe = (CORE_EDGE + BAND_END) * 0.5;
    let (_, g_full, _) = at(&full, probe);
    let (_, g_half, _) = at(&half, probe);
    assert!(g_half < g_full, "lower intensity → dimmer ({g_half} < {g_full})");
    assert!(g_half > 0, "but still visible");
}

#[test]
fn test_clips_at_buffer_edges_without_panic() {
    let mut c = canvas(0);
    draw_firefly(&mut c, W, H, -3.0, 2.0, 20.0, 0xFFFFFF, 1.0);
    draw_firefly(&mut c, W, H, 130.0, 130.0, 20.0, 0xFFFFFF, 1.0);
    draw_firefly(&mut c, W, H, CX, CY, 0.2, 0xFFFFFF, 1.0); // below min radius → no-op
    assert!(c[2 * W] > 0, "left edge got light");
    assert!(c[(H - 1) * W + (W - 1)] > 0, "bottom-right corner got light");
}
