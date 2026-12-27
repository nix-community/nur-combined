//! Parse-only allocation counts. No hooks are linked into the library or CLI.
use super::{Cell, GlobalAlloc, Layout, System};

#[derive(Clone, Copy, Default)]
struct Counts {
    allocations: usize,
    reallocations: usize,
    requested: usize,
    live: usize,
    peak: usize,
}

thread_local! {
    static ACTIVE: Cell<Option<Counts>> = const { Cell::new(None) };
}

// Avoid allocation and panics inside allocator callbacks, including TLS teardown.
fn record(old: usize, new: usize) {
    let _ = ACTIVE.try_with(|slot| {
        if let Some(mut c) = slot.get() {
            c.allocations = c.allocations.saturating_add(usize::from(old == 0));
            c.reallocations = c.reallocations.saturating_add(usize::from(old != 0 && new != 0));
            c.requested = c.requested.saturating_add(new);
            c.live = c.live.saturating_sub(old).saturating_add(new);
            c.peak = c.peak.max(c.live);
            slot.set(Some(c));
        }
    });
}

struct CountingSystem;

#[global_allocator]
static ALLOCATOR: CountingSystem = CountingSystem;

// SAFETY: every allocation and release is forwarded to System with unchanged
// arguments. The counter never accesses the memory behind a pointer.
unsafe impl GlobalAlloc for CountingSystem {
    unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
        let ptr = unsafe { System.alloc(layout) };
        if !ptr.is_null() {
            record(0, layout.size());
        }
        ptr
    }

    unsafe fn dealloc(&self, ptr: *mut u8, layout: Layout) {
        record(layout.size(), 0);
        unsafe { System.dealloc(ptr, layout) };
    }

    unsafe fn realloc(&self, ptr: *mut u8, layout: Layout, size: usize) -> *mut u8 {
        let ptr = unsafe { System.realloc(ptr, layout, size) };
        if !ptr.is_null() {
            record(layout.size(), size);
        }
        ptr
    }
}

fn measure(name: &str, scss: &str) {
    let _stack = crate::stack::enter(crate::stack::DEFAULT_LIMIT);
    ACTIVE.set(Some(Counts::default()));
    let sheet = crate::parser::parse(std::hint::black_box(scss), false).unwrap();
    let c = ACTIVE.get().unwrap();
    let statements = sheet.stmts.len();
    drop(sheet);
    let end = ACTIVE.take().unwrap();
    assert_eq!(end.live, 0, "bytes still live after dropping {name}");
    println!(
        "{name},{},{},{},{},{},{}",
        statements, c.allocations, c.reallocations, c.requested, c.peak, c.live
    );
}

#[test]
#[ignore = "allocation profile, run with --release --ignored --nocapture"]
fn ast_allocations() {
    println!("input,statements,allocations,reallocations,requested_bytes,peak_bytes,ast_bytes");
    measure("content", &"@include pass { x: 1; y: 2; }\n".repeat(1024));
    measure("identifiers", &".a { x: #{foo}bar#{baz}-qux; }\n".repeat(1024));
    if let Some(path) = std::env::var_os("SASSO_PROFILE_SCSS") {
        measure("file", &std::fs::read_to_string(path).unwrap());
    }
}
