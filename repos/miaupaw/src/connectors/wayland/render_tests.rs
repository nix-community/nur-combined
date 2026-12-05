//! Tests for the super-bbox gate: multiples of 0.5 go per-rect, everything else bbox.

use super::*;

#[test]
fn test_half_step_scales_are_seam_safe() {
    // Author's measurement: ×1, ×1.5, ×2 show no seams with a rect mosaic.
    for s in [1.0, 1.5, 2.0, 2.5, 3.0] {
        assert!(!needs_super_bbox(s), "scale {s} must use per-rect damage");
    }
}

#[test]
fn test_genuine_fractional_scales_need_bbox() {
    for s in [1.25, 1.75, 1.2, 1.333_333, 1.6, 2.25] {
        assert!(needs_super_bbox(s), "scale {s} must use the super bbox");
    }
}

#[test]
fn test_float_noise_does_not_flip_the_gate() {
    // The scale arrives from wp_fractional_scale as N/120 → 1.5 may be 1.4999999.
    assert!(!needs_super_bbox(180.0 / 120.0));
    assert!(!needs_super_bbox(1.5 - 1e-9));
    assert!(needs_super_bbox(150.0 / 120.0)); // 1.25
}
