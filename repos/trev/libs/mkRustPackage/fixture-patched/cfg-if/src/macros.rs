#[macro_export]
macro_rules! cfg_if {
    (if #[cfg($meta:meta)] { $($then:tt)* } else if $($rest:tt)*) => {
        #[cfg($meta)] $crate::__items! { $($then)* }
        #[cfg(not($meta))] $crate::cfg_if! { if $($rest)* }
    };
    (if #[cfg($meta:meta)] { $($then:tt)* } else { $($else:tt)* }) => {
        #[cfg($meta)] $crate::__items! { $($then)* }
        #[cfg(not($meta))] $crate::__items! { $($else)* }
    };
    (if #[cfg($meta:meta)] { $($then:tt)* }) => {
        #[cfg($meta)] $crate::__items! { $($then)* }
    };
}

#[doc(hidden)]
#[macro_export]
macro_rules! __items {
    ($($item:item)*) => { $($item)* };
}
