//! Tests for the template engine and color conversions (`formats.rs`).

use super::*;

#[test]
fn test_format_padded() {
    assert_eq!(format_padded(5), "\x0100\x025");
    assert_eq!(format_padded(42), "\x010\x0242");
    assert_eq!(format_padded(255), "\x02255");
}

#[test]
fn test_hsl_conversion() {
    let white = Color::new(255, 255, 255);
    assert_eq!(white.to_hsl(), (0, 0, 100));

    let black = Color::new(0, 0, 0);
    assert_eq!(black.to_hsl(), (0, 0, 0));

    let red = Color::new(255, 0, 0);
    assert_eq!(red.to_hsl(), (0, 100, 50));
}

#[test]
fn test_hsv_conversion() {
    let red = Color::new(255, 0, 0);
    assert_eq!(red.to_hsv(), (0, 100, 100));
}

#[test]
fn test_cmyk_conversion() {
    let cyan = Color::new(0, 255, 255);
    assert_eq!(cyan.to_cmyk(), (100, 0, 0, 0));

    let black = Color::new(0, 0, 0);
    assert_eq!(black.to_cmyk(), (0, 0, 0, 100));
}

#[test]
fn test_template_formatting() {
    let color = Color::new(255, 128, 64);

    // Hex
    assert_eq!(color.format("#{R}{G}{B}", 2), "#FF8040");
    assert_eq!(color.format("#{r}{g}{b}", 2), "#ff8040");

    // Decimal
    assert_eq!(color.format("rgb({rd}, {gd}, {bd})", 2), "rgb(255, 128, 64)");

    // Padded (visual magic)
    assert_eq!(color.format("{rd_pad}", 2), "\x02255");
    assert_eq!(color.format("{bd_pad}", 2), "\x010\x0264");

    // Float
    assert_eq!(color.format("{rf}", 1), "1.0");
    assert_eq!(color.format("{rf}", 2), "1.00");
}

/// Reference: the former `replace` chain, verbatim. The compiled template must
/// produce byte-identical output — the backwards-compatibility contract for user configs.
fn legacy_format(color: &Color, template: &str, precision: usize) -> String {
    let (hue, sat, light) = color.to_hsl();
    let (_, sat_hsv, val) = color.to_hsv();
    let (c, m, y, k) = color.to_cmyk();
    let effective_sat = if template.contains("{v}") { sat_hsv } else { sat };
    let rf = color.r as f64 / 255.0;
    let gf = color.g as f64 / 255.0;
    let bf = color.b as f64 / 255.0;
    let long_val = color.r as u32 + 256 * color.g as u32 + 65536 * color.b as u32;
    template
        .replace("{R}", &format!("{:02X}", color.r)).replace("{G}", &format!("{:02X}", color.g)).replace("{B}", &format!("{:02X}", color.b))
        .replace("{r}", &format!("{:02x}", color.r)).replace("{g}", &format!("{:02x}", color.g)).replace("{b}", &format!("{:02x}", color.b))
        .replace("{rf}", &format!("{:.prec$}", rf, prec = precision)).replace("{gf}", &format!("{:.prec$}", gf, prec = precision)).replace("{bf}", &format!("{:.prec$}", bf, prec = precision))
        .replace("{rd}", &color.r.to_string()).replace("{gd}", &color.g.to_string()).replace("{bd}", &color.b.to_string())
        .replace("{rd_pad}", &format_padded(color.r as u16)).replace("{gd_pad}", &format_padded(color.g as u16)).replace("{bd_pad}", &format_padded(color.b as u16))
        .replace("{long}", &long_val.to_string()).replace("{long_pad}", &format_padded_long(long_val))
        .replace("{h}", &hue.to_string()).replace("{s}", &effective_sat.to_string()).replace("{l}", &light.to_string()).replace("{v}", &val.to_string())
        .replace("{h_pad}", &format_padded(hue)).replace("{s_pad}", &format_padded(effective_sat as u16)).replace("{l_pad}", &format_padded(light as u16)).replace("{v_pad}", &format_padded(val as u16))
        .replace("{c}", &c.to_string()).replace("{m}", &m.to_string()).replace("{y}", &y.to_string()).replace("{k}", &k.to_string())
        .replace("{c_pad}", &format_padded(c as u16)).replace("{m_pad}", &format_padded(m as u16)).replace("{y_pad}", &format_padded(y as u16)).replace("{k_pad}", &format_padded(k as u16))
}

#[test]
fn test_compiled_template_matches_legacy_chain() {
    // All default templates + display variants + exotica: unknown tokens, stray
    // braces, {s} in HSL and HSV context, empty template.
    let templates = [
        "#{R}{G}{B}", "0x{R}{G}{B}", "{rd}, {gd}, {bd}", "{rf}, {gf}, {bf}",
        "hsl({h}, {s}%, {l}%)", "hsv({h}, {s}%, {v}%)", "cmyk({c}%, {m}%, {y}%, {k}%)",
        "$00{B}{G}{R}", "&H00{B}{G}{R}&", "{long}",
        "{rd_pad}\n{gd_pad}\n{bd_pad}", "{h_pad}, {s_pad}%, {l_pad}%", "{h_pad}, {s_pad}%, {v_pad}%",
        "{c_pad}% {m_pad}% {y_pad}% {k_pad}%", "{long_pad}",
        "{foo} {R} {bar", "}{R}{", "{{R}}", "", "{s} alone", "{s} with {v}", "{rf}{R}{rd}{r}",
        "no tokens at all", "{r}{rd}{rf}{R}", "{ R }", "{R}{R}{R}",
    ];
    let colors = [
        Color::new(255, 128, 64), Color::new(0, 0, 0), Color::new(255, 255, 255),
        Color::new(7, 200, 3), Color::new(0, 255, 255), Color::new(128, 0, 255),
    ];
    for t in templates {
        let compiled = Template::compile(t);
        for c in &colors {
            for prec in [0, 2, 20] {
                assert_eq!(compiled.render(c, prec), legacy_format(c, t, prec), "template {t:?} colour ({},{},{}) prec {prec}", c.r, c.g, c.b);
            }
        }
    }
}

// ─── OKLab / OKLCH ──────────────────────────────────────────────────────────

/// Reference values from the spec: Ottosson / CSS Color 4 (rounded to 3 decimals).
fn near(a: f64, b: f64, eps: f64) -> bool { (a - b).abs() <= eps }

#[test]
fn test_oklch_reference_colours() {
    let (l, c, h) = Color::new(255, 0, 0).to_oklch();
    assert!(near(l, 0.628, 0.001) && near(c, 0.258, 0.001) && near(h, 29.23, 0.05), "red: {l} {c} {h}");
    let (l, c, h) = Color::new(0, 255, 0).to_oklch();
    assert!(near(l, 0.866, 0.001) && near(c, 0.295, 0.001) && near(h, 142.5, 0.05), "green: {l} {c} {h}");
    let (l, c, h) = Color::new(0, 0, 255).to_oklch();
    assert!(near(l, 0.452, 0.001) && near(c, 0.313, 0.001) && near(h, 264.05, 0.05), "blue: {l} {c} {h}");
}

#[test]
fn test_oklab_grey_axis() {
    // White: L = 1, a = b = 0; black: zeros; grey — chroma under the threshold, hue 0.
    let (l, a, b) = Color::new(255, 255, 255).to_oklab();
    assert!(near(l, 1.0, 1e-6) && near(a, 0.0, 1e-6) && near(b, 0.0, 1e-6), "white: {l} {a} {b}");
    let (l, a, b) = Color::new(0, 0, 0).to_oklab();
    assert!(near(l, 0.0, 1e-9) && near(a, 0.0, 1e-9) && near(b, 0.0, 1e-9));
    for v in [1u8, 17, 128, 200, 254] {
        let (_, c, h) = Color::new(v, v, v).to_oklch();
        assert!(c < OKLCH_ACHROMATIC_CHROMA, "grey {v} chroma {c}");
        assert_eq!(h, 0.0, "grey hue must be pinned to 0");
    }
    // The dullest "coloured" pixel is already above the threshold — it does not swallow colour.
    let (_, c, _) = Color::new(128, 128, 130).to_oklch();
    assert!(c > OKLCH_ACHROMATIC_CHROMA, "faint tint chroma {c}");
}

#[test]
fn test_oklch_tokens_render_css_and_handle_none() {
    let red = Color::new(255, 0, 0);
    assert_eq!(red.format("oklch({olp}% {oc} {ohn})", 20), "oklch(62.8% 0.258 29.2)");
    assert_eq!(red.format("oklab({olp}% {oa} {ob})", 20), "oklab(62.8% 0.225 0.126)");
    assert_eq!(red.format("{ol}", 20), "0.628", "L as 0…1 with 3 decimals");
    let grey = Color::new(128, 128, 128);
    assert_eq!(grey.format("{ohn}", 20), "none");
    assert_eq!(grey.format("{oh}", 20), "0.0", "numeric hue of a grey is pinned to 0");
}

#[test]
fn test_precision_meta_overrides_oklab_defaults_but_float_precision_does_not() {
    let red = Color::new(255, 0, 0);
    let t = Template::compile("{olp} {oc} {rf}");
    // The global float_precision touches only {rf}; OKLab tokens keep their defaults.
    assert_eq!(t.render(&red, 4), "62.8 0.258 1.0000");
    // A per-format override from meta applies to everything fractional at once.
    assert_eq!(t.render_with(&red, Precision { float: 4, oklab: Some(2) }), "62.80 0.26 1.0000");
}

#[test]
fn test_sv_token_is_explicit_hsv_saturation() {
    // {s} without {v} is HSL; {sv} is HSV always. They differ for (255,128,128).
    let c = Color::new(255, 128, 128);
    let (_, s_hsl, _) = c.to_hsl();
    let (_, s_hsv, _) = c.to_hsv();
    assert_ne!(s_hsl, s_hsv);
    assert_eq!(c.format("{s}", 2), s_hsl.to_string());
    assert_eq!(c.format("{sv}", 2), s_hsv.to_string());
    assert_eq!(c.format("{s}{v}", 2), format!("{s_hsv}{}", c.to_hsv().2), "legacy context rule intact");
}

#[test]
fn test_display_oklch_oklab_have_constant_visible_width() {
    // In the magnifier the width never changes between colours: zeros, spaces
    // and "+" between \x01/\x02 hold the slot; "none" is right-aligned; no "-0.000".
    let visible = |s: &str| s.chars().filter(|c| !c.is_control()).count();
    let strip = |s: &str| s.chars().filter(|c| !c.is_control()).collect::<String>();
    let p = Precision::float_only(20);
    let colors = [Color::new(255, 0, 0), Color::new(0, 0, 255), Color::new(128, 128, 128),
                  Color::new(255, 255, 255), Color::new(0, 0, 0), Color::new(9, 9, 10), Color::new(250, 250, 250)];
    for tpl in ["{olp}% {oc} {ohn}", "{olp}% {oa} {ob}", "{oh}"] {
        let t = Template::compile(&crate::core::config::transform_template_for_display(tpl));
        let widths: Vec<usize> = colors.iter().map(|c| visible(&t.render_with(c, p))).collect();
        assert!(widths.iter().all(|w| *w == widths[0]), "{tpl:?}: widths {widths:?}");
        assert_eq!(widths[0], t.max_line_chars(p), "{tpl:?}: display width equals the static bound");
    }
    let oklch = Template::compile(&crate::core::config::transform_template_for_display("{olp}% {oc} {ohn}"));
    assert_eq!(strip(&oklch.render_with(&Color::new(255, 0, 0), p)), "062.8% 0.258 029.2");
    assert_eq!(strip(&oklch.render_with(&Color::new(128, 128, 128), p)), "060.0% 0.000  none");
    assert_eq!(oklch.render_with(&Color::new(255, 0, 0), p).matches('\x01').count(), 2, "two dimmed runs: L zero and hue zero");

    let oklab = Template::compile(&crate::core::config::transform_template_for_display("{oa} {ob}"));
    assert_eq!(strip(&oklab.render_with(&Color::new(255, 0, 0), p)), "+0.225 +0.126");
    assert_eq!(oklab.render_with(&Color::new(255, 0, 0), p), "\x01+\x020.225 \x01+\x020.126", "plus signs are dimmed");
    assert_eq!(strip(&oklab.render_with(&Color::new(0, 0, 255), p)), "-0.032 -0.312", "real minus, not dimmed");
    assert_eq!(strip(&oklab.render_with(&Color::new(128, 128, 128), p)), "+0.000 +0.000", "no -0.000");
}

#[test]
fn test_max_line_chars_is_the_widest_possible_rendering() {
    // The estimate is static and must be an upper bound for any colour.
    let colors = [Color::new(255, 255, 255), Color::new(0, 0, 0), Color::new(255, 0, 0),
                  Color::new(128, 128, 128), Color::new(7, 200, 3), Color::new(1, 2, 3)];
    let p = Precision::float_only(20);
    for tpl in ["#{R}{G}{B}", "{rd_pad}, {gd_pad}, {bd_pad}", "{rf}{nl}{gf}{nl}{bf}",
                "{olp}% {oc} {ohn}", "{olp}% {oa} {ob}", "{h_pad}, {s_pad}%, {l_pad}%", "{long_pad}"] {
        let display = crate::core::config::transform_template_for_display(tpl);
        let t = Template::compile(&display);
        let bound = t.max_line_chars(p);
        for c in &colors {
            let rendered = t.render_with(c, p);
            let widest = rendered.lines().map(|l| l.chars().filter(|ch| !ch.is_control()).count()).max().unwrap_or(0);
            assert!(widest <= bound, "{tpl:?} for ({},{},{}): {widest} > bound {bound}", c.r, c.g, c.b);
        }
    }
    // And not inflated: html is exactly 7, oklch in CSS form exactly "100.0% 0.123 255.6".
    assert_eq!(Template::compile("#{R}{G}{B}").max_line_chars(p), 7);
    assert_eq!(Template::compile("{olp}% {oc} {ohn}").max_line_chars(p), "100.0% 0.123 255.6".len());
}

#[test]
fn test_compiled_template_computes_only_needed_spaces() {
    // The conversion flags are the per-tick saving; check they are truthful.
    let t = Template::compile("#{R}{G}{B}");
    assert!(!t.needs_hsl && !t.needs_hsv && !t.needs_cmyk);
    let t = Template::compile("{h} {s} {l}");
    assert!(t.needs_hsl && !t.needs_hsv && !t.hsv_mode);
    let t = Template::compile("{h} {s} {v}");
    assert!(t.needs_hsv && t.hsv_mode);
    let t = Template::compile("{c}");
    assert!(t.needs_cmyk && !t.needs_hsl);
}
