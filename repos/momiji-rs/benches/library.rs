//! Public library calls in a separate executable with Rust's default allocator.
//! Keep the CLI's ScopedAlloc and its existing CodSpeed history in compile.rs.

use divan::{black_box, Bencher};
use sasso::{compile, Options};

const LARGE: &str = include_str!("../bench/corpus/generated/large.scss");
const MAP: &str = include_str!("../bench/corpus/gate/large_map_literal.scss");
const LAYERS: &str = "@for $i from 1 through 16000 { @layer item-#{$i}; }";

fn map_options() -> Options<'static> {
    Options::default()
        .with_url("large_map_literal.scss")
        .with_warn_handler(std::rc::Rc::new(|_| {}))
}

fn main() {
    // Validate the work outside the timer. Library output lengths and the
    // final layer were checked with Dart Sass 1.104.1 on 2026-12-15.
    assert_eq!(compile(LARGE, &Options::default()).unwrap().len(), 521_028);
    assert!(compile(MAP, &map_options())
        .unwrap()
        .contains(".sasso-gate-corpus"));
    let layers = compile(LAYERS, &Options::default()).unwrap();
    assert_eq!(layers.lines().count(), 16_000);
    assert!(layers.ends_with("@layer item-16000;"));
    divan::main();
}

#[divan::bench]
fn large_expanded(bencher: Bencher<'_, '_>) {
    bencher.bench(|| compile(black_box(LARGE), &Options::default()).unwrap());
}

#[divan::bench]
fn large_map_literal_with_url_silent(bencher: Bencher<'_, '_>) {
    bencher.bench(|| compile(black_box(MAP), &map_options()).unwrap());
}

#[divan::bench]
fn childless_at_rules(bencher: Bencher<'_, '_>) {
    bencher.bench(|| compile(black_box(LAYERS), &Options::default()).unwrap());
}

#[divan::bench]
fn include_content(bencher: Bencher<'_, '_>) {
    let source = format!(
        "@mixin pass {{ @content; }} .a {{ {} }}",
        "@include pass { x: 1; y: 2; }".repeat(1024)
    );
    assert_eq!(compile(&source, &Options::default()).unwrap().len(), 16_390);
    bencher.bench(|| compile(black_box(&source), &Options::default()).unwrap());
}
