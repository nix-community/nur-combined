use std::env;
use std::path::PathBuf;

fn main() {
    let archive = native_prefix("UNPAXER_LIBARCHIVE_DIR");
    let jpeg = native_prefix("UNPAXER_LIBJPEG_DIR");
    println!("cargo:rerun-if-changed=src/archive_entry.c");
    println!("cargo:rerun-if-changed=src/jpeg_coefficients.c");
    let mut native = cc::Build::new();
    native
        .file("src/archive_entry.c")
        .file("src/jpeg_coefficients.c");
    for prefix in [archive, jpeg].into_iter().flatten() {
        native.include(prefix.join("include"));
    }
    native.compile("unpaxer_native");
    println!("cargo:rustc-link-lib=archive");
    println!("cargo:rustc-link-lib=jpeg");
}

fn native_prefix(variable: &str) -> Option<PathBuf> {
    println!("cargo:rerun-if-env-changed={variable}");
    let prefix = PathBuf::from(env::var_os(variable)?);
    println!(
        "cargo:rustc-link-search=native={}",
        prefix.join("lib").display()
    );
    Some(prefix)
}
