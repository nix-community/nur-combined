cfg_if::cfg_if! {
    if #[cfg(unix)] {
        const fn greeting() -> &'static str { "hello from unix" }
    } else {
        const fn greeting() -> &'static str { "hello from elsewhere" }
    }
}

fn main() {
    println!("{} {:08x}", greeting(), crc32fast::hash(greeting().as_bytes()));
}
