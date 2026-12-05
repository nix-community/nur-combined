/// Template engine for color formats.
///
/// Supported tokens:
///   {R}, {G}, {B}       — hex uppercase (FF, 80, 30)
///   {r}, {g}, {b}       — hex lowercase (ff, 80, 30)
///   {rd}, {gd}, {bd}    — decimal (255, 128, 48)
///   {rf}, {gf}, {bf}    — float 0.0-1.0 (configurable precision)
///   {long}              — Windows COLORREF: r + 256*g + 65536*b
///   {h}                 — Hue (0-360)
///   {s}                 — Saturation % (0-100)
///   {l}                 — Lightness % (0-100, HSL)
///   {v}                 — Value % (0-100, HSV)
///   {c},{m},{y},{k}     — CMYK % (0-100)
///   {sv}                — Saturation % (HSV), explicit — no {v} context needed
///   {ol} {olp}          — OKLab/OKLCH lightness: 0…1 / 0…100 (add % yourself)
///   {oa} {ob}           — OKLab a, b
///   {oc} {oh} {ohn}     — OKLCH chroma, hue 0…360 (grey → 0), hue (grey → "none")
///
/// All other characters pass through as-is.
/// Generates a zero-padded string for values up to 999.
/// Injects control codes:
///   \x01 — renderer directive: dim on
///   \x02 — renderer directive: dim off
/// Example: 5 → "\x0100\x025", 42 → "\x010\x0242".
/// Avoids per-frame allocations and regex parsing.
fn format_padded(val: u16) -> String {
    if val < 10 {
        format!("\x0100\x02{}", val)
    } else if val < 100 {
        format!("\x010\x02{}", val)
    } else {
        format!("\x02{}", val) // already 3 digits, dim off only
    }
}

/// Same as format_padded but for the Long format (up to 8 digits).
fn format_padded_long(val: u32) -> String {
    const ZEROS: &str = "00000000";
    let s = val.to_string();
    let pad_len = 8usize.saturating_sub(s.len());
    if pad_len > 0 {
        format!("\x01{}\x02{}", &ZEROS[..pad_len], s)
    } else {
        format!("\x02{}", s)
    }
}

pub struct Color {
    pub r: u8,
    pub g: u8,
    pub b: u8,
}

/// Chroma below which a colour counts as grey and the OKLCH hue is undefined.
/// A constant, not a config key: nobody would tune it meaningfully.
pub const OKLCH_ACHROMATIC_CHROMA: f64 = 0.002;

/// Fractional-token precision when rendering a template.
/// `float` — for `{rf}{gf}{bf}`: the global `templates.float_precision` or a
/// per-format override. `oklab` — for OKLab/OKLCH tokens: `None` = the token's
/// own default (`L` 3 decimals, `L%` 1, `a`/`b`/`C` 3, `h` 1), `Some` = a
/// per-format override from `[templates.meta]`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Precision {
    pub float: usize,
    pub oklab: Option<usize>,
}

impl Precision {
    pub fn float_only(float: usize) -> Self {
        Self { float, oklab: None }
    }
}

impl Color {
    pub fn new(r: u8, g: u8, b: u8) -> Self {
        Self { r, g, b }
    }

    pub fn to_hsl(&self) -> (u16, u8, u8) {
        let r = self.r as f32 / 255.0;
        let g = self.g as f32 / 255.0;
        let b = self.b as f32 / 255.0;

        let max = r.max(g).max(b);
        let min = r.min(g).min(b);
        let delta = max - min;

        let l = (max + min) / 2.0;

        let s = if delta == 0.0 {
            0.0
        } else {
            (delta / (1.0 - (2.0 * l - 1.0).abs())).clamp(0.0, 1.0)
        };

        let mut h = if delta == 0.0 {
            0.0
        } else if max == r {
            ((g - b) / delta) % 6.0
        } else if max == g {
            (b - r) / delta + 2.0
        } else {
            (r - g) / delta + 4.0
        };

        h *= 60.0;
        if h < 0.0 {
            h += 360.0;
        }

        (
            h.round() as u16,
            (s * 100.0).round() as u8,
            (l * 100.0).round() as u8,
        )
    }

    pub fn to_hsv(&self) -> (u16, u8, u8) {
        let r = self.r as f32 / 255.0;
        let g = self.g as f32 / 255.0;
        let b = self.b as f32 / 255.0;

        let max = r.max(g).max(b);
        let min = r.min(g).min(b);
        let delta = max - min;

        let v = max;

        let s = if max == 0.0 { 0.0 } else { delta / max };

        let mut h = if delta == 0.0 {
            0.0
        } else if max == r {
            ((g - b) / delta) % 6.0
        } else if max == g {
            (b - r) / delta + 2.0
        } else {
            (r - g) / delta + 4.0
        };

        h *= 60.0;
        if h < 0.0 {
            h += 360.0;
        }

        (
            h.round() as u16,
            (s * 100.0).round() as u8,
            (v * 100.0).round() as u8,
        )
    }

    /// OKLab (Björn Ottosson, 2020): sRGB → linear light → LMS → ∛ → Lab.
    /// All f64, the published matrices, no dependencies. `L` ∈ 0…1,
    /// `a`, `b` ≈ −0.4…0.4. No inverse on purpose: the picker goes one way,
    /// and OKLab → sRGB would need gamut mapping.
    pub fn to_oklab(&self) -> (f64, f64, f64) {
        // sRGB gamma → linear light: mandatory, without it white and black agree
        // and everything in between drifts.
        fn linear(c: u8) -> f64 {
            let c = c as f64 / 255.0;
            if c <= 0.04045 { c / 12.92 } else { ((c + 0.055) / 1.055).powf(2.4) }
        }
        let (r, g, b) = (linear(self.r), linear(self.g), linear(self.b));

        let l = (0.412_221_470_8 * r + 0.536_332_536_3 * g + 0.051_445_992_9 * b).cbrt();
        let m = (0.211_903_498_2 * r + 0.680_699_545_1 * g + 0.107_396_956_6 * b).cbrt();
        let s = (0.088_302_461_9 * r + 0.281_718_837_6 * g + 0.629_978_700_5 * b).cbrt();

        (
            0.210_454_255_3 * l + 0.793_617_785_0 * m - 0.004_072_046_8 * s,
            1.977_998_495_1 * l - 2.428_592_205_0 * m + 0.450_593_709_9 * s,
            0.025_904_037_1 * l + 0.782_771_766_2 * m - 0.808_675_766_0 * s,
        )
    }

    /// OKLCH: `L` as in OKLab, `C = √(a²+b²)`, `h` in degrees 0…360.
    /// An achromatic colour has no defined hue — `atan2` returns noise; below
    /// `OKLCH_ACHROMATIC_CHROMA` we return `h = 0` with `C` as is, and the
    /// `{ohn}` token prints `none`. Threshold: 8-bit greys give C around
    /// 1e-4…1e-3, the dullest real colours sit clearly above.
    pub fn to_oklch(&self) -> (f64, f64, f64) {
        let (l, a, b) = self.to_oklab();
        let c = (a * a + b * b).sqrt();
        if c < OKLCH_ACHROMATIC_CHROMA {
            return (l, c, 0.0);
        }
        let h = b.atan2(a).to_degrees();
        (l, c, if h < 0.0 { h + 360.0 } else { h })
    }

    pub fn to_cmyk(&self) -> (u8, u8, u8, u8) {
        let r = self.r as f32 / 255.0;
        let g = self.g as f32 / 255.0;
        let b = self.b as f32 / 255.0;

        let k = 1.0 - r.max(g).max(b);
        if k == 1.0 {
            return (0, 0, 0, 100);
        }

        let c = (1.0 - r - k) / (1.0 - k);
        let m = (1.0 - g - k) / (1.0 - k);
        let y = (1.0 - b - k) / (1.0 - k);

        (
            (c * 100.0).round() as u8,
            (m * 100.0).round() as u8,
            (y * 100.0).round() as u8,
            (k * 100.0).round() as u8,
        )
    }

    /// Full template engine. Replaces tokens {R}, {r}, {rd}, {rf}, {long}, {h}, etc.
    /// `precision` — decimal places for {rf},{gf},{bf}.
    /// Contextual logic for {s}:
    ///   Template contains {v} → HSV mode → {s} = HSV saturation
    ///   Otherwise             → HSL mode → {s} = HSL saturation
    pub fn format(&self, template: &str, precision: usize) -> String {
        Template::compile(template).render(self, precision)
    }
}

/// Prints a fractional number with the given number of decimals.
fn fixed(out: &mut String, v: f64, decimals: usize) {
    use std::fmt::Write;
    let _ = write!(out, "{v:.decimals$}");
}

/// A constant-width fraction for the magnifier: the integer part is padded
/// with leading zeros to `int_digits`, and with `slot > 0` further with dimmed
/// spaces to the slot width. Zeros and spaces sit between \x01 and \x02 — the
/// renderer dims them (`dim_zeros`), as for `{rd_pad}`. Negatives never come here.
fn fixed_padded(out: &mut String, v: f64, int_digits: usize, decimals: usize, slot: usize) {
    let s = format!("{:.decimals$}", v.max(0.0));
    let int_len = s.find('.').unwrap_or(s.len());
    let zeros = int_digits.saturating_sub(int_len);
    let spaces = slot.saturating_sub(zeros + s.len());
    out.push('\x01');
    for _ in 0..spaces { out.push(' '); }
    for _ in 0..zeros { out.push('0'); }
    out.push('\x02');
    out.push_str(&s);
}

/// A constant-width signed number: negatives get a real "-", positives a
/// dimmed "+" of the same width. A value that rounds to zero counts as
/// positive — "-0.000" never shows in the magnifier.
fn signed_padded(out: &mut String, v: f64, decimals: usize) {
    let s = format!("{:.decimals$}", v.abs());
    let is_zero = s.chars().all(|c| c == '0' || c == '.');
    if v < 0.0 && !is_zero {
        out.push('-');
    } else {
        out.push_str("\x01+\x02");
    }
    out.push_str(&s);
}

/// One template token. Names are exactly what the user writes in braces.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Token {
    RHex, GHex, BHex,          // {R} {G} {B}
    RHexLo, GHexLo, BHexLo,    // {r} {g} {b}
    RFloat, GFloat, BFloat,    // {rf} {gf} {bf}
    RDec, GDec, BDec,          // {rd} {gd} {bd}
    RDecPad, GDecPad, BDecPad, // {rd_pad} …
    Long, LongPad,             // {long} {long_pad}
    H, S, L, V,                // {h} {s} {l} {v}
    HPad, SPad, LPad, VPad,
    Sv,                        // {sv} — HSV saturation, explicit (no {v} context needed)
    C, M, Y, K,                // {c} {m} {y} {k}
    CPad, MPad, YPad, KPad,
    OkL, OkLPercent,           // {ol} 0…1, {olp} 0…100 (the % sign stays in the template)
    OkA, OkB,                  // {oa} {ob} — OKLab
    OkC, OkH, OkHNone,         // {oc} chroma, {oh} hue (grey → 0), {ohn} hue (grey → "none")
    // Constant-width display variants for the magnifier (dim padding, like
    // {rd_pad}): {olp_pad} {oh_pad} — leading zeros to three digits; {ohn_pad} —
    // number or "none" in one slot width; {oa_pad} {ob_pad} — a dimmed "+" on
    // positives against a real "−". {ol} and {oc} are always "0.ddd" — no padding needed.
    OkLPercentPad, OkHPad, OkHNonePad, OkAPad, OkBPad,
}

impl Token {
    fn parse(name: &str) -> Option<Self> {
        use Token::*;
        Some(match name {
            "R" => RHex, "G" => GHex, "B" => BHex,
            "r" => RHexLo, "g" => GHexLo, "b" => BHexLo,
            "rf" => RFloat, "gf" => GFloat, "bf" => BFloat,
            "rd" => RDec, "gd" => GDec, "bd" => BDec,
            "rd_pad" => RDecPad, "gd_pad" => GDecPad, "bd_pad" => BDecPad,
            "long" => Long, "long_pad" => LongPad,
            "h" => H, "s" => S, "l" => L, "v" => V,
            "h_pad" => HPad, "s_pad" => SPad, "l_pad" => LPad, "v_pad" => VPad,
            "sv" => Sv,
            "c" => C, "m" => M, "y" => Y, "k" => K,
            "c_pad" => CPad, "m_pad" => MPad, "y_pad" => YPad, "k_pad" => KPad,
            "ol" => OkL, "olp" => OkLPercent, "oa" => OkA, "ob" => OkB,
            "oc" => OkC, "oh" => OkH, "ohn" => OkHNone,
            "olp_pad" => OkLPercentPad, "oh_pad" => OkHPad, "ohn_pad" => OkHNonePad,
            "oa_pad" => OkAPad, "ob_pad" => OkBPad,
            _ => return None,
        })
    }
}

/// A compiled template segment: literal text as-is, or a token.
#[derive(Debug, Clone, PartialEq)]
enum Segment {
    Literal(String),
    Token(Token),
}

/// A compiled template: parsed once, rendered as often as needed.
///
/// Why: the magnifier rebuilds the colour text on every movement tick. The old
/// implementation ran the string through ~40 `String::replace` calls, each
/// allocating, and computed HSL, HSV and CMYK whether or not the template used
/// them. Here parsing happens when the template changes (format switch, config
/// hot-reload); a tick is one string assembly from ready pieces plus only the
/// conversions actually needed.
///
/// `Color::format` semantics are preserved: an unknown `{foo}` passes through
/// verbatim, `{s}` means HSV saturation when the template contains `{v}`, else HSL.
#[derive(Debug, Clone, PartialEq)]
pub struct Template {
    segments: Vec<Segment>,
    needs_hsl: bool,
    needs_hsv: bool,
    needs_cmyk: bool,
    needs_oklab: bool,
    /// `{v}` is present → `{s}` takes HSV saturation (engine contract).
    /// `{sv}` is the explicit token without that context.
    hsv_mode: bool,
}

impl Template {
    pub fn compile(template: &str) -> Self {
        let mut segments = Vec::new();
        let mut literal = String::new();
        let mut rest = template;
        while let Some(open) = rest.find('{') {
            let (before, from_brace) = rest.split_at(open);
            literal.push_str(before);
            match from_brace[1..].find('}').and_then(|close| {
                let name = &from_brace[1..1 + close];
                Token::parse(name).map(|t| (t, close))
            }) {
                Some((token, close)) => {
                    if !literal.is_empty() {
                        segments.push(Segment::Literal(std::mem::take(&mut literal)));
                    }
                    segments.push(Segment::Token(token));
                    rest = &from_brace[close + 2..];
                }
                None => {
                    // Not a token — the brace stays in the text, parsing continues past it.
                    literal.push('{');
                    rest = &from_brace[1..];
                }
            }
        }
        literal.push_str(rest);
        if !literal.is_empty() {
            segments.push(Segment::Literal(literal));
        }

        use Token::*;
        let has = |pred: fn(Token) -> bool| segments.iter().any(|s| matches!(s, Segment::Token(t) if pred(*t)));
        let hsv_mode = has(|t| t == V);
        Self {
            needs_hsl: has(|t| matches!(t, H | S | L | HPad | SPad | LPad)),
            needs_hsv: hsv_mode || has(|t| matches!(t, VPad | Sv)),
            needs_cmyk: has(|t| matches!(t, C | M | Y | K | CPad | MPad | YPad | KPad)),
            needs_oklab: has(|t| matches!(t, OkL | OkLPercent | OkA | OkB | OkC | OkH | OkHNone
                                           | OkLPercentPad | OkHPad | OkHNonePad | OkAPad | OkBPad)),
            segments,
            hsv_mode,
        }
    }

    /// The widest visible line this template can render at the given precision —
    /// statically, from the tokens, without rendering. The magnifier uses it to
    /// pick the font scale ONCE per template instead of every tick from the actual
    /// text: `{oh}` and `{olp}` vary in width from colour to colour (`29.2` vs
    /// `255.6`, `none` vs a number) and the scale would dance along. Padding
    /// control bytes are not counted; a `\n` literal (post display transform)
    /// splits lines.
    pub fn max_line_chars(&self, precision: Precision) -> usize {
        use Token::*;
        let frac = |p: usize| if p == 0 { 0 } else { 1 + p }; // ".ddd" or nothing
        let okp = |default: usize| precision.oklab.unwrap_or(default);
        let width = |t: Token| -> usize {
            match t {
                RHex | GHex | BHex | RHexLo | GHexLo | BHexLo => 2,
                RFloat | GFloat | BFloat => 1 + frac(precision.float),
                RDec | GDec | BDec | RDecPad | GDecPad | BDecPad => 3,
                Long | LongPad => 8,
                H | S | L | V | HPad | SPad | LPad | VPad | Sv => 3,
                C | M | Y | K | CPad | MPad | YPad | KPad => 3,
                OkL => 1 + frac(okp(3)),
                OkLPercent | OkLPercentPad => 3 + frac(okp(1)),
                OkA | OkB | OkAPad | OkBPad => 2 + frac(okp(3)),
                OkC => 1 + frac(okp(3)),
                OkH | OkHPad => 3 + frac(okp(1)),
                OkHNone | OkHNonePad => (3 + frac(okp(1))).max("none".len()),
            }
        };
        let mut longest = 0usize;
        let mut current = 0usize;
        for seg in &self.segments {
            match seg {
                Segment::Token(t) => current += width(*t),
                Segment::Literal(s) => {
                    let mut parts = s.split('\n');
                    current += parts.next().map_or(0, |p| p.chars().filter(|c| !c.is_control()).count());
                    for part in parts {
                        longest = longest.max(current);
                        current = part.chars().filter(|c| !c.is_control()).count();
                    }
                }
            }
        }
        longest.max(current)
    }

    /// Render with the global float-token precision; OKLab tokens use their own defaults.
    pub fn render(&self, color: &Color, precision: usize) -> String {
        self.render_with(color, Precision::float_only(precision))
    }

    pub fn render_with(&self, color: &Color, precision: Precision) -> String {
        use std::fmt::Write;
        use Token::*;

        let (hue, sat_hsl, light) = if self.needs_hsl || (self.needs_hsv && !self.hsv_mode) {
            color.to_hsl()
        } else {
            (0, 0, 0)
        };
        let (hue_hsv, sat_hsv, val) = if self.needs_hsv { color.to_hsv() } else { (0, 0, 0) };
        let hue = if self.needs_hsl { hue } else { hue_hsv };
        let sat = if self.hsv_mode { sat_hsv } else { sat_hsl };
        let (c, m, y, k) = if self.needs_cmyk { color.to_cmyk() } else { (0, 0, 0, 0) };
        let long_val = color.r as u32 + 256 * color.g as u32 + 65536 * color.b as u32;

        // OKLab and OKLCH share the first three steps; computed once per render.
        let (ok_l, ok_a, ok_b, ok_c, ok_h, achromatic) = if self.needs_oklab {
            let (l, a, b) = color.to_oklab();
            let (_, c, h) = color.to_oklch();
            (l, a, b, c, h, c < OKLCH_ACHROMATIC_CHROMA)
        } else {
            (0.0, 0.0, 0.0, 0.0, 0.0, true)
        };
        // Per-token precision defaults; `Some` from meta overrides them all at once.
        let okp = |default: usize| precision.oklab.unwrap_or(default);
        let precision = precision.float;

        let mut out = String::with_capacity(32);
        for seg in &self.segments {
            match seg {
                Segment::Literal(s) => out.push_str(s),
                Segment::Token(t) => {
                    // Writing into a String cannot fail — `let _` is more honest than unwrap.
                    let _ = match t {
                        RHex => write!(out, "{:02X}", color.r),
                        GHex => write!(out, "{:02X}", color.g),
                        BHex => write!(out, "{:02X}", color.b),
                        RHexLo => write!(out, "{:02x}", color.r),
                        GHexLo => write!(out, "{:02x}", color.g),
                        BHexLo => write!(out, "{:02x}", color.b),
                        RFloat => write!(out, "{:.prec$}", color.r as f64 / 255.0, prec = precision),
                        GFloat => write!(out, "{:.prec$}", color.g as f64 / 255.0, prec = precision),
                        BFloat => write!(out, "{:.prec$}", color.b as f64 / 255.0, prec = precision),
                        RDec => write!(out, "{}", color.r),
                        GDec => write!(out, "{}", color.g),
                        BDec => write!(out, "{}", color.b),
                        RDecPad => write!(out, "{}", format_padded(color.r as u16)),
                        GDecPad => write!(out, "{}", format_padded(color.g as u16)),
                        BDecPad => write!(out, "{}", format_padded(color.b as u16)),
                        Long => write!(out, "{long_val}"),
                        LongPad => write!(out, "{}", format_padded_long(long_val)),
                        H => write!(out, "{hue}"),
                        S => write!(out, "{sat}"),
                        L => write!(out, "{light}"),
                        V => write!(out, "{val}"),
                        HPad => write!(out, "{}", format_padded(hue)),
                        SPad => write!(out, "{}", format_padded(sat as u16)),
                        LPad => write!(out, "{}", format_padded(light as u16)),
                        VPad => write!(out, "{}", format_padded(val as u16)),
                        Sv => write!(out, "{sat_hsv}"),
                        OkL => { fixed(&mut out, ok_l, okp(3)); Ok(()) }
                        OkLPercent => { fixed(&mut out, ok_l * 100.0, okp(1)); Ok(()) }
                        OkA => { fixed(&mut out, ok_a, okp(3)); Ok(()) }
                        OkB => { fixed(&mut out, ok_b, okp(3)); Ok(()) }
                        OkC => { fixed(&mut out, ok_c, okp(3)); Ok(()) }
                        OkH => { fixed(&mut out, ok_h, okp(1)); Ok(()) }
                        OkHNone => {
                            if achromatic { out.push_str("none"); } else { fixed(&mut out, ok_h, okp(1)); }
                            Ok(())
                        }
                        OkLPercentPad => { fixed_padded(&mut out, ok_l * 100.0, 3, okp(1), 0); Ok(()) }
                        OkHPad => { fixed_padded(&mut out, ok_h, 3, okp(1), 0); Ok(()) }
                        OkHNonePad => {
                            // One slot width: a zero-padded number or "none", right-aligned
                            // with dimmed spaces.
                            let slot = (3 + if okp(1) == 0 { 0 } else { 1 + okp(1) }).max("none".len());
                            if achromatic {
                                out.push('\x01');
                                for _ in 4..slot { out.push(' '); }
                                out.push_str("\x02none");
                            } else {
                                fixed_padded(&mut out, ok_h, 3, okp(1), slot);
                            }
                            Ok(())
                        }
                        OkAPad => { signed_padded(&mut out, ok_a, okp(3)); Ok(()) }
                        OkBPad => { signed_padded(&mut out, ok_b, okp(3)); Ok(()) }
                        C => write!(out, "{c}"),
                        M => write!(out, "{m}"),
                        Y => write!(out, "{y}"),
                        K => write!(out, "{k}"),
                        CPad => write!(out, "{}", format_padded(c as u16)),
                        MPad => write!(out, "{}", format_padded(m as u16)),
                        YPad => write!(out, "{}", format_padded(y as u16)),
                        KPad => write!(out, "{}", format_padded(k as u16)),
                    };
                }
            }
        }
        out
    }
}

pub fn rgb_to_hex(r: u8, g: u8, b: u8) -> String {
    format!("#{:02X}{:02X}{:02X}", r, g, b)
}

pub fn format_color(template: &str, r: u8, g: u8, b: u8, precision: usize) -> String {
    let color = Color::new(r, g, b);
    color.format(template, precision)
}

/// The same with the full precision (float + OKLab) — for paths that read `[templates.meta]`.
pub fn format_color_with(template: &str, r: u8, g: u8, b: u8, precision: Precision) -> String {
    Template::compile(template).render_with(&Color::new(r, g, b), precision)
}

// Tests live in a sibling file (per the "test mechanics out of logic files"
// protocol). Child module — private items stay reachable via `use super::*`.
#[cfg(test)]
#[path = "formats_tests.rs"]
mod tests;
