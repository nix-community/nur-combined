fn main() {
    println!("cargo::rerun-if-changed=src/iconv.c");
    cc::Build::new().file("src/iconv.c").compile("iconv_dep");

    // part of libc on Linux
    if std::env::var("CARGO_CFG_TARGET_VENDOR").as_deref() == Ok("apple") {
        println!("cargo::rustc-link-lib=iconv");
    }
}
