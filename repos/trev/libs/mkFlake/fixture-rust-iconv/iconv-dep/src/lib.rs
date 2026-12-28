use std::ffi::c_int;

mod ffi {
    use super::c_int;

    unsafe extern "C" {
        pub fn converts_utf16() -> c_int;
    }
}

pub fn converts_utf16() -> bool {
    unsafe { ffi::converts_utf16() != 0 }
}
