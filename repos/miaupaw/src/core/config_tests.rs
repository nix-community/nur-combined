//!
//! Format registry tests (`[templates]`): merge with defaults, `keys`, digit
//! bindings, `selected` fallback, labels and precision from `meta`.
//! Definitions and visibility are separate intents; these tests pin that contract.

use super::*;

/// Parses TOML as a user config and runs it through the same merge as `Config::load`.
fn load_str(toml: &str) -> Config {
    let mut c: Config = toml_edit::de::from_str(toml).expect("test TOML must parse");
    c.templates.merge_defaults();
    c
}

#[test]
fn test_partial_copy_keeps_the_defaults() {
    // Override one hex — the other nine stay, in default order.
    let c = load_str(r#"
        [templates.copy]
        hex = "0X{R}{G}{B}"
    "#);
    assert_eq!(c.templates.template("hex"), Some("0X{R}{G}{B}"));
    assert_eq!(c.templates.template("html"), Some("#{R}{G}{B}"));
    assert_eq!(c.templates.template("delphi"), Some("$00{B}{G}{R}"));
    let keys: Vec<&str> = c.templates.registry_keys().collect();
    assert_eq!(keys[..3], ["html", "hex", "rgb"], "default order preserved");
    assert_eq!(keys.len(), Config::default().templates.registry_keys().count(), "nothing lost, nothing invented");
}

#[test]
fn test_custom_format_is_appended_and_usable() {
    let c = load_str(r#"
        [templates]
        selected = "css"
        keys = ["css", "html"]
        [templates.copy]
        css = "rgb({rd} {gd} {bd})"
    "#);
    assert_eq!(c.templates.registry_keys().last(), Some("css"), "custom formats go to the tail");
    assert_eq!(c.templates.get_selected_template(), "rgb({rd} {gd} {bd})");
    assert_eq!(c.templates.label("css"), "Css", "no meta → capitalised key");
    assert_eq!(c.templates.digit_key(1), Some("css"));
    assert_eq!(c.templates.digit_key(2), Some("html"));
    assert_eq!(c.templates.digit_key(3), None, "beyond the list → nothing");
}

#[test]
fn test_keys_drive_menu_and_digits() {
    let c = load_str(r#"
        [templates]
        keys = ["rgb", "html", "ghost", "long"]
    "#);
    let menu = c.templates.menu_entries();
    let names: Vec<&str> = menu.iter().map(|(k, _)| k.as_str()).collect();
    assert_eq!(names, ["rgb", "html", "long"], "keys outside the registry are skipped");
    assert_eq!(menu[0].1, "RGB", "label from default meta");
    assert_eq!(c.templates.digit_key(0), None, "digit 0 is the tenth slot; list is shorter");
    assert_eq!(c.templates.digit_key(1), Some("rgb"));
}

#[test]
fn test_empty_keys_freezes_the_selection() {
    let c = load_str(r#"
        [templates]
        selected = "hsl"
        keys = []
    "#);
    assert!(c.templates.menu_entries().is_empty());
    assert_eq!(c.templates.digit_key(1), None);
    assert_eq!(c.templates.selected_key(), "hsl", "selected keeps working, just cannot be switched");
}

#[test]
fn test_selected_outside_registry_falls_back_loudly_but_deterministically() {
    // Outside the registry → first of keys; with empty keys → first of the registry.
    let c = load_str(r#"
        [templates]
        selected = "nope"
        keys = ["cmyk", "html"]
    "#);
    assert_eq!(c.templates.selected_key(), "cmyk");
    assert_eq!(c.templates.get_selected_template(), "cmyk({c}%, {m}%, {y}%, {k}%)");

    let c = load_str(r#"
        [templates]
        selected = "nope"
        keys = []
    "#);
    assert_eq!(c.templates.selected_key(), "html", "first of the default registry");
}

#[test]
fn test_meta_precision_overrides_global_float_precision() {
    let c = load_str(r#"
        [templates]
        float_precision = 7
        [templates.meta]
        float = { precision = 2, label = "Floaty" }
    "#);
    use crate::core::formats::Precision;
    assert_eq!(c.templates.precision("float"), Precision { float: 2, oklab: Some(2) });
    assert_eq!(c.templates.precision("rgb"), Precision { float: 7, oklab: None }, "no override → global float, token defaults for OKLab");
    assert_eq!(c.templates.label("float"), "Floaty");
    assert_eq!(c.templates.label("hsl"), "HSL", "untouched default meta survives a partial [templates.meta]");
}

#[test]
fn test_default_config_is_self_consistent() {
    // Every key of the default `keys` is defined in the registry and has a label.
    let c = Config::default();
    for k in &c.templates.keys {
        assert!(c.templates.template(k).is_some(), "default keys entry {k} must be a defined format");
        assert!(c.templates.meta.get(k).and_then(|m| m.label.as_ref()).is_some(), "{k} needs a label in default meta");
    }
    assert_eq!(c.templates.keys.len(), 10, "exactly ten digits by default");
}

#[test]
fn test_save_roundtrip_keeps_partial_keys_and_fills_copy() {
    // File behaviour: `keys` is a value and round-trips as is; `copy` is the
    // registry, missing formats are written back when the full struct serialises.
    let c = load_str(r#"
        [templates]
        keys = ["html", "rgb"]
        [templates.copy]
        rgb = "{rd} {gd} {bd}"
    "#);
    let out = toml_edit::ser::to_string(&c).expect("serialises");
    let back: Config = toml_edit::de::from_str(&out).expect("parses back");
    assert_eq!(back.templates.keys, ["html", "rgb"]);
    assert_eq!(back.templates.template("rgb"), Some("{rd} {gd} {bd}"));
    assert_eq!(
        back.templates.registry_keys().count(),
        Config::default().templates.registry_keys().count(),
        "the whole default registry lands in the file"
    );
}
