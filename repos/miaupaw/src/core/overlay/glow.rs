//!
//!
//!
//!
//!
//!
//! A firefly — a soft point of light rendered on the CPU.
//!
//! Perception works like this: every coloured star is white inside, and "its"
//! colour lives only in the halo around it. A GPU gets this for free through
//! additive blending in linear colour (see `fs_glow` in vikno). Our buffer is
//! sRGB with no blender, so the same effect is built from two ordinary
//! "over" blends:
//!
//!   1. the pixel is pulled towards the firefly colour by the halo weight `h(r²)`;
//!   2. the result is pulled towards white by the core weight `k(r²)`.
//!
//! Additive blending is deliberately NOT used: the picker lives on top of
//! someone else's screen, and on a white page an additive halo would vanish
//! entirely. Two blends read on any background: a classic star on dark, a
//! coloured ring with a white centre on light.
//!
//! The radial profile has three zones, after the vikno firefly as seen by the
//! author (2026-11-14): a massive white core, then a ring of pure colour with
//! NO transparency, and only then a fade into the background. Exponentials did
//! not fit: their core is a point and the colour never reaches saturation.
//!
//! The `h` and `k` weights live in a 256-entry table over r², built once per
//! process. The hot loop is integer-only: one multiply for the index and six
//! multiplies per pixel.

use std::sync::LazyLock;

/// Number of profile steps over r² ∈ [0, 1).
const LUT_SIZE: usize = 256;

/// Zones over the normalised radius r ∈ [0, 1] (not r²: boundaries read by eye).
///
/// ```text
///   0 ─── CORE_SOLID ─── CORE_EDGE ─── BAND_END ─── 1
///   │  white plateau  │ white→colour │ pure colour │ colour→background
/// ```
/// White core — solid up to this radius.
const CORE_SOLID: f32 = 0.05;
/// Here the core has fully yielded to colour.
const CORE_EDGE: f32 = 0.14;
/// Colour is opaque up to this radius; beyond it fades into the background.
/// Numbers tuned by the author on the blink bench (an HTML stand that mirrors this math) 2026-11-29:
/// compact core, narrow colour band, most of the radius is a soft aura.
const BAND_END: f32 = 0.37;

// The zones must ascend, otherwise smoothstep divides by zero or a negative.
// A compile-time guard — against a typo when carrying numbers over from the bench.
const _: () = assert!(CORE_SOLID < CORE_EDGE && CORE_EDGE <= BAND_END && BAND_END < 1.0);

/// Smooth 0→1 transition over [a, b] (smoothstep). Shared with the shrink window in mod.rs.
pub(crate) fn smoothstep(a: f32, b: f32, x: f32) -> f32 {
    let t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

/// One profile step: halo weight and core weight, 0..=255.
#[derive(Clone, Copy)]
struct Step {
    halo: u16,
    core: u16,
}

/// Profile table, indexed by r² (no sqrt in the hot loop), curves defined over r.
/// Colour stays at 1.0 up to BAND_END and reaches zero exactly at the sprite
/// edge so there is no step; the core is a plateau with a soft descent.
static PROFILE: LazyLock<[Step; LUT_SIZE]> = LazyLock::new(|| {
    let mut lut = [Step { halo: 0, core: 0 }; LUT_SIZE];
    for (i, step) in lut.iter_mut().enumerate() {
        let r = (i as f32 / LUT_SIZE as f32).sqrt();
        let halo = 1.0 - smoothstep(BAND_END, 1.0, r);
        let core = 1.0 - smoothstep(CORE_SOLID, CORE_EDGE, r);
        step.halo = (halo * 255.0).round() as u16;
        step.core = (core * 255.0).round() as u16;
    }
    lut
});

/// Blend one channel: `dst + (src - dst) · w / 255`.
#[inline(always)]
fn lerp_u8(dst: u32, src: u32, w: u16) -> u32 {
    let dst = dst as i32;
    let src = src as i32;
    (dst + ((src - dst) * w as i32) / 255) as u32
}

/// Draws a firefly centred at `(cx, cy)` with `radius` (buffer pixels).
///
/// `color` is the XRGB halo colour. `intensity` ∈ [0, 1] scales both weights:
/// flicker and fade drive it, the table itself never changes. Pixels outside
/// the circle are left alone; buffer bounds are checked once per sprite.
#[allow(clippy::too_many_arguments)]
pub fn draw_firefly(
    canvas: &mut [u32],
    width: usize,
    height: usize,
    cx: f32,
    cy: f32,
    radius: f32,
    color: u32,
    intensity: f32,
) {
    if radius < 0.5 || intensity <= 0.0 {
        return;
    }
    let profile = &*PROFILE;
    let gain = (intensity.clamp(0.0, 1.0) * 256.0) as u32;

    let sr = (color >> 16) & 0xFF;
    let sg = (color >> 8) & 0xFF;
    let sb = color & 0xFF;

    // Normalise r² to a table index with no division in the loop: idx = d² · scale >> 16.
    let r2_max = radius * radius;
    let scale = ((LUT_SIZE as f32) * 65536.0 / r2_max) as u64;

    let x0 = (cx - radius).floor().max(0.0) as usize;
    let y0 = (cy - radius).floor().max(0.0) as usize;
    let x1 = ((cx + radius).ceil().max(0.0) as usize).min(width);
    let y1 = ((cy + radius).ceil().max(0.0) as usize).min(height);
    if x0 >= x1 || y0 >= y1 {
        return;
    }

    for y in y0..y1 {
        let dy = y as f32 + 0.5 - cy;
        let dy2 = dy * dy;
        let row = &mut canvas[y * width..(y + 1) * width];
        for (x, px) in row.iter_mut().enumerate().take(x1).skip(x0) {
            let dx = x as f32 + 0.5 - cx;
            let d2 = dx * dx + dy2;
            if d2 >= r2_max {
                continue;
            }
            // d2 < r2_max guarantees idx < LUT_SIZE; min guards against rounding.
            let idx = (((d2 as u64) * scale) >> 16) as usize;
            let step = profile[idx.min(LUT_SIZE - 1)];
            let h = ((step.halo as u32 * gain) >> 8) as u16;
            let k = ((step.core as u32 * gain) >> 8) as u16;
            if h == 0 && k == 0 {
                continue;
            }

            let dst = *px;
            let mut r = (dst >> 16) & 0xFF;
            let mut g = (dst >> 8) & 0xFF;
            let mut b = dst & 0xFF;

            r = lerp_u8(r, sr, h);
            g = lerp_u8(g, sg, h);
            b = lerp_u8(b, sb, h);
            r = lerp_u8(r, 255, k);
            g = lerp_u8(g, 255, k);
            b = lerp_u8(b, 255, k);

            *px = (dst & 0xFF00_0000) | (r << 16) | (g << 8) | b;
        }
    }
}

// Tests live in a sibling file (per the "test mechanics out of logic files" protocol).
#[cfg(test)]
#[path = "glow_tests.rs"]
mod tests;
