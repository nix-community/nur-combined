//! `sasso` command-line interface.
//!
//! A small, dependency-free CLI over the `sasso` library, flag-compatible with
//! the dart-sass CLI wherever the two overlap:
//!
//! ```text
//! sasso [options] <input.scss> [<output.css>]     CSS to stdout, or to a file
//! sasso [options] <in.scss>:<out.css>...          one output file per input
//! sasso [options] <in-dir/>:<out-dir/>            compile a whole tree
//! sasso --stdin [options] [<output.css>] < input.scss
//! ```
//!
//! The positional grammar is dart-sass's (`<input> [output]`); several files
//! are compiled through `in:out` pairs, in parallel, one worker per physical
//! core where the topology is known and one per CPU where it is not
//! (`-j/--jobs N` to cap it), with diagnostics still reported in command-line
//! order. Exit codes follow dart-sass too: `64` for a usage error, `65` for a
//! compile error, `66` when an input cannot be read.

use std::borrow::{Borrow, Cow};
use std::cell::RefCell;
use std::collections::BTreeSet;
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::rc::Rc;
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
use std::sync::Arc;
use std::sync::Mutex;
use std::time::Instant;

use sasso::{
    compile, compile_with_source_map, FsImporter, Options, OutputStyle, SourceMap, Syntax, WarnEvent,
    WarnHandler,
};

// The library's path rules, shared through `sasso_core`'s hidden `__private`
// rather than exported: `sasso`'s public API is a documented surface and this
// is not part of it. Both relativisations — a diagnostic path in the library, a
// source-map URL here — have to agree about when two spellings name one file,
// which is #146.
use sasso_core::__private::pathstyle;

// Install the scoped bump-arena allocator (perf #5). Inside each `compile`
// scope every allocation is a pointer bump from a per-thread arena that is
// freed wholesale when the scope ends; outside a scope (startup, arg parsing,
// I/O) requests forward to the system allocator. `compile` copies its result
// out to the system allocator before resetting the arena, so values that
// escape a compile never point into it.
#[global_allocator]
static GLOBAL: sasso::ScopedAlloc = sasso::ScopedAlloc;

const USAGE: &str = "\
sasso — a pure-Rust SCSS to CSS compiler

USAGE:
    sasso [options] <input.scss> [<output.css>]     CSS to stdout, or to a file
    sasso [options] <in.scss>:<out.css>...          one output file per input
    sasso [options] <in-dir/>:<out-dir/>            compile a whole tree
    sasso --stdin [options] [<output.css>] < input.scss

INPUT AND OUTPUT:
    -s, --style <expanded|compressed>   output style (default: expanded)
    -I, --load-path <dir>               add an @import/@use search path (repeatable)
    -o, --output <file>                 write CSS to <file> (same as a second
                                        positional argument)
        --stdin                         read SCSS from standard input
        --indented                      parse the indented .sass syntax
        --[no-]charset                  emit @charset/BOM for non-ASCII CSS
                                        (default: on)
        --[no-]error-css                on a compile error, write a stylesheet
                                        describing it (default: on when
                                        compiling to a file)

SOURCE MAPS:
        --[no-]source-map               generate source maps (default: on when
                                        compiling to a file, off for stdout)
        --source-map-urls <relative|absolute>
                                        how the map references its sources
                                        (default: relative)
        --[no-]embed-sources            embed the source text in the map's
                                        sourcesContent
        --[no-]embed-source-map         inline the map into the CSS as a
                                        data: URI instead of a .map file

WARNINGS:
    -q, --[no-]quiet                    don't print warnings
        --[no-]quiet-deps               don't print compiler warnings from
                                        dependencies (stylesheets reached
                                        through load paths)
        --silence-deprecation <IDS>     don't print these deprecations
                                        (comma-separated; repeatable), e.g.
                                        import,global-builtin

OTHER:
    -j, --jobs <N>                      compile at most N files at once
                                        (default: one per core, or per CPU
                                        where the core count is unknown)
        --update                        skip writing an output that is already
                                        newer than its input and every
                                        stylesheet that input loads
    -w, --watch                         recompile when a stylesheet changes
        --[no-]poll                     accepted for dart-sass compatibility
                                        (no-op: sasso always polls, because a
                                        native watcher would be a dependency)
        --[no-]stop-on-error            don't start more files once one fails
    -c, --[no-]color                    accepted for dart-sass compatibility
                                        (no-op: sasso never colors output)
        --[no-]unicode                  Unicode box glyphs in diagnostics
                                        (default: on)
        --loop <N>                      recompile in-process N times and report
                                        throughput (stdout inputs only)
        --no-css                        compile but discard the CSS (timing or
                                        lint runs)
        --version                       print version and exit
    -h, --help                          print this help and exit
    --                                  end of options: what follows are inputs
                                        and outputs, even if they start with -
";

/// Exit codes, as dart-sass (and BSD `sysexits.h`) define them.
const EXIT_USAGE: u8 = 64;
const EXIT_COMPILE: u8 = 65;
const EXIT_IO: u8 = 66;

struct Cli {
    /// Positional arguments in order, a `-` included; resolved into `entry` /
    /// `output` after parsing (dart's `<input> [output]`).
    positionals: Vec<String>,
    /// dart-style `source:destination` pairs (files or directories); a `-`
    /// source is standard input.
    pairs: Vec<(PathBuf, PathBuf)>,
    /// The final value of `--[no-]stdin`.
    stdin_flag: bool,
    /// The single input of stdout / `-o` mode, once positionals are resolved.
    entry: Option<Entry>,
    style: OutputStyle,
    load_paths: Vec<PathBuf>,
    /// `--silence-deprecation` ids. Empty means every deprecation prints.
    silenced: Vec<String>,
    /// Force the indented `.sass` syntax (otherwise inferred from the input
    /// path's extension; `--stdin` defaults to SCSS).
    indented: bool,
    /// Don't print warnings (dart-sass `--quiet`).
    quiet: bool,
    /// Don't print compiler (deprecation) warnings from dependencies —
    /// stylesheets reached through a load path (dart-sass `--quiet-deps`).
    quiet_deps: bool,
    update: bool,
    /// Keep running and recompile when anything the entry loads changes
    /// (dart-sass `-w`/`--watch`).
    watch: bool,
    /// dart's `--[no-]poll`, which chooses between a native watcher and
    /// repeated stat calls. We only have the second, so the value is recorded
    /// for its usage rule ("may not be passed without --watch") and then
    /// ignored — see `watch.rs` for why there is no other option here.
    poll: Option<bool>,
    /// Compile but discard the CSS (timing-only runs).
    no_css: bool,
    /// Recompile the input in-process this many times and report throughput.
    loop_n: Option<u32>,
    /// Render diagnostics with the ASCII glyph set (dart-sass `--no-unicode`).
    no_unicode: bool,
    /// Follow Dart Sass 2.x where it is implemented. Not in `--help`: it exists
    /// to measure that work (`docs/dart-sass-2.md`), and may go at any time.
    dart_sass_2: bool,
    /// Write the compiled CSS to this file instead of stdout (`-o`). Requires a
    /// single input.
    output: Option<PathBuf>,
    /// `--[no-]source-map`; `None` = dart's default (on for file output, off
    /// for stdout).
    source_map: Option<bool>,
    /// Embed each source's full text in the map's `sourcesContent`.
    embed_sources: bool,
    /// Inline the map into the CSS as a `data:` URI instead of a sidecar.
    embed_source_map: bool,
    /// How the map's `sources[]` reference the inputs (`--source-map-urls`);
    /// `None` when not given (dart's default, `relative`).
    source_map_urls: Option<SourceMapUrls>,
    /// `--[no-]error-css`; `None` = dart's default (on for file output).
    error_css: Option<bool>,
    /// Don't start compiling more files once one has failed.
    stop_on_error: bool,
    /// Emit `@charset`/BOM for non-ASCII output (dart-sass `--charset`).
    charset: bool,
    /// Worker-thread cap (`-j`); `None` = `default_jobs` — one per physical
    /// core where the topology is known, one per CPU where it is not.
    jobs: Option<usize>,
}

/// The single input of stdout / `-o` mode.
enum Entry {
    /// `--stdin`, or a positional `-`.
    Stdin,
    File(PathBuf),
}

/// How the source map's `sources[]` entries reference the input files.
#[derive(Clone, Copy, PartialEq, Eq)]
enum SourceMapUrls {
    /// Path relative to the `.map` file's directory (dart-sass default).
    Relative,
    /// Absolute `file://` URL.
    Absolute,
}

/// How many files to compile at once when `-j` is not given.
///
/// `available_parallelism` counts SMT threads. A compile is pure computation,
/// so two hyperthreads on one core contend for the same execution units rather
/// than overlapping each other's stalls — past the core count, more workers is
/// slower. Measured on Linux / x86_64 with 8 cores and 16 threads, over 138
/// Lichess stylesheets: 208 ms at `-j 8` against 235 ms at `-j 16`.
///
/// Linux publishes the topology in `/proc/cpuinfo`, which is a read rather
/// than a process spawn. Apple silicon has no SMT, so the logical count is
/// already right there; other platforms keep it rather than grow a dependency
/// or an `unsafe` sysctl call for a number that is, at worst, the old default.
fn default_jobs(unit_count: usize) -> usize {
    // A single entry compiles on the calling thread, including in watch mode.
    if unit_count <= 1 {
        return 1;
    }
    let logical = std::thread::available_parallelism().map(|n| n.get()).unwrap_or(1);
    if !cfg!(target_os = "linux") {
        return logical;
    }
    jobs_from(logical, std::fs::read_to_string("/proc/cpuinfo").ok().as_deref())
}

/// The decision itself, separated from the two host facts it reads so a test
/// can hand it a machine this one is not.
fn jobs_from(logical: usize, cpuinfo: Option<&str>) -> usize {
    // Never more than the kernel offers this process: a cgroup or `taskset`
    // cap shows up in `available_parallelism`, not in `/proc/cpuinfo`.
    //
    // Both kinds of cap, which is worth stating because it is easy to assume
    // otherwise — measured in one process on a 16-thread host, 2026-09-17:
    //
    //     plain host        mask 0-15      no quota            answers 16
    //     --cpus=2          mask 0-15      cpu.max 200000 …    answers 2
    //     --cpuset-cpus=…   mask 0-1,8-9   no quota            answers 4
    //
    // The middle row is the one that matters: the mask is the whole machine,
    // so the 2 can only have come from the quota. It is not an accident of
    // this machine either — `std::sys::thread::available_parallelism` reads
    // `cgroups::quota()` and returns `count.min(quota)`, and that module's own
    // header lists what it skips ("cgroup v2 in non-standard mountpoints"),
    // which is the same line `_jobs.mjs` draws. Nothing here needs to read
    // either file. The npm CLI is not so lucky: `availableParallelism()` has
    // only accounted for the quota since Node 22, and below 18.14 there is no
    // such API at all, so `_jobs.mjs` reads the mask and the quota itself.
    //
    // This is the host's core count capped by what the process may use, and
    // deliberately NOT the cores inside the mask, which measures much worse:
    // SMT only stops paying once enough cores are in play. Same corpus, best
    // of five, `taskset` masks of whole cores:
    //
    //     cores allowed   1     2     4     6     7     8
    //     SMT is worth  +55%  +50%  +33%   -2%   -6%  -11%
    //
    // Counting cores within the mask would pick 2 where 4 is 50% faster, and
    // 4 where 8 is 33% faster.
    cpuinfo
        .and_then(physical_cores)
        .map_or(logical, |physical| physical.clamp(1, logical))
}

/// Physical cores in `/proc/cpuinfo` text, or `None` when it reports no
/// topology — containers and VMs often do not, and a number derived from
/// nothing is worse than the kernel's own count.
///
/// A core is a `(physical id, core id)` pair: `core id` alone repeats across
/// sockets, so deduplicating on it halves a dual-socket machine.
fn physical_cores(cpuinfo: &str) -> Option<usize> {
    let mut cores = std::collections::BTreeSet::new();
    // Buffered per record rather than inserted on sight, for two reasons: a
    // file may name the socket for some processors and not others, and nothing
    // promises `physical id` is printed before `core id`. Either way, inserting
    // early files the core under a socket the kernel never gave it.
    let mut package: Option<&str> = None;
    let mut core: Option<&str> = None;
    let mut end_of_record = |package: &mut Option<&str>, core: &mut Option<&str>| {
        if let Some(id) = core.take() {
            cores.insert((package.take().unwrap_or("").to_string(), id.to_string()));
        }
        *package = None;
    };
    for line in cpuinfo.lines() {
        let Some((key, value)) = line.split_once(':') else {
            continue;
        };
        match key.trim() {
            "processor" => end_of_record(&mut package, &mut core),
            "physical id" => {
                // Seeing a field this record already has means the previous
                // record ended, whether or not a `processor` line said so.
                if package.is_some() {
                    end_of_record(&mut package, &mut core);
                }
                package = Some(value.trim());
            }
            "core id" => {
                if core.is_some() {
                    end_of_record(&mut package, &mut core);
                }
                core = Some(value.trim());
            }
            _ => {}
        }
    }
    end_of_record(&mut package, &mut core);
    (!cores.is_empty()).then_some(cores.len())
}

/// Local wall-clock time for `--update`'s one-line report, with no
/// dependencies and no `unsafe`. Self-contained on purpose — see its module
/// docs for why it reads the tz database rather than calling libc.
mod localtime;

/// `--watch` with no file-watching dependency: a poll whose interval pays for
/// itself, and the rule that turns a burst of saves into two compiles. See
/// its module docs for why polling is the only option here and what it costs.
mod watch;

#[cfg(test)]
mod dirs_key_tests {
    use super::dirs_key;
    use std::path::Path;

    /// Windows: two spellings of one directory are one key when the directory
    /// exists on a case-insensitive volume, while non-existent trailing
    /// segments retain their authored casing rather than drifting if created
    /// later.
    #[cfg(windows)]
    #[test]
    fn two_spellings_of_one_directory_are_one_key() {
        let dir = std::env::temp_dir().join(format!("sasso_dirs_key_win_{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(dir.join(r"Src\Sub")).unwrap();
        if !dir.join(r"src\sub").is_dir() {
            let _ = std::fs::remove_dir_all(&dir);
            return;
        }
        assert_eq!(dirs_key(&dir.join(r"SRC\Sub")), dirs_key(&dir.join(r"src\sub")));
        // Missing trailing segment keeps its exact case while the existing
        // ancestor normalizes to on-disk case.
        assert_eq!(
            dirs_key(&dir.join(r"SRC\NewDir")),
            dirs_key(&dir.join(r"src\NewDir"))
        );
        assert_ne!(
            dirs_key(&dir.join(r"SRC\NewDir")),
            dirs_key(&dir.join(r"src\newdir"))
        );
        let _ = std::fs::remove_dir_all(&dir);
    }

    /// …and everywhere else they are two directories, because they are two
    /// files. Folding here would merge a watch's `src/` and `SRC/`.
    #[cfg(not(windows))]
    #[test]
    fn case_is_part_of_the_name_off_windows() {
        assert_ne!(dirs_key(Path::new("SRC/Sub")), dirs_key(Path::new("src/sub")));
    }

    /// Either way it is absolute: the command line says `out.css` and the
    /// importer says the whole path, and a set holding both must see one
    /// directory.
    #[test]
    fn a_relative_path_is_keyed_against_the_working_directory() {
        let key = dirs_key(Path::new("out.css"));
        assert!(key.is_absolute(), "{key:?}");
        let cwd = std::env::current_dir().unwrap();
        assert_eq!(key, dirs_key(&cwd.join("out.css")));
    }

    /// On case-insensitive macOS/Windows volumes, two spellings of an existing
    /// directory (`Src` vs `src`) resolve to the same watch key (fixing output
    /// exclusion under `--watch --no-error-css`), while symlinks stay distinct
    /// and case-sensitive volumes keep distinct `Src` and `src` apart.
    #[test]
    fn existing_directories_match_disk_case_without_dereferencing_symlinks() {
        let dir = std::env::temp_dir().join(format!("sasso_dirs_key_case_{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(dir.join("Src")).unwrap();

        if cfg!(any(windows, target_os = "macos")) && dir.join("src").is_dir() {
            assert_eq!(dirs_key(&dir.join("src")), dirs_key(&dir.join("Src")));
            #[cfg(unix)]
            {
                std::os::unix::fs::symlink(dir.join("Src"), dir.join("Link")).unwrap();
                assert_eq!(dirs_key(&dir.join("link")), dirs_key(&dir.join("Link")));
                assert_ne!(dirs_key(&dir.join("Link")), dirs_key(&dir.join("Src")));
            }
        } else {
            std::fs::create_dir_all(dir.join("src")).unwrap();
            assert_ne!(dirs_key(&dir.join("src")), dirs_key(&dir.join("Src")));
        }

        let _ = std::fs::remove_dir_all(&dir);
    }
}

#[cfg(test)]
mod watch_importer_tests {
    use super::RecordingImporter;
    use sasso::{CanonicalizeContext, Importer};

    /// A dependency that vanishes between `canonicalize` and `load`.
    ///
    /// The importer answers `None` — its own comment calls that a miss —
    /// and the url never reaches `unresolved`, because canonicalizing it
    /// SUCCEEDED. So nothing would follow the file or the directory it
    /// lives in, and recreating it in a subdirectory would never reach the
    /// watch. The stamp is taken for a miss as well as a hit; only `loaded`
    /// is reserved for what was actually read.
    ///
    /// The race is the test: the file is deleted between the two calls, by
    /// hand, so there is no timing to get right.
    #[test]
    fn a_dependency_that_vanishes_mid_load_is_still_followed() {
        let dir = std::env::temp_dir().join(format!("sasso-vanish-{}", std::process::id()));
        std::fs::create_dir_all(dir.join("sub")).unwrap();
        let dep = dir.join("sub").join("_v.scss");
        std::fs::write(&dep, "$c: red;\n").unwrap();

        let importer = RecordingImporter::new(vec![dir.clone()]);
        let ctx = CanonicalizeContext {
            from_import: false,
            containing_url: None,
        };
        let canonical = importer
            .canonicalize("sub/v", &ctx)
            .expect("canonicalize")
            .expect("the file is there at this point");

        std::fs::remove_file(&dep).unwrap();

        let loaded = importer.load(&canonical).expect("a miss is not an error");
        let stamps = importer.loaded_stamps();
        let paths = importer.loaded_paths();
        std::fs::remove_dir_all(&dir).ok();

        assert!(loaded.is_none(), "the file was deleted, so this is a miss");
        assert!(
            stamps.iter().any(|(p, _)| p.ends_with("_v.scss")),
            "a miss must still be followed: {stamps:?}",
        );
        assert!(
            paths.is_empty(),
            "…but nothing was READ, so it is not a dependency: {paths:?}",
        );
    }
}

#[cfg(test)]
mod default_jobs_tests {
    use super::{default_jobs, jobs_from, physical_cores};

    #[test]
    fn a_single_entry_uses_one_worker() {
        assert_eq!(default_jobs(1), 1);
    }

    #[test]
    fn eight_threads_on_four_cores_read_as_four() {
        let text: String = (0..8)
            .map(|i| format!("processor\t: {i}\nphysical id\t: 0\ncore id\t: {}\n\n", i / 2))
            .collect();
        assert_eq!(physical_cores(&text), Some(4));
    }

    #[test]
    fn two_sockets_of_four_read_as_eight_not_four() {
        let mut text = String::new();
        for package in 0..2 {
            for core in 0..4 {
                text.push_str(&format!("physical id\t: {package}\ncore id\t: {core}\n\n"));
            }
        }
        assert_eq!(physical_cores(&text), Some(8));
    }

    #[test]
    fn a_cgroup_cap_below_the_core_count_wins() {
        // 8 physical cores on the host, but this process may use two of them.
        let host: String = (0..16)
            .map(|i| format!("physical id\t: 0\ncore id\t: {}\n\n", i / 2))
            .collect();
        assert_eq!(jobs_from(2, Some(&host)), 2);
        assert_eq!(jobs_from(16, Some(&host)), 8);
        assert_eq!(jobs_from(4, None), 4);
    }

    #[test]
    fn the_socket_resets_at_each_processor_record() {
        // Two sockets' worth of `core id: 0` are two cores, however incomplete
        // the file is about saying so.
        let partial = "processor\t: 0\nphysical id\t: 0\ncore id\t: 0\n\nprocessor\t: 1\ncore id\t: 0\n";
        assert_eq!(physical_cores(partial), Some(2));
        // But a file that names no socket at all is one socket, not a
        // giving-up: that is what a single-socket VM reports.
        let unnamed = "processor\t: 0\ncore id\t: 0\n\nprocessor\t: 1\ncore id\t: 0\n";
        assert_eq!(physical_cores(unnamed), Some(1));
    }

    #[test]
    fn the_fields_may_come_in_either_order() {
        // Nothing promises `physical id` is printed first. Two sockets of two
        // cores, written the other way round, are still four cores.
        let mut text = String::new();
        for package in 0..2 {
            for core in 0..2 {
                text.push_str(&format!(
                    "processor\t: 0\ncore id\t: {core}\nphysical id\t: {package}\n\n"
                ));
            }
        }
        assert_eq!(physical_cores(&text), Some(4));
    }

    #[test]
    fn no_topology_reported_is_no_answer() {
        assert_eq!(physical_cores("processor\t: 0\nmodel name\t: Whatever\n"), None);
        assert_eq!(physical_cores(""), None);
    }
}

/// This binary's version, spelled so that it can be read out of the file
/// without running it.
///
/// The npm CLI hands its command line to a `sasso` on `PATH` only when that
/// binary is exactly the package's version (`pickBinary` in
/// `wasm/npm/cli.mjs`), and learning a binary's version used to mean spawning
/// it with `--version`. With a mismatched sasso on `PATH`, such as an older
/// Homebrew one, that cost every npm CLI run 5.0 ms (macOS/arm64, measured
/// 2026-10-03). The CLI now looks for this marker first: no marker, or another
/// version in it, means "not this version" without running anything.
///
/// `--version` prints from the same literal through `black_box`, so the
/// optimiser cannot fold the marker away and keep only the printed part.
/// `tests/version_marker.rs` checks that the built binary still carries it.
const VERSION_MARKER: &str = concat!("\0sasso-cli-version=", env!("CARGO_PKG_VERSION"), "\0");

fn version() -> &'static str {
    let marker = std::hint::black_box(VERSION_MARKER);
    &marker["\0sasso-cli-version=".len()..marker.len() - 1]
}

fn main() -> ExitCode {
    // Touch stdout/stderr once before any compile scope: std lazily heap-
    // allocates their lock (a boxed pthread_mutex_t on macOS) on first use,
    // and if that first use happened inside an arena scope (e.g. a deprecation
    // warning mid-compile) the allocation would be swept by the scope reset,
    // leaving the static stdio locks dangling for every later print.
    {
        use std::io::Write;
        let _ = std::io::stdout().lock().flush();
        let _ = std::io::stderr().lock().flush();
    }
    let args: Vec<String> = std::env::args().skip(1).collect();
    match parse_args(&args) {
        Ok(Action::Run(cli)) => run_on_big_stack(cli),
        Ok(Action::Help) => {
            print!("{USAGE}");
            ExitCode::SUCCESS
        }
        Ok(Action::Version) => {
            println!("sasso {}", version());
            ExitCode::SUCCESS
        }
        Err(msg) => {
            eprintln!("error: {msg}\n");
            eprint!("{USAGE}");
            ExitCode::from(EXIT_USAGE)
        }
    }
}

enum Action {
    Run(Cli),
    Help,
    Version,
}

/// Deprecation ids `--silence-deprecation` accepts: dart-sass's whole
/// `Deprecation` enum. It lives beside the constructors that emit them, in
/// `core/src/deprecation.rs`, where a test holds it a superset of those.
use sasso_core::__private::DEPRECATION_IDS;

/// Split and validate one `--silence-deprecation` value. dart takes a
/// comma-separated list, accepts the flag more than once, and rejects an
/// unknown id with exit 64 — `Invalid deprecation "nope".` — rather than
/// ignoring it, so a typo is caught instead of silently keeping a warning.
fn parse_silenced(value: &str, into: &mut Vec<String>) -> Result<(), String> {
    if value.is_empty() {
        return Err("--silence-deprecation requires a value".to_string());
    }
    for id in value.split(',') {
        let id = id.trim();
        if !DEPRECATION_IDS.contains(&id) {
            return Err(format!("Invalid deprecation \"{id}\"."));
        }
        if !into.iter().any(|k| k == id) {
            into.push(id.to_string());
        }
    }
    Ok(())
}

fn parse_args(args: &[String]) -> Result<Action, String> {
    let mut cli = Cli {
        positionals: Vec::new(),
        pairs: Vec::new(),
        stdin_flag: false,
        entry: None,
        style: OutputStyle::Expanded,
        load_paths: Vec::new(),
        silenced: Vec::new(),
        indented: false,
        quiet: false,
        quiet_deps: false,
        update: false,
        watch: false,
        poll: None,
        no_css: false,
        loop_n: None,
        no_unicode: false,
        dart_sass_2: false,
        output: None,
        source_map: None,
        embed_sources: false,
        embed_source_map: false,
        source_map_urls: None,
        error_css: None,
        stop_on_error: false,
        charset: true,
        jobs: None,
    };
    let mut i = 0;
    // After `--` (end of options) every argument is an operand, so an input
    // or output whose name starts with `-` can be named.
    let mut only_operands = false;
    while i < args.len() {
        let a = &args[i];
        if only_operands {
            push_operand(&mut cli, a)?;
            i += 1;
            continue;
        }
        match a.as_str() {
            "--" => only_operands = true,
            "-h" | "--help" => return Ok(Action::Help),
            "--version" => return Ok(Action::Version),
            "--stdin" => cli.stdin_flag = true,
            "--no-stdin" => cli.stdin_flag = false,
            "--indented" => cli.indented = true,
            "--no-indented" => cli.indented = false,
            "--unicode" => cli.no_unicode = false,
            "--no-unicode" => cli.no_unicode = true,
            "--experimental-dart-sass-2" => cli.dart_sass_2 = true,
            "--source-map" => cli.source_map = Some(true),
            "--no-source-map" => cli.source_map = Some(false),
            "--embed-sources" => cli.embed_sources = true,
            "--no-embed-sources" => cli.embed_sources = false,
            "--embed-source-map" => cli.embed_source_map = true,
            "--no-embed-source-map" => cli.embed_source_map = false,
            "--error-css" => cli.error_css = Some(true),
            "--no-error-css" => cli.error_css = Some(false),
            "--charset" => cli.charset = true,
            "--no-charset" => cli.charset = false,
            "-q" | "--quiet" => cli.quiet = true,
            "--no-quiet" => cli.quiet = false,
            "--update" => cli.update = true,
            "-w" | "--watch" => cli.watch = true,
            "--poll" => cli.poll = Some(true),
            "--no-poll" => cli.poll = Some(false),
            "--quiet-deps" => cli.quiet_deps = true,
            "--no-quiet-deps" => cli.quiet_deps = false,
            "--stop-on-error" => cli.stop_on_error = true,
            "--no-stop-on-error" => cli.stop_on_error = false,
            // sasso never emits ANSI colors; accept dart's flags so a build
            // script written for `sass` runs unchanged.
            "-c" | "--color" | "--no-color" => {}
            "--no-css" => cli.no_css = true,
            "-o" | "--output" => {
                i += 1;
                let v = args.get(i).ok_or("--output requires a value")?;
                cli.output = Some(PathBuf::from(v));
            }
            "--source-map-urls" => {
                i += 1;
                let v = args.get(i).ok_or("--source-map-urls requires a value")?;
                cli.source_map_urls = Some(parse_source_map_urls(v)?);
            }
            "--loop" => {
                i += 1;
                let v = args.get(i).ok_or("--loop requires a value")?;
                cli.loop_n = Some(parse_loop(v)?);
            }
            "-j" | "--jobs" => {
                i += 1;
                let v = args.get(i).ok_or("--jobs requires a value")?;
                cli.jobs = Some(parse_jobs(v)?);
            }
            "-s" | "--style" => {
                i += 1;
                let v = args.get(i).ok_or("--style requires a value")?;
                cli.style = parse_style(v)?;
            }
            "--silence-deprecation" => {
                i += 1;
                let v = args.get(i).ok_or("--silence-deprecation requires a value")?;
                parse_silenced(v, &mut cli.silenced)?;
            }
            "-I" | "--load-path" => {
                i += 1;
                let v = args.get(i).ok_or("--load-path requires a value")?;
                cli.load_paths.push(PathBuf::from(v));
            }
            other => {
                if let Some(v) = other.strip_prefix("--silence-deprecation=") {
                    parse_silenced(v, &mut cli.silenced)?;
                } else if let Some(v) = other.strip_prefix("--style=") {
                    cli.style = parse_style(v)?;
                } else if let Some(v) = other.strip_prefix("--load-path=") {
                    cli.load_paths.push(PathBuf::from(v));
                } else if let Some(v) = other.strip_prefix("--loop=") {
                    cli.loop_n = Some(parse_loop(v)?);
                } else if let Some(v) = other.strip_prefix("--jobs=") {
                    cli.jobs = Some(parse_jobs(v)?);
                } else if let Some(v) = other.strip_prefix("--output=") {
                    cli.output = Some(PathBuf::from(v));
                } else if let Some(v) = other.strip_prefix("--source-map-urls=") {
                    cli.source_map_urls = Some(parse_source_map_urls(v)?);
                } else if other.starts_with('-') && other != "-" && !other.starts_with("-:") {
                    return Err(format!("unknown option {other}"));
                } else {
                    push_operand(&mut cli, other)?;
                }
            }
        }
        i += 1;
    }
    // The same combinations dart-sass rejects, with its wording.
    if cli.embed_source_map && cli.source_map == Some(false) {
        return Err("--embed-source-map isn't allowed with --no-source-map.".to_string());
    }
    if cli.embed_sources && cli.source_map == Some(false) {
        return Err("--embed-sources isn't allowed with --no-source-map.".to_string());
    }
    if cli.source_map_urls.is_some() && cli.source_map == Some(false) {
        return Err("--source-map-urls isn't allowed with --no-source-map.".to_string());
    }
    // dart: `--update is not allowed with --stdin.`, exit 64. Standard input
    // has no mtime to compare, so there is no honest answer to "is the output
    // newer than its input" — and the silent one is the dangerous one. An
    // earlier version of this let the check fall through to the dependency
    // loop, which for a stdin unit with no imports is empty and reports
    // FRESH, leaving the previous run's CSS on disk.
    if cli.update && cli.stdin_flag {
        return Err("--update is not allowed with --stdin.".to_string());
    }
    // The same rule for `--watch`, and for the same reason: standard input is
    // read once and cannot change, so there is nothing to watch. Measured
    // against dart-sass 1.104.1 on 2026-09-20, exit 64 and this wording.
    if cli.watch && cli.stdin_flag {
        return Err("--watch is not allowed with --stdin.".to_string());
    }
    // `--poll` chooses between a native watcher and repeated stats, so it
    // means nothing on its own. dart refuses it, exit 64, and we accept it
    // ONLY to refuse it the same way — sasso always polls (see `watch.rs`),
    // so neither spelling changes anything when `--watch` is there.
    if cli.poll.is_some() && !cli.watch {
        return Err("--poll may not be passed without --watch.".to_string());
    }
    if !cli.pairs.is_empty() {
        if !cli.positionals.is_empty() {
            return Err("Positional and \":\" arguments may not both be used.".to_string());
        }
        if cli.stdin_flag {
            return Err("--stdin may not be used with \":\" arguments.".to_string());
        }
        if cli.output.is_some() {
            return Err("--output may not be used with \":\" arguments.".to_string());
        }
        if cli.loop_n.is_some() {
            return Err("--loop compiles to stdout only (no \":\" arguments or --output).".to_string());
        }
        // dart: each source appears once (`-` included) …
        let mut seen: std::collections::HashSet<&Path> = std::collections::HashSet::new();
        for (src, _) in &cli.pairs {
            if !seen.insert(src.as_path()) {
                return Err(format!("Duplicate source {:?}.", src.to_string_lossy()));
            }
        }
        // … and it keeps sources in a path-keyed map, so two spellings of one
        // file (`a.scss` and `./a.scss`, `dir/../a.scss`) coalesce into a
        // single compile whose destination is the later one.
        let cwd = std::env::current_dir().unwrap_or_default();
        let mut keys: Vec<PathBuf> = Vec::new();
        let mut kept: Vec<(PathBuf, PathBuf)> = Vec::new();
        for (src, dest) in std::mem::take(&mut cli.pairs) {
            let key = if src == Path::new("-") {
                src.clone()
            } else {
                normalize_path(&cwd.join(&src))
            };
            match keys.iter().position(|k| *k == key) {
                Some(i) => kept[i].1 = dest,
                None => {
                    keys.push(key);
                    kept.push((src, dest));
                }
            }
        }
        cli.pairs = kept;
    } else {
        // dart's positional grammar: `<input> [output]`, or just `[output]`
        // with `--stdin`. An INPUT of `-` is standard input, whatever the
        // final `--[no-]stdin` value; a `-` in the output position is a file
        // called `-`, as in dart.
        let max = if cli.stdin_flag { 1 } else { 2 };
        if cli.positionals.len() > max {
            return Err(if cli.stdin_flag {
                "Only one argument is allowed with --stdin.".to_string()
            } else {
                "Only two positional args may be passed.".to_string()
            });
        }
        let mut positionals = cli.positionals.iter();
        cli.entry = if cli.stdin_flag {
            Some(Entry::Stdin)
        } else {
            positionals.next().map(|p| {
                if p == "-" {
                    Entry::Stdin
                } else {
                    Entry::File(PathBuf::from(p))
                }
            })
        };
        if let Some(out) = positionals.next() {
            if cli.output.is_some() {
                return Err("--output requires a single input".to_string());
            }
            cli.output = Some(PathBuf::from(out));
        }
        if cli.output.is_some() && cli.loop_n.is_some() {
            return Err("--loop compiles to stdout only (no \":\" arguments or --output).".to_string());
        }
    }
    // A bare directory positional compiles in place (see `run`): file output,
    // never stdout.
    let entry_is_dir = matches!(&cli.entry, Some(Entry::File(p)) if p.is_dir());
    if cli.loop_n.is_some() && entry_is_dir {
        return Err(
            "--loop compiles to stdout only (no directories, \":\" arguments or --output).".to_string(),
        );
    }
    if cli.loop_n.is_some() && (cli.source_map == Some(true) || cli.embed_source_map || cli.embed_sources) {
        return Err(
            "--loop does not generate source maps (drop --source-map, --embed-source-map and --embed-sources)."
                .to_string(),
        );
    }
    // dart has TWO usage errors for `--update`, not one:
    // `--update is not allowed when printing to stdout.`, also exit 64. A run
    // with no destination has nothing whose mtime could be compared, so the
    // flag would silently do nothing — dart refuses rather than pretend.
    // Measured 2026-09-19: `sass --update t.scss` exits 64, and every shape
    // that HAS a destination is accepted (`t.scss out.css`, `t.scss:out.css`,
    // several pairs, even `t.scss:-`, a file named `-`).
    //
    // `to_stdout` is the same condition this CLI already computes for source
    // maps, and it is the right one: `-o` and a bare directory positional are
    // destinations too. Neither exists in dart, so neither has a dart answer
    // to copy — but both write files, which is what the rule is about.
    let to_stdout = cli.pairs.is_empty() && cli.output.is_none() && !entry_is_dir;
    if cli.update && to_stdout {
        return Err("--update is not allowed when printing to stdout.".to_string());
    }
    // And again for `--watch`: a watch with nowhere to write would recompile
    // on every save and print the whole stylesheet to the terminal each time.
    // dart refuses it with the same wording, exit 64 (measured 2026-09-20).
    if cli.watch && to_stdout {
        return Err("--watch is not allowed when printing to stdout.".to_string());
    }
    if to_stdout {
        // A stdout map can only be embedded, and its sources are always
        // absolute `file://` URLs.
        if cli.source_map_urls == Some(SourceMapUrls::Relative) {
            return Err("--source-map-urls=relative isn't allowed when printing to stdout.".to_string());
        }
        if !cli.embed_source_map {
            if cli.source_map == Some(true) {
                return Err("When printing to stdout, --source-map requires --embed-source-map.".to_string());
            }
            if cli.embed_sources {
                return Err(
                    "When printing to stdout, --embed-sources requires --embed-source-map.".to_string(),
                );
            }
            if cli.source_map_urls.is_some() {
                return Err(
                    "When printing to stdout, --source-map-urls requires --embed-source-map.".to_string(),
                );
            }
        }
    }
    Ok(Action::Run(cli))
}

/// Record an operand: a `source:destination` pair, or a positional argument.
fn push_operand(cli: &mut Cli, arg: &str) -> Result<(), String> {
    match split_pair(arg)? {
        Some(pair) => cli.pairs.push(pair),
        None => cli.positionals.push(arg.to_string()),
    }
    Ok(())
}

/// Is `s`'s colon at index 1 a Windows drive letter's, rather than the
/// separator of a `source:destination` pair?
///
/// Asked on EVERY platform, because dart asks it on every platform. Measured
/// against dart-sass 1.104.1 on macOS, where sasso gated the same rule behind
/// `cfg!(windows)` and so answered differently for the whole family (#172):
///
/// ```text
///   operand                  dart 1.104.1              sasso before
///   C:\in.scss               compiles to stdout        Error reading C:
///   C:\in.scss:C:\out.css    writes C:\out.css         may only contain one ":"
///   in.scss:C:\out.css       writes C:\out.css         may only contain one ":"
///   c:\in.scss:c:\out.css    writes c:\out.css         may only contain one ":"
///   a:b                      Error reading a:b         compiled a/ into b/
///   a:b:c                    Error reading a:b         may only contain one ":"
/// ```
///
/// The cost of parity is the `a:b` row: a POSIX directory named with one
/// letter can no longer be the source of a pair, because `a:` is read as a
/// drive. dart pays that cost too, and sasso already paid it on Windows — the
/// gate made one platform disagree with both.
///
/// A digit is not a drive letter: `1:\in.scss:out.css` splits at index 1 and
/// is the "one `:`" error in both.
fn is_drive_colon(s: &str, idx: usize) -> bool {
    idx == 1
        && s.as_bytes().first().is_some_and(u8::is_ascii_alphabetic)
        && s.as_bytes().get(1) == Some(&b':')
}

/// Split a dart-style `source:destination` argument at its separating colon,
/// or return `Ok(None)` for a plain path. The colon of a leading drive letter
/// (`C:\in.scss`) is part of the path, not a separator — see
/// [`is_drive_colon`].
fn split_pair(arg: &str) -> Result<Option<(PathBuf, PathBuf)>, String> {
    let mut from = 0;
    while let Some(off) = arg[from..].find(':') {
        let idx = from + off;
        if is_drive_colon(arg, idx) {
            from = idx + 1;
            continue;
        }
        let (src, dest) = (&arg[..idx], &arg[idx + 1..]);
        if src.is_empty() || dest.is_empty() {
            return Err(format!("expected <source>:<destination>, got {arg:?}"));
        }
        // dart: exactly one separator; the destination may only carry a drive
        // colon of its own (`C:\out.css`).
        let extra = if is_drive_colon(dest, 1) {
            dest[2..].contains(':')
        } else {
            dest.contains(':')
        };
        if extra {
            // `{arg}` in quotes, not `{arg:?}`: Debug escapes a backslash,
            // so the message for the operand this rule EXISTS for came out
            // as `"C:\\in.scss:out.css:x"`. dart and `cli.mjs` both print
            // the operand as the user typed it.
            return Err(format!("\"{arg}\" may only contain one \":\"."));
        }
        return Ok(Some((PathBuf::from(src), PathBuf::from(dest))));
    }
    Ok(None)
}

/// The drive-letter pair grammar, which had no case anywhere before #172 —
/// no `C:\` literal existed under `tests/`, and the rule was `cfg!`-gated, so
/// a POSIX run took the false branch and a Windows run had nothing to take.
/// Every expectation here is measured against dart-sass 1.104.1; the table in
/// [`is_drive_colon`] is the measurement.
#[cfg(test)]
mod split_pair_tests {
    use super::split_pair;
    use std::path::PathBuf;

    /// What `split_pair` said, in a shape a table can assert.
    fn split(arg: &str) -> Result<Option<(String, String)>, String> {
        split_pair(arg)
            .map(|o| o.map(|(a, b)| (a.to_string_lossy().into_owned(), b.to_string_lossy().into_owned())))
    }

    fn pair(a: &str, b: &str) -> Result<Option<(String, String)>, String> {
        Ok(Some((a.to_string(), b.to_string())))
    }

    #[test]
    fn a_drive_colon_is_part_of_the_path_on_every_platform() {
        // One pair, two drive colons.
        assert_eq!(
            split(r"C:\in.scss:C:\out.css"),
            pair(r"C:\in.scss", r"C:\out.css")
        );
        // One path, NOT a pair — the whole point of the rule.
        assert_eq!(split(r"C:\in.scss"), Ok(None));
        // The destination carries the only drive.
        assert_eq!(split(r"in.scss:C:\out.css"), pair("in.scss", r"C:\out.css"));
        // A lowercase drive is a drive.
        assert_eq!(
            split(r"c:\in.scss:c:\out.css"),
            pair(r"c:\in.scss", r"c:\out.css")
        );
        // A separator after the colon is not required: `C:in.scss` is
        // drive-relative, and dart reads it as one path too.
        assert_eq!(split("C:in.scss"), Ok(None));
    }

    #[test]
    fn a_second_separator_is_still_an_error() {
        let err = |a: &str| Err(format!("\"{a}\" may only contain one \":\"."));
        assert_eq!(split(r"C:\in.scss:out.css:x"), err(r"C:\in.scss:out.css:x"));
        assert_eq!(split("in.scss:out.css:x"), err("in.scss:out.css:x"));
        // A digit is not a drive letter, so this splits at index 1 and the
        // destination `\in.scss:out.css` carries the extra colon.
        assert_eq!(split(r"1:\in.scss:out.css"), err(r"1:\in.scss:out.css"));
    }

    #[test]
    fn a_one_letter_source_is_a_drive_not_a_pair() {
        // The cost of parity, pinned so it cannot regress silently: `a:b` was
        // a working POSIX pair before #172 and is one path now, because `a:`
        // is a drive. dart-sass 1.104.1 answers `Error reading a:b`.
        assert_eq!(split("a:b"), Ok(None));
        // Two letters is not a drive, so this stays a pair.
        assert_eq!(split("ab:b"), pair("ab", "b"));
        // Past the skipped drive colon, the NEXT colon separates: dart
        // answers `Error reading a:b`, naming `a:b` as the source.
        assert_eq!(split("a:b:c"), pair("a:b", "c"));
    }

    #[test]
    fn an_ordinary_pair_is_untouched() {
        assert_eq!(split("in.scss:out.css"), pair("in.scss", "out.css"));
        assert_eq!(split("src:css"), pair("src", "css"));
        assert_eq!(split("in.scss"), Ok(None));
        assert_eq!(
            split("/abs/in.scss:/abs/out.css"),
            pair("/abs/in.scss", "/abs/out.css")
        );
    }

    /// `PathBuf` round-trips the spellings above without normalising them —
    /// the backslashes are data on POSIX, and this asserts the assertions.
    #[test]
    fn the_table_above_is_comparing_what_it_thinks() {
        assert_eq!(PathBuf::from(r"C:\out.css").to_string_lossy(), r"C:\out.css");
    }
}

/// Report a usage error the way `parse_args` failures are reported.
fn usage_error(msg: &str) -> ExitCode {
    eprintln!("error: {msg}\n");
    eprint!("{USAGE}");
    ExitCode::from(EXIT_USAGE)
}

fn parse_source_map_urls(s: &str) -> Result<SourceMapUrls, String> {
    match s {
        "relative" => Ok(SourceMapUrls::Relative),
        "absolute" => Ok(SourceMapUrls::Absolute),
        other => Err(format!(
            "unknown --source-map-urls {other:?} (expected relative or absolute)"
        )),
    }
}

fn parse_loop(s: &str) -> Result<u32, String> {
    match s.parse::<u32>() {
        Ok(n) if n >= 1 => Ok(n),
        _ => Err(format!("--loop expects a positive integer (got {s:?})")),
    }
}

fn parse_jobs(s: &str) -> Result<usize, String> {
    match s.parse::<usize>() {
        Ok(n) if n >= 1 => Ok(n),
        _ => Err(format!("--jobs expects a positive integer (got {s:?})")),
    }
}

fn parse_style(s: &str) -> Result<OutputStyle, String> {
    match s {
        "expanded" => Ok(OutputStyle::Expanded),
        "compressed" => Ok(OutputStyle::Compressed),
        other => Err(format!(
            "unknown style {other:?} (expected expanded or compressed)"
        )),
    }
}

// ---------------------------------------------------------------------------
// Compile units
// ---------------------------------------------------------------------------

/// Where a unit's source text comes from.
#[derive(Clone)]
enum Source {
    /// Already read (standard input).
    Text(String),
    /// Read from this file when the unit is compiled.
    File(PathBuf),
    /// Standard input was not valid UTF-8: a compile-class failure that gets
    /// the same reporting (error stylesheet, stale-output cleanup) as a file's.
    InvalidUtf8,
}

/// Where a unit's CSS goes.
enum Target {
    Stdout,
    File(PathBuf),
}

/// One stylesheet to compile. `url` is the path as it appears in diagnostics
/// (`-` for stdin, matching dart-sass).
struct Unit {
    source: Source,
    url: String,
    syntax: Syntax,
    target: Target,
}

impl Unit {
    /// The entry's own file, when it has one. The importer never sees it — the
    /// entry is read directly — so `--update` stats it separately from the
    /// files the compile pulled in. A stdin unit has no path, and rather than
    /// invent an answer for it `--update` with `--stdin` is refused in
    /// `parse_args`, as dart refuses it.
    fn source_path(&self) -> Option<&Path> {
        match &self.source {
            Source::File(p) => Some(p.as_path()),
            Source::Text(_) | Source::InvalidUtf8 => None,
        }
    }
}

/// Settings shared by every unit (read-only across worker threads).
struct Shared {
    /// `-I` directories. Each unit builds its own `FsImporter` from them: the
    /// importer's dependency record (`--quiet-deps`) is per compilation, as in
    /// dart — the same file can be a dependency of one entry and not another.
    load_paths: Vec<PathBuf>,
    style: OutputStyle,
    unicode: bool,
    dart_sass_2: bool,
    charset: bool,
    quiet: bool,
    quiet_deps: bool,
    update: bool,
    /// `--silence-deprecation` ids, applied inside the compiler beside
    /// `--quiet-deps` rather than in the warn handler. Dropping the warning
    /// further out still lets it reach the per-id cap, so the run ends
    /// reporting "N repetitive deprecation warnings omitted" for exactly the
    /// ones the caller asked not to hear about; dart prints nothing there.
    silenced: Vec<String>,
    no_css: bool,
    embed_sources: bool,
    embed_source_map: bool,
    source_map_urls: SourceMapUrls,
    /// Generate a source map for file targets (dart default: yes).
    file_source_map: bool,
    /// `--watch` is running. Only the narration cares: the flag's behaviour
    /// lives in `run_watch`, but the line dart prints per written file is
    /// emitted from the unit that wrote it, like `--update`'s.
    watch: bool,
    /// This compile is the speculative one at the head of a burst (see
    /// `watch.rs`). The likeliest cause of a FAILURE here is a file still
    /// being written, so it reports nothing and leaves the output exactly as
    /// it was — no error stylesheet, no removal — and the authoritative run
    /// that always follows does both.
    ///
    /// A SUCCESS still writes, and deliberately: that write is the whole
    /// latency win, and it is what puts CSS on disk in 13 ms rather than 50.
    /// It can be wrong — the save may not have finished — which is why the
    /// authoritative run is guaranteed and why `--update`'s freshness check
    /// is off for every run after the first (see `run_watch`).
    provisional: bool,
    /// Write an error stylesheet to a file target on failure (dart default:
    /// yes). Off means the opposite side effect: a stale output is REMOVED.
    file_error_css: bool,
    /// Print an error stylesheet to stdout on failure (`--error-css`, explicit).
    stdout_error_css: bool,
    /// Every file this WATCH has read as a stylesheet, across all rounds,
    /// already reduced to the key `aliases_a_source` compares by. Empty for a
    /// one-shot run, and empty on a watch's first compile.
    ///
    /// `finish_compile_error` needs it because a failure reports no
    /// dependencies at all: once `_v.scss` is deleted, `attempted_paths()`
    /// has no record that it was ever one, and the guard that refuses to
    /// write an error stylesheet over a source has nothing to compare the
    /// output against. The npm CLI survives this by keeping its `known` set
    /// across a failure; this is the same memory (#177).
    ///
    /// REDUCED WHEN ADDED, and a set rather than a list, because the guard
    /// runs per unit per round while this grows for the life of the watch.
    /// Canonicalising it on every comparison cost 9.5 ms per unit per round
    /// at 500 files and 38.9 ms at 2000 — a directory watch paid that once
    /// per unit (measured 2026-09-25). A lookup costs nothing and touches no
    /// filesystem.
    ///
    /// Behind an `Arc` so a round's `Shared` shares it rather than copying it.
    /// Cloning the set was 11.8 us at 500 keys and 45.8 us at 2000, once per
    /// round — not a practical cost, but it is O(history) work in a design
    /// whose point is that the history stops costing anything, and the handle
    /// makes it nothing.
    ///
    /// Each file contributes TWO keys: its own name, and what it ultimately
    /// names if it is a symlink. A dependency read through `_v.scss ->
    /// real_v.scss` is remembered under both, so deleting `real_v.scss` is
    /// still recognised — the output link resolves to the target, and the
    /// importer only ever reported the link.
    watch_known: Arc<BTreeSet<PathBuf>>,
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Status {
    Ok,
    /// A parse/eval error (or invalid UTF-8 input): exit 65.
    CompileError,
    /// The input could not be read or the output not written: exit 66.
    IoError,
}

/// What one unit produced. Diagnostics are buffered so parallel workers can
/// still be reported in command-line order.
struct Outcome {
    stderr: String,
    stdout: String,
    status: Status,
    /// Every file this compile read, the entry included, each paired with
    /// what it looked like WHEN IT WAS READ — what `--watch` follows.
    /// Collected from the same `RecordingImporter` `--update` already uses,
    /// so the two flags cannot disagree about what a stylesheet depends on.
    loaded: Vec<(PathBuf, watch::Stamp)>,
    /// The `@use`/`@import` urls that resolved to nothing, so `--watch` can
    /// follow the directories they WOULD have been found in.
    unresolved: Vec<String>,
    /// Outputs this compile CREATED or REMOVED — not merely overwrote.
    ///
    /// Only those move their directory's mtime, and that is the difference
    /// `--watch` needs: a directory we disturbed has to be re-stamped or the
    /// watch answers its own write, and a directory we only wrote an
    /// existing file into must NOT be, or a dependency arriving there while
    /// the compile ran is absorbed. In the ordinary `main.scss`/`main.css`
    /// layout those are the same directory, so "did we write into it" is
    /// the wrong question and "did we change what is in it" is the right
    /// one.
    disturbed: Vec<PathBuf>,
    /// True when `--watch` saw the output alias a source of this compile
    /// (so it was left untouched, and its symlink target must enter
    /// `watch_known` before the target can be deleted).
    aliased_source: bool,
}

impl Outcome {
    fn failed(status: Status, stderr: String) -> Self {
        Outcome {
            stderr,
            stdout: String::new(),
            status,
            loaded: Vec::new(),
            unresolved: Vec::new(),
            disturbed: Vec::new(),
            aliased_source: false,
        }
    }
}

/// Infer a file's syntax from its extension (`--indented` forces `.sass`).
/// Exact lowercase suffixes, like dart's `Syntax.forPath`: `input.CSS` or
/// `input.SASS` is SCSS.
fn syntax_for(path: &Path, indented: bool) -> Syntax {
    if indented {
        return Syntax::Sass;
    }
    match path.extension().and_then(|e| e.to_str()) {
        Some("sass") => Syntax::Sass,
        Some("css") => Syntax::Css,
        _ => Syntax::Scss,
    }
}

/// Whether directory mode compiles this file: a `.scss`/`.sass`/`.css` (exact
/// lowercase suffix) whose name does not start with `_` (a partial), like
/// dart-sass.
fn is_compilable(path: &Path) -> bool {
    let name = match path.file_name().and_then(|n| n.to_str()) {
        Some(n) => n,
        None => return false,
    };
    // Exact lowercase suffixes, like dart's `_isEntrypoint`: `UPPER.SCSS` is
    // skipped.
    !name.starts_with('_')
        && matches!(
            path.extension().and_then(|e| e.to_str()),
            Some("scss" | "sass" | "css")
        )
}

/// Expand a `dir:outdir` pair into one unit per compilable file under `src`
/// (recursively), mirroring the tree under `dest` with a `.css` extension.
/// Files are visited in sorted order so output is deterministic. Symlinked
/// directories are followed (as dart does), but each directory is visited once
/// by canonical identity, so a symlink cycle cannot loop or duplicate output.
fn expand_dir(src: &Path, dest: &Path, indented: bool, units: &mut Vec<Unit>) -> Result<(), String> {
    let mut files = Vec::new();
    let mut seen: std::collections::HashSet<PathBuf> = std::collections::HashSet::new();
    seen.insert(std::fs::canonicalize(src).unwrap_or_else(|_| src.to_path_buf()));
    let mut stack = vec![src.to_path_buf()];
    while let Some(dir) = stack.pop() {
        let entries = std::fs::read_dir(&dir)
            .map_err(|_| format!("Error reading {}: Cannot open file.", dir.display()))?;
        let mut paths: Vec<PathBuf> = Vec::new();
        for entry in entries {
            let entry = entry.map_err(|_| format!("Error reading {}: Cannot open file.", dir.display()))?;
            paths.push(entry.path());
        }
        // `read_dir` order is unspecified; sort so that, of two names for the
        // same directory (symlinks), the same one is mirrored every run.
        paths.sort();
        for path in paths {
            if path.is_dir() {
                let identity = std::fs::canonicalize(&path).unwrap_or_else(|_| path.clone());
                if seen.insert(identity) {
                    stack.push(path);
                }
            } else if is_compilable(&path) {
                files.push(path);
            }
        }
    }
    files.sort();
    let cwd = std::env::current_dir().unwrap_or_default();
    let key = |p: &Path| path_key_in(pathstyle::HOST, &normalize_path(&cwd.join(p)));
    // Keyed ONCE, outside the loop: `path_key_in` lower-cases and reallocates
    // on Windows, and the destination does not change between files.
    let src_key = key(src);
    let dest_key = key(dest);
    // dart-sass 1.104.1 skips every source file INSIDE the output directory
    // when that directory is nested in the source tree: `.:css` run twice
    // would otherwise mirror `css/` into `css/css/`. Nesting is strict — a
    // destination EQUAL to the source is not nested, so `sasso dir` (which is
    // `dir:dir`) still compiles every file — and it is the destination that
    // counts, not an intermediate directory: `.:css/deep` skips only what is
    // under `css/deep`, and still compiles `css/stale.scss`.
    let nested = dest_nested_in_src(&src_key, &dest_key);
    for path in files {
        let rel = path.strip_prefix(src).unwrap_or(&path).with_extension("css");
        let out = dest.join(rel);
        // Two keyings per file — the file and its destination — which is what
        // this loop cost before these rules were named.
        let path_key = key(&path);
        if nested && key_inside(&dest_key, &path_key) {
            continue;
        }
        // dart skips a CSS file whose destination is itself (`sasso dir`, or
        // `dir:dir`, with a `plain.css` inside): it would only be rewritten in
        // place.
        if key(&out) == path_key {
            continue;
        }
        units.push(Unit {
            url: path.to_string_lossy().into_owned(),
            syntax: syntax_for(&path, indented),
            source: Source::File(path),
            target: Target::File(out),
        });
    }
    Ok(())
}

fn run(cli: Cli) -> ExitCode {
    // Gather the units. `--stdin` or the positional input is a single stdout
    // unit (redirected to a file by `-o` / a second positional); every `in:out`
    // pair is a file unit (a directory pair expands to one per file). Relative
    // imports resolve against the CONTAINING file's directory (the evaluator's
    // current_file_dir), like dart — the input's directory is deliberately NOT
    // an implicit load path.
    let mut units: Vec<Unit> = Vec::new();
    // Standard input is read at most once, however many units name it.
    let mut stdin_cache: Option<Source> = None;
    let stdin_syntax = if cli.indented { Syntax::Sass } else { Syntax::Scss };
    let mut dir_entry = false;
    if let Some(out) = &cli.output {
        if out.is_dir() {
            return usage_error(&format!(
                "Directory {:?} may not be a positional arg.",
                out.to_string_lossy()
            ));
        }
    }
    match &cli.entry {
        Some(Entry::Stdin) => match stdin_source(&mut stdin_cache) {
            Ok(source) => units.push(Unit {
                source,
                url: "-".to_string(),
                syntax: stdin_syntax,
                target: Target::Stdout,
            }),
            Err(code) => return code,
        },
        // dart: a bare directory compiles in place (`sass dir` is `dir:dir`);
        // with an output it may not be a positional argument.
        Some(Entry::File(path)) if path.is_dir() => {
            if cli.output.is_some() {
                return usage_error(&format!(
                    "Directory {:?} may not be a positional arg.",
                    path.to_string_lossy()
                ));
            }
            if let Err(msg) = expand_dir(path, path, cli.indented, &mut units) {
                eprintln!("{msg}");
                return ExitCode::from(EXIT_IO);
            }
            dir_entry = true;
        }
        Some(Entry::File(path)) => units.push(Unit {
            url: path.to_string_lossy().into_owned(),
            syntax: syntax_for(path, cli.indented),
            source: Source::File(path.clone()),
            target: Target::Stdout,
        }),
        None => {}
    }
    for (src, dest) in &cli.pairs {
        if src == Path::new("-") {
            // `-:out.css`: standard input to a file, alongside other pairs.
            match stdin_source(&mut stdin_cache) {
                Ok(source) => units.push(Unit {
                    source,
                    url: "-".to_string(),
                    syntax: stdin_syntax,
                    target: Target::File(dest.clone()),
                }),
                Err(code) => return code,
            }
        } else if src.is_dir() {
            if let Err(msg) = expand_dir(src, dest, cli.indented, &mut units) {
                eprintln!("{msg}");
                return ExitCode::from(EXIT_IO);
            }
        } else {
            units.push(Unit {
                url: src.to_string_lossy().into_owned(),
                syntax: syntax_for(src, cli.indented),
                source: Source::File(src.clone()),
                target: Target::File(dest.clone()),
            });
        }
    }
    // dart keeps every source — explicit pairs and directory-expanded files
    // alike — in one path-keyed map, so a file named twice (`src:out` plus
    // `src/a.scss:a.css`) compiles once, to the destination named last.
    let units = {
        let cwd = std::env::current_dir().unwrap_or_default();
        let mut keys: Vec<PathBuf> = Vec::new();
        let mut kept: Vec<Unit> = Vec::new();
        for mut unit in units {
            let key = match &unit.source {
                Source::File(path) => path_key(&normalize_path(&cwd.join(path))),
                Source::Text(_) | Source::InvalidUtf8 => PathBuf::from("-"),
            };
            // A stdin unit's `-` is not a path and is left alone; every other
            // unit's display path is decided here rather than taken from the
            // command line (#151).
            if let Some(path) = unit.source_path() {
                let url = entry_display_url(&cwd, path);
                unit.url = url;
            }
            match keys.iter().position(|k| *k == key) {
                Some(i) => kept[i].target = unit.target,
                None => {
                    keys.push(key);
                    kept.push(unit);
                }
            }
        }
        kept
    };
    let mut units = units;
    if let Some(output) = &cli.output {
        // `parse_args` guarantees a single stdout unit here; redirect it.
        if let Some(unit) = units.first_mut() {
            unit.target = Target::File(output.clone());
        }
    }
    if units.is_empty() {
        if cli.pairs.is_empty() && !dir_entry {
            return usage_error("no input file (pass a path, an <in>:<out> pair, or --stdin)");
        }
        return ExitCode::SUCCESS;
    }

    let shared = Shared {
        // A one-shot run has read nothing before; `run_watch` fills this in
        // per round.
        watch_known: Arc::new(BTreeSet::new()),
        load_paths: cli.load_paths.clone(),
        style: cli.style,
        unicode: !cli.no_unicode,
        dart_sass_2: cli.dart_sass_2,
        charset: cli.charset,
        quiet: cli.quiet,
        quiet_deps: cli.quiet_deps,
        update: cli.update,
        silenced: cli.silenced.clone(),
        no_css: cli.no_css,
        embed_sources: cli.embed_sources,
        embed_source_map: cli.embed_source_map,
        source_map_urls: cli.source_map_urls.unwrap_or(SourceMapUrls::Relative),
        // dart: source maps default ON when writing to a file; an explicit
        // `--embed-source-map` implies one.
        file_source_map: cli.source_map.unwrap_or(true) || cli.embed_source_map,
        watch: cli.watch,
        provisional: false,
        file_error_css: cli.error_css.unwrap_or(true),
        stdout_error_css: cli.error_css == Some(true),
    };

    // Throughput mode: recompile the whole input set in-process N times, timing
    // only the compile calls (sources are read once), and report ms/compile +
    // compiles/sec to stderr. The CSS is still emitted once unless `--no-css`.
    if let Some(n) = cli.loop_n {
        return run_loop(&units, &shared, n);
    }

    let jobs = cli.jobs.unwrap_or_else(|| default_jobs(units.len()));
    if cli.watch {
        return run_watch(&units, &shared, jobs, cli.stop_on_error);
    }
    let outcomes = compile_all(&units, &shared, jobs, cli.stop_on_error);

    // Report in command-line order: each unit's diagnostics, then its CSS.
    let mut worst = Status::Ok;
    {
        use std::io::Write;
        let mut stdout = std::io::stdout().lock();
        let mut stderr = std::io::stderr().lock();
        // dart separates one unit's diagnostics from the next with a blank
        // line; a warning block already ends in one, an error does not.
        let mut stderr_ends_blank = true;
        // A consumer that closed the pipe early is not an error (dart exits 0
        // too, as does every Unix filter); any other stdout failure is.
        let mut stdout_ok = true;
        for outcome in outcomes.into_iter().flatten() {
            worst = worse(worst, outcome.status);
            if !outcome.stderr.is_empty() {
                if !stderr_ends_blank {
                    let _ = stderr.write_all(b"\n");
                }
                let _ = stderr.write_all(outcome.stderr.as_bytes());
                stderr_ends_blank = outcome.stderr.ends_with("\n\n");
            }
            if stdout_ok && !outcome.stdout.is_empty() {
                if let Err(e) = stdout.write_all(outcome.stdout.as_bytes()) {
                    stdout_ok = false;
                    if e.kind() != std::io::ErrorKind::BrokenPipe {
                        let _ = writeln!(stderr, "error: cannot write to stdout: {e}");
                        worst = Status::IoError;
                    }
                }
            }
        }
        if stdout_ok {
            if let Err(e) = stdout.flush() {
                if e.kind() != std::io::ErrorKind::BrokenPipe {
                    let _ = writeln!(stderr, "error: cannot write to stdout: {e}");
                    worst = Status::IoError;
                }
            }
        }
    }
    match worst {
        Status::Ok => ExitCode::SUCCESS,
        Status::CompileError => ExitCode::from(EXIT_COMPILE),
        Status::IoError => ExitCode::from(EXIT_IO),
    }
}

/// The more severe of two statuses (I/O error > compile error > ok).
fn worse(a: Status, b: Status) -> Status {
    match (a, b) {
        (Status::IoError, _) | (_, Status::IoError) => Status::IoError,
        (Status::CompileError, _) | (_, Status::CompileError) => Status::CompileError,
        _ => Status::Ok,
    }
}

/// Compile every unit, up to `jobs` at a time, returning one slot per unit in
/// input order. A slot is `None` when `stop_on_error` skipped the unit.
// Generic over how the units are held so `--watch` can compile a SUBSET — the
// ones a change calls for — without copying a `Unit`, which owns its source.
fn compile_all<U: Borrow<Unit> + Sync>(
    units: &[U],
    shared: &Shared,
    jobs: usize,
    stop_on_error: bool,
) -> Vec<Option<Outcome>> {
    let n = units.len();
    if jobs <= 1 || n <= 1 {
        let mut results = Vec::with_capacity(n);
        for unit in units {
            let outcome = compile_unit(unit.borrow(), shared);
            let failed = outcome.status != Status::Ok;
            results.push(Some(outcome));
            if failed && stop_on_error {
                break;
            }
        }
        results.resize_with(n, || None);
        return results;
    }
    // A shared counter hands out the next unit; each worker stores its result
    // in that unit's slot, so ordering is recovered without a channel.
    let next = AtomicUsize::new(0);
    let failed = AtomicBool::new(false);
    let slots: Vec<Mutex<Option<Outcome>>> = (0..n).map(|_| Mutex::new(None)).collect();
    std::thread::scope(|scope| {
        for _ in 0..jobs.min(n) {
            let worker = std::thread::Builder::new().stack_size(WORKER_STACK);
            // `scope.spawn` with a stack size: it panics the same way if the
            // thread cannot start.
            worker
                .spawn_scoped(scope, || {
                    ON_WORKER.with(|w| w.set(true));
                    loop {
                        if stop_on_error && failed.load(Ordering::Relaxed) {
                            break;
                        }
                        let i = next.fetch_add(1, Ordering::Relaxed);
                        if i >= n {
                            break;
                        }
                        // Re-check after claiming: a failure another worker reported
                        // between the check above and the claim must not start this
                        // unit either (its slot stays `None`, "not run").
                        if stop_on_error && failed.load(Ordering::Relaxed) {
                            break;
                        }
                        let outcome = compile_unit(units[i].borrow(), shared);
                        if outcome.status != Status::Ok {
                            failed.store(true, Ordering::Relaxed);
                        }
                        *slots[i].lock().unwrap_or_else(|p| p.into_inner()) = Some(outcome);
                    }
                })
                .expect("failed to spawn thread");
        }
    });
    slots
        .into_iter()
        .map(|slot| slot.into_inner().unwrap_or_else(|p| p.into_inner()))
        .collect()
}

/// Read a unit's source text, or the outcome that reports why it could not be.
// Boxed: `Outcome` grew past clippy's `result_large_err` threshold when it
// started carrying what a compile loaded and disturbed for `--watch`. One
// allocation per FAILED read, which is a path that is already doing I/O.
fn read_source<'u>(unit: &'u Unit) -> Result<Cow<'u, str>, Box<Outcome>> {
    match &unit.source {
        Source::Text(s) => Ok(Cow::Borrowed(s.as_str())),
        Source::InvalidUtf8 => Err(Box::new(Outcome::failed(
            Status::CompileError,
            "Error: Invalid UTF-8.\n".to_string(),
        ))),
        Source::File(path) => match std::fs::read_to_string(path) {
            Ok(s) => Ok(Cow::Owned(s)),
            Err(e) if is_invalid_utf8(&e) => Err(Box::new(Outcome::failed(
                Status::CompileError,
                "Error: Invalid UTF-8.\n".to_string(),
            ))),
            Err(_) => Err(Box::new(Outcome::failed(
                Status::IoError,
                format!("Error reading {}: Cannot open file.\n", path.display()),
            ))),
        },
    }
}

/// An [`Importer`] that delegates to [`FsImporter`] and remembers every file
/// it loaded.
///
/// `--update` has to compare the output against the entry AND everything the
/// entry pulls in; editing a partial with the entry untouched is the common
/// case on an `@import`-heavy tree, and comparing the entry alone leaves stale
/// CSS on disk saying nothing (#133, fixed the same way in the npm CLI).
///
/// The list cannot come from `FsImporter::dependencies`: that set exists for
/// `--quiet-deps` and deliberately holds only files reached THROUGH A LOAD
/// PATH, so a tree with no `-I` — Lichess's, for one — records nothing at all.
/// Nor from the source map's `sources`, which would mean generating a map
/// under `--no-source-map` just to learn the file list.
///
/// `RefCell`, not a lock: each unit builds its own importer, so nothing here
/// is shared between the pool's threads.
struct RecordingImporter {
    inner: FsImporter,
    loaded: RefCell<Vec<String>>,
    /// Urls that resolved to nothing. `--watch` needs them: a dependency
    /// that does not exist YET has no path to follow, and the directory it
    /// would live in is not in `loaded` either — so without this, creating
    /// `sub/_new.scss` for an `@use "sub/new"` that has been failing since
    /// startup changes nothing anybody is looking at.
    unresolved: RefCell<Vec<String>>,
    /// What each loaded file looked like at the moment it was read — see
    /// [`RecordingImporter::loaded_stamps`].
    read_stamps: RefCell<Vec<(PathBuf, watch::Stamp)>>,
}

impl RecordingImporter {
    fn new(load_paths: Vec<PathBuf>) -> Self {
        RecordingImporter {
            inner: FsImporter::new(load_paths),
            loaded: RefCell::new(Vec::new()),
            unresolved: RefCell::new(Vec::new()),
            read_stamps: RefCell::new(Vec::new()),
        }
    }

    /// The wrapped importer's `--quiet-deps` provenance set. Different thing
    /// from `loaded_paths`: this one holds only what came through a load path,
    /// which is what dart's rule is about.
    fn dependencies(&self) -> sasso::DependencySet {
        self.inner.dependencies()
    }

    /// The files loaded so far, as filesystem paths. A canonical URL that is
    /// not a `file:` URL has no path to stat and is dropped by the caller's
    /// freshness test, which treats an unknowable input as "not fresh".
    fn loaded_paths(&self) -> Vec<PathBuf> {
        self.loaded
            .borrow()
            .iter()
            .filter_map(|u| url_to_path(u))
            .collect()
    }

    /// The same files, each paired with what it looked like WHEN IT WAS
    /// READ. `--watch` needs that rather than the state afterwards: a file
    /// this compile is meeting for the first time has no earlier stamp to
    /// keep, so taking one after the compile records a save that landed
    /// during it as the baseline and nothing ever compiles it. Measured
    /// before this, saving 300 ms into a 680 ms first compile: 3 of 5 lost.
    fn loaded_stamps(&self) -> Vec<(PathBuf, watch::Stamp)> {
        self.read_stamps.borrow().clone()
    }

    /// Every file this compile ATTEMPTED to load, read or not.
    ///
    /// `loaded_paths` is the successful half and is what `--update`
    /// compares mtimes against. This is the half `--watch` needs when it
    /// asks "would writing here destroy something we touched": a
    /// dependency that exists and failed to load — bad permissions,
    /// invalid UTF-8 — is not a dependency, and overwriting it with error
    /// CSS is still destroying the user's file.
    fn attempted_paths(&self) -> Vec<PathBuf> {
        self.read_stamps.borrow().iter().map(|(p, _)| p.clone()).collect()
    }

    /// The urls this compile could not resolve, as written in the `@use` or
    /// `@import`. Relative, so the caller pairs them with the directories
    /// they were searched for in.
    fn unresolved_urls(&self) -> Vec<String> {
        self.unresolved.borrow().clone()
    }
}

impl sasso::Importer for RecordingImporter {
    fn canonicalize(
        &self,
        url: &str,
        ctx: &sasso::CanonicalizeContext<'_>,
    ) -> Result<Option<sasso::CanonicalUrl>, sasso::ImporterError> {
        let out = self.inner.canonicalize(url, ctx)?;
        if out.is_none() {
            self.unresolved.borrow_mut().push(url.to_string());
        }
        Ok(out)
    }

    fn load(
        &self,
        canonical: &sasso::CanonicalUrl,
    ) -> Result<Option<sasso::ImporterResult>, sasso::ImporterError> {
        // BEFORE the read, not after: a save that lands while the file is
        // being read then differs from this stamp and is seen. The other
        // order would absorb it.
        let before = url_to_path(canonical.as_str()).map(|p| {
            let stamp = watch::Stamp::of(&p);
            (p, stamp)
        });
        // Recorded BEFORE the load is even attempted, and whatever it
        // answers. Three outcomes, and only one of them is a dependency:
        //
        //   Ok(Some) the file was read — a dependency, and followed
        //   Ok(None) it vanished between `canonicalize` and here. The
        //            importer's own comment calls that a miss, and the url
        //            never reaches `unresolved` either, because
        //            canonicalizing it SUCCEEDED
        //   Err      it is there and cannot be read: permissions, or
        //            invalid UTF-8
        //
        // The last two are not dependencies and must still be FOLLOWED, or
        // the file and its directory are watched by nobody and the fix
        // reaches nothing. Measured for the third: `chmod 000` a dependency,
        // and `chmod 644` afterwards was NEVER SEEN — the `?` returned
        // before the stamp was taken.
        if let Some(pair) = before {
            self.read_stamps.borrow_mut().push(pair);
        }
        let out = self.inner.load(canonical)?;
        if out.is_some() {
            self.loaded.borrow_mut().push(canonical.as_str().to_string());
        }
        Ok(out)
    }
}

/// One spelling for a watched directory, whatever it was written as.
///
/// The paths reaching the snapshot come from two places with different
/// habits — the command line, which says `out.css`, and the importer, which
/// says `/work/out.css` — and a set that holds both thinks they are two
/// directories.
fn dirs_key(p: &Path) -> PathBuf {
    let cwd = std::env::current_dir().unwrap_or_default();
    sasso::__private::canonicalize_fs_path(&normalize_path(&cwd.join(p)))
}

/// How many hops to follow before deciding the chain does not end.
///
/// Has to reach the deepest chain any supported platform will resolve, or the
/// guard goes blind on a chain the OS is perfectly happy to write through:
///
/// ```text
///   macOS     32  (SYMLOOP_MAX)
///   Linux     40  (MAXSYMLINKS)
///   Windows   63  (reparse points per path, per Microsoft's docs)
/// ```
///
/// One past the deepest of those, so it is inside the walk with a hop to
/// spare. This is a CEILING, not a cost: the walk stops as soon as the chain
/// ends, so an ordinary one-link output still costs one `read_link`. Only a
/// cycle pays the full count, once per unit per round.
///
/// A chain of exactly this many still resolves, so the hop AFTER it is what
/// marks a cycle — see the tail of [`link_destination`].
///
/// DERIVED, where a `const` assertion used to compare two literals. It was 40
/// — Linux's figure — which left a 41-to-63-hop chain resolvable on Windows
/// and unnameable here (r4109839508), and deriving it makes that
/// unrepresentable rather than merely detected.
///
/// The relation that MATTERS is `>=`, not the `>` the assertion checked: the
/// loop runs this many times and the tail asks once more, so a chain of
/// exactly this many links resolves. `DEEPEST_PLATFORM_CHAIN` alone would
/// therefore do, and measured, lowering the `+ 1` away is the one mutation the
/// sweep cannot kill — it changes no behaviour any platform can reach. The
/// extra hop is slack, so the assertion guarded something stricter than
/// anything needs, while the relation the tests do pin (a
/// `DEEPEST_PLATFORM_CHAIN`-link chain names its target) is the real one.
///
/// Dropping it also fixes the MSRV build: 1.74's dead-code pass does not count
/// a reference made from inside an anonymous `const _`, so
/// `DEEPEST_PLATFORM_CHAIN` — named only there and in the tests, which
/// `cargo check --lib --bins` does not compile — was `dead_code`, and CI runs
/// every job with `-D warnings`.
const MAX_LINK_HOPS: usize = DEEPEST_PLATFORM_CHAIN + 1;

/// The deepest chain any supported platform resolves. See [`MAX_LINK_HOPS`].
///
/// The `allow` is for the MSRV: rustc 1.74 does not count the `const`
/// assertion below as a use, and reports this as dead under `-D warnings`.
/// Current compilers do count it.
#[allow(dead_code)]
const DEEPEST_PLATFORM_CHAIN: usize = 63;

/// What `start` ultimately names, following the symlink chain as far as it
/// goes. `None` for a cycle.
///
/// Unlike `canonicalize`, the END need not exist: that is the whole point,
/// because the file this is asked about has just been deleted. Each hop is
/// resolved against its own link's directory, CANONICALLY — a relative target
/// is read by the filesystem after it has followed symlinks in the parent, so
/// resolving lexically would name a different directory (#177, r4100984799).
///
/// Following the whole chain rather than one hop matters for the same reason:
/// `out.css -> middle.scss -> _v.scss` writes through to `_v.scss`, and one
/// hop stops at `middle.scss`, which is nothing any compile read
/// (r4100984752).
fn link_destination(start: &Path) -> Option<PathBuf> {
    let mut cur = start.to_path_buf();
    for _ in 0..MAX_LINK_HOPS {
        // Not a link, or not there at all: this is the name it settles on.
        let Ok(target) = std::fs::read_link(&cur) else {
            return Some(cur);
        };
        // Joined LEXICALLY, and that is enough — which it was not when this
        // was written. Resolving each holder here was load-bearing until
        // `resolved_dir_key` began canonicalizing the RAW parent
        // (r4109667582); that subsumed it, because `read_link` above is the
        // OS resolving `cur` physically whatever its spelling, and the final
        // key is resolved at the end. Tried removing it against every shape
        // in `cli_dart_compat`'s watch cases plus a run where the whole
        // directory is deleted: no behaviour changed, and the mutation sweep
        // said so first by leaving this line as its one survivor.
        //
        // An absolute target replaces the holder, which `join` already does.
        let holder = cur.parent().map_or_else(PathBuf::new, Path::to_path_buf);
        cur = holder.join(target);
    }
    // `MAX_LINK_HOPS` links have been followed, and the chain may have ENDED
    // exactly there — Linux resolves a 40-link chain and refuses only the
    // 41st, so returning `None` here would leave the guard blind to a real
    // target at the boundary. Measured before this: a 39-link chain named its
    // target, a 40-link chain named nothing.
    //
    // So ask once more, and answer by whether what we landed on is itself a
    // link: if it is not, the chain ended and this is the name; if it is,
    // the chain is longer than anything resolves, or a cycle.
    std::fs::read_link(&cur).err().map(|_| cur)
}

/// [`resolved_dir_key`] must agree with the filesystem, including when a
/// user-typed path has `..` AFTER a symlinked component.
#[cfg(all(test, unix))]
mod resolved_dir_key_tests {
    use std::path::{Path, PathBuf};

    fn scratch(tag: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("sasso-rdk-{tag}-{}", std::process::id()));
        std::fs::remove_dir_all(&d).ok();
        d
    }

    /// `sub/linkdir -> ../real`, so `sub/linkdir/../x/_v.scss` reaches
    /// `<root>/x/_v.scss`. Collapsing `..` lexically first answered
    /// `<root>/sub/x/_v.scss` — measured disagreeing with `canonicalize`
    /// before the fix (r4109667582).
    #[test]
    fn a_dotdot_after_a_symlink_follows_the_filesystem() {
        let dir = scratch("dotdot");
        for s in ["real", "sub", "x"] {
            std::fs::create_dir_all(dir.join(s)).unwrap();
        }
        std::fs::write(dir.join("x/_v.scss"), "$c: red;\n").unwrap();
        std::os::unix::fs::symlink("../real", dir.join("sub/linkdir")).unwrap();

        let typed = dir.join("sub/linkdir/../x/_v.scss");
        let os_says = std::fs::canonicalize(&typed).expect("the fixture resolves");
        let got = super::resolved_dir_key(&typed, Path::new("/"));
        std::fs::remove_dir_all(&dir).ok();
        assert_eq!(got, super::path_key(&os_says));
    }

    /// The final component need NOT exist — that is what this is for — and a
    /// missing parent falls back to the lexical reading rather than to
    /// nothing.
    #[test]
    fn a_missing_file_still_keys_by_its_resolved_directory() {
        let dir = scratch("missing");
        std::fs::create_dir_all(dir.join("real")).unwrap();
        std::os::unix::fs::symlink("real", dir.join("linkdir")).unwrap();

        // The file does not exist; the directory does, and is a symlink.
        let through_link = super::resolved_dir_key(&dir.join("linkdir/gone.scss"), Path::new("/"));
        let through_real = super::resolved_dir_key(&dir.join("real/gone.scss"), Path::new("/"));
        // A parent that does not exist at all: lexical, not empty.
        let nowhere = super::resolved_dir_key(&dir.join("no/such/dir/x.scss"), Path::new("/"));
        std::fs::remove_dir_all(&dir).ok();

        assert_eq!(
            through_link, through_real,
            "two spellings of one directory must key the same"
        );
        assert!(
            nowhere.ends_with("no/such/dir/x.scss"),
            "a missing parent should keep its lexical name: {nowhere:?}"
        );
    }
}

/// [`link_destination`]'s hop boundary, tested at the FUNCTION rather than
/// through a compile.
///
/// Deliberately not end-to-end: macOS's own `SYMLOOP_MAX` is 32, so a 40-link
/// chain is refused by the kernel there and an end-to-end case would pass for
/// the wrong reason — the guard would never be consulted. Linux resolves 40,
/// which is exactly why the off-by-one mattered. The unit is where the rule
/// lives, so the unit is where it is pinned.
#[cfg(all(test, unix))]
mod link_destination_tests {
    use std::path::{Path, PathBuf};

    /// `out.css -> h(n-1) -> … -> h1 -> _v.scss`, i.e. `n` links to follow.
    fn chain_of(dir: &Path, n: usize) -> PathBuf {
        std::fs::create_dir_all(dir).unwrap();
        std::fs::write(dir.join("_v.scss"), "$c: red;\n").unwrap();
        let mut prev = PathBuf::from("_v.scss");
        for i in 1..n {
            let link = dir.join(format!("h{i}"));
            std::os::unix::fs::symlink(&prev, &link).unwrap();
            prev = PathBuf::from(format!("h{i}"));
        }
        let out = dir.join("out.css");
        std::os::unix::fs::symlink(&prev, &out).unwrap();
        out
    }

    fn scratch(tag: &str) -> PathBuf {
        let d = std::env::temp_dir().join(format!("sasso-hops-{tag}-{}", std::process::id()));
        std::fs::remove_dir_all(&d).ok();
        d
    }

    /// A chain that ENDS on the last allowed hop still names its target.
    /// Returning `None` there left the guard blind at the boundary: measured
    /// before the fix, 39 links named `_v.scss` and 40 named nothing.
    #[test]
    fn a_chain_ending_on_the_last_hop_is_named() {
        // Two kinds of length, each for its own reason:
        //
        // - LITERALS for the platform limits (40 Linux, 63 Windows). Building
        //   them from `MAX_LINK_HOPS` made this test adapt to a lowered
        //   constant instead of catching it, which a mutation sweep caught.
        // - `MAX_LINK_HOPS` itself, because a chain of exactly that length is
        //   the only one that leaves the loop by exhausting it and so reaches
        //   the post-loop check. Without it, deleting that check survived —
        //   which a mutation sweep also caught, one ceiling raise later.
        for n in [
            1,
            2,
            39,
            40,
            62,
            super::DEEPEST_PLATFORM_CHAIN,
            super::MAX_LINK_HOPS,
        ] {
            let dir = scratch(&format!("end{n}"));
            let out = chain_of(&dir, n);
            let got = super::link_destination(&out);
            let want = dir.join("_v.scss");
            std::fs::remove_dir_all(&dir).ok();
            assert_eq!(
                got.as_deref().and_then(Path::file_name),
                want.file_name(),
                "a chain of {n} links should name its target, got {got:?}",
            );
        }
    }

    /// One hop past the limit is not resolvable, and neither is a cycle.
    #[test]
    fn a_longer_chain_or_a_cycle_names_nothing() {
        let dir = scratch("over");
        let out = chain_of(&dir, super::MAX_LINK_HOPS + 1);
        // …counted from the CONSTANT here, because "one past what this
        // follows" is what the `None` branch is about, not the platform's.
        let over = super::link_destination(&out);
        std::fs::remove_dir_all(&dir).ok();
        assert_eq!(over, None, "a chain past the limit should name nothing");

        let dir = scratch("cycle");
        std::fs::create_dir_all(&dir).unwrap();
        std::os::unix::fs::symlink("b.css", dir.join("a.css")).unwrap();
        std::os::unix::fs::symlink("a.css", dir.join("b.css")).unwrap();
        let cycle = super::link_destination(&dir.join("a.css"));
        std::fs::remove_dir_all(&dir).ok();
        assert_eq!(cycle, None, "a cycle should name nothing");
    }

    /// A plain path, and a dangling link, both name themselves — the two
    /// cases the guard relies on most.
    #[test]
    fn a_plain_path_and_a_dangling_link_name_themselves() {
        let dir = scratch("plain");
        std::fs::create_dir_all(&dir).unwrap();
        std::fs::write(dir.join("main.scss"), ".a{b:1}\n").unwrap();
        std::os::unix::fs::symlink("gone.scss", dir.join("dangling.css")).unwrap();

        let plain = super::link_destination(&dir.join("main.scss"));
        let dangling = super::link_destination(&dir.join("dangling.css"));
        std::fs::remove_dir_all(&dir).ok();

        assert_eq!(plain.as_deref(), Some(dir.join("main.scss").as_path()));
        assert_eq!(
            dangling.as_deref().and_then(Path::file_name),
            Some(std::ffi::OsStr::new("gone.scss")),
            "a dangling link must still name what it points at",
        );
    }
}

/// A key for a path whose FINAL component may not exist: the directory
/// resolved through symlinks, plus the name as written.
///
/// `canonicalize` needs the whole path to exist and so answers nothing for a
/// deleted file — but the directory holding it is still there, and the
/// directory is the part a symlink can rename. Without this, `real/_v.scss`
/// and `linkdir/_v.scss` key differently while being one file, and which
/// spelling each side uses depends on how the command line named the entry
/// and the output (#177).
fn resolved_dir_key(p: &Path, cwd: &Path) -> PathBuf {
    let raw = cwd.join(p);
    match (raw.parent(), raw.file_name()) {
        (Some(parent), Some(name)) => {
            // The RAW parent, NOT a lexically normalized one. `..` is resolved
            // by the filesystem AFTER it has followed a symlink, so collapsing
            // it first names a different directory: with `sub/linkdir ->
            // ../real`, the path `sub/linkdir/../x/_v.scss` reaches
            // `<cwd>/x/_v.scss`, while collapsing `..` lexically first gives
            // `<cwd>/sub/x/_v.scss`. Measured disagreeing before this.
            //
            // Lexical normalization is the FALLBACK, for a parent that does
            // not exist and so cannot be canonicalized.
            let dir = std::fs::canonicalize(parent).unwrap_or_else(|_| normalize_path(parent));
            path_key(&dir.join(name))
        }
        // A root, or a path ending in `..`: nothing to split, so fall back to
        // the lexical key rather than inventing one.
        _ => path_key(&normalize_path(&raw)),
    }
}

/// Would writing `output` replace a file this compile read — the entry
/// itself, or one of its dependencies?
///
/// `path_key` rather than `==`, so the answer does not depend on the case a
/// path was typed in on Windows, where two spellings are one file.
fn aliases_a_source(output: &Path, unit: &Unit, deps: &[PathBuf]) -> bool {
    alias_check(output, unit, deps, None)
}

/// …or a file this WATCH has read at any point.
///
/// Only the failure path may ask this, and the distinction is load-bearing: a
/// failed compile reports no dependencies, so the history is the only memory
/// it has. A SUCCESSFUL compile's `deps` are accurate, and consulting the
/// history there is wrong — a dependency dropped from the entry (`@use "v"`
/// deleted) stays in the history forever, and `out.css -> _v.scss` was then
/// blocked from ever being written again, silently: measured, 0 narrations and
/// the output never updated (r4109667607).
fn aliases_a_source_or_remembered(
    output: &Path,
    unit: &Unit,
    deps: &[PathBuf],
    remembered: &BTreeSet<PathBuf>,
) -> bool {
    alias_check(output, unit, deps, Some(remembered))
}

fn alias_check(output: &Path, unit: &Unit, deps: &[PathBuf], remembered: Option<&BTreeSet<PathBuf>>) -> bool {
    // `dirs_key`, the same one the snapshot uses: the output is whatever was
    // typed on the command line and a dependency is the absolute path the
    // importer resolved, so `_v.scss` and `/…/_v.scss` are the same file
    // only once both are keyed — and the two places that ask this question
    // must not answer it differently.
    let cwd = std::env::current_dir().unwrap_or_default();
    let key = dirs_key;
    // …and through any symlink, because two names for one file is the other
    // way to reach it. `out.css -> main.scss` passes a lexical comparison and
    // then overwrites the stylesheet. `canonicalize` answers only for a path
    // that EXISTS, which is why it is a second opinion rather than the rule:
    // an output that is not there yet cannot alias anything.
    let real = |p: &Path| std::fs::canonicalize(cwd.join(p)).ok().map(|c| path_key(&c));
    // What the output ultimately NAMES, following the symlink chain. This is
    // the reading that survives a DANGLING link, where `canonicalize` answers
    // nothing at all — which is how `out.css -> _v.scss` came to recreate a
    // deleted `_v.scss` with an error stylesheet in it (#177).
    let named = link_destination(&cwd.join(output)).map(|p| resolved_dir_key(&p, &cwd));
    let dest = key(output);
    let dest_real = real(output);
    let same = |p: &Path| {
        key(p) == dest
            || (dest_real.is_some() && real(p).is_some() && real(p) == dest_real)
            // Compared through `resolved_dir_key`, not `key`: the file is
            // GONE, so the only part symlinks can still rename is the
            // directory holding it, and the two sides may spell that
            // differently — `real/_v.scss` and `linkdir/_v.scss` are one file.
            || named.as_ref() == Some(&resolved_dir_key(p, &cwd))
    };
    if unit.source_path().is_some_and(same) {
        return true;
    }
    // `deps` is what THIS compile read: a live, short list, and the strongest
    // check available because those files still exist.
    if deps.iter().any(|d| same(d)) {
        return true;
    }
    // …and a failure reads nothing, so it also asks what the watch has read
    // BEFORE. By lookup, not by scanning: every path in there was reduced
    // when it was added, so this is two comparisons against a set rather than
    // two `canonicalize` calls per file ever read.
    remembered.is_some_and(|r| {
        r.contains(&resolved_dir_key(output, &cwd)) || named.as_ref().is_some_and(|n| r.contains(n))
    })
}

/// `--update`: is `output` at least as new as `input` and every file in
/// `deps`? A missing output, or an input that cannot be stat'd, is not fresh.
fn output_is_fresh(output: &Path, input: Option<&Path>, deps: &[PathBuf]) -> bool {
    let Ok(out) = std::fs::metadata(output).and_then(|m| m.modified()) else {
        return false;
    };
    // A `None` input is an entry with no file behind it. `parse_args` refuses
    // the one way that can happen with `--update`, and this stays defensive
    // anyway: `into_iter()` on `None` yields nothing, so a missing input would
    // otherwise leave a no-import unit with an EMPTY loop, which reports fresh.
    let Some(input) = input else { return false };
    for src in std::iter::once(input).chain(deps.iter().map(|p| p.as_path())) {
        match std::fs::metadata(src).and_then(|m| m.modified()) {
            Ok(t) if t <= out => {}
            // Newer than the output, or gone: rebuild.
            _ => return false,
        }
    }
    true
}

/// The stack of every thread the CLI compiles on: the one [`run_on_big_stack`]
/// starts and each parallel worker [`compile_all`] spawns. It is reserved, not
/// committed: a compile touches only what it recurses into. Sized here rather
/// than inherited, so how deep a stylesheet may recurse does not depend on the
/// main thread's stack (`ulimit -s`) or on std's 2 MiB thread default.
const WORKER_STACK: usize = 64 << 20;

/// How much of [`WORKER_STACK`] a compile may use before it fails with
/// `Stack Overflow` (#308), leaving room for the thread's own frames.
const WORKER_STACK_LIMIT: usize = 60 << 20;

thread_local! {
    /// Set on the threads started with [`WORKER_STACK`]. Any other thread
    /// compiles with the library's default limit.
    static ON_WORKER: std::cell::Cell<bool> = const { std::cell::Cell::new(false) };
}

/// [`run`] on a thread with [`WORKER_STACK`], so every compile the CLI makes
/// gets the same limit. Exits 1 if that thread cannot be started.
fn run_on_big_stack(cli: Cli) -> ExitCode {
    let spawned = std::thread::Builder::new()
        .stack_size(WORKER_STACK)
        .spawn(move || {
            ON_WORKER.with(|w| w.set(true));
            run(cli)
        });
    match spawned {
        Ok(handle) => handle.join().unwrap_or(ExitCode::FAILURE),
        Err(e) => {
            eprintln!("sasso: could not start the compile thread: {e}");
            ExitCode::FAILURE
        }
    }
}

/// Build the per-unit options. A helper fn (not a closure) so the returned
/// `Options` can borrow `unit`/`shared` for the caller's lifetime.
fn options_for<'a>(
    unit: &'a Unit,
    shared: &'a Shared,
    importer: &'a dyn sasso::Importer,
    // Passed rather than pulled off `importer`: the trait has no dependency
    // set, and the CLI now wraps `FsImporter` to record loads for `--update`.
    deps: sasso::DependencySet,
    unicode: bool,
    warn: WarnHandler,
) -> Options<'a> {
    let opts = Options::default()
        .with_style(shared.style)
        .with_syntax(unit.syntax)
        .with_importer(importer)
        .with_url(&unit.url)
        .with_unicode(unicode)
        .__with_dart_sass_2(shared.dart_sass_2)
        .with_charset(shared.charset)
        .with_source_map_include_sources(shared.embed_sources)
        .with_warn_handler(warn);
    let opts = if ON_WORKER.with(std::cell::Cell::get) {
        opts.with_stack_limit(WORKER_STACK_LIMIT)
    } else {
        opts
    };
    let opts = if shared.silenced.is_empty() {
        opts
    } else {
        // Not filtered in the warn handler: silenced deprecations must not
        // reach the per-id cap, or the run ends with "N repetitive deprecation
        // warnings omitted" counting warnings the caller silenced. Measured
        // against dart-sass 1.104.1, which prints nothing at all there.
        opts.with_silenced_deprecations(shared.silenced.iter().cloned())
    };
    if shared.quiet_deps {
        // dart's `--quiet-deps`: compiler warnings from dependencies —
        // stylesheets the importer reached through a load path, and whatever
        // those load relatively — are dropped inside the compiler, ahead of its
        // repetition cap. A dependency's own `@warn` still prints.
        opts.with_quiet_deps(deps)
    } else {
        opts
    }
}

/// A warning handler that appends each diagnostic to `buf` exactly as the
/// library's default logger would print it (the block plus a blank line),
/// honouring `--quiet` and `--quiet-deps`.
fn buffered_warn_handler(shared: &Shared, buf: Rc<RefCell<String>>) -> WarnHandler {
    let quiet = shared.quiet;
    Rc::new(move |ev: &WarnEvent<'_>| {
        // `--quiet` drops everything (`--quiet-deps` is applied inside the
        // compiler, see `options_for`).
        if quiet {
            return;
        }
        let mut b = buf.borrow_mut();
        b.push_str(ev.formatted);
        b.push('\n');
    })
}

fn silent_warn_handler() -> WarnHandler {
    Rc::new(|_: &WarnEvent<'_>| {})
}

/// Compile one unit end to end: read, compile (with a map when wanted), write
/// or buffer the CSS, and on failure render the diagnostic (plus dart's error
/// stylesheet where it applies).
fn compile_unit(unit: &Unit, shared: &Shared) -> Outcome {
    // BEFORE the read, like every imported file's stamp (see
    // `RecordingImporter::load`). Taking it after the compile instead —
    // which is what `run_watch` used to do — absorbs a save that lands while
    // a slow compile is reading the entry: the stamp records the new bytes,
    // the CSS was built from the old ones, and the next sweep sees nothing
    // to do. Measured, saving the entry 200 ms into a 680 ms compile: 5 of 5
    // lost.
    let entry_at_read = unit.source_path().map(|p| (p.to_path_buf(), watch::Stamp::of(p)));
    let mut outcome = match read_source(unit) {
        Ok(source) => compile_source(unit, &source, shared),
        Err(mut outcome) => {
            // A read failure never reaches the compiler, but dart treats
            // invalid UTF-8 as a compile error all the same: the file target
            // gets the error stylesheet (or, with `--no-error-css`, loses any
            // stale CSS). There is no source span to render here.
            if outcome.status == Status::CompileError {
                let message = outcome.stderr.trim_end_matches('\n').to_string();
                // Nothing was read, so there are no dependencies to alias.
                finish_compile_error(unit, shared, &[], &message, &message, &mut outcome);
            }
            *outcome
        }
    };
    // Recorded even when the read FAILED: a watch whose entry cannot be read
    // has to notice it coming back, and in that state it is the only file
    // there is to follow.
    if let Some(pair) = entry_at_read {
        outcome.loaded.push(pair);
    }
    outcome
}

/// Wrap up a compile error for `unit`: write dart's error stylesheet where it
/// applies — or, with error CSS off, remove a stale output file so nothing
/// consumes the CSS of an earlier successful build (dart deletes it too; the
/// `.map`, if any, is left alone). `rendered` is the diagnostic as printed to
/// the terminal, `ascii` the same rendered with the ASCII glyph set.
fn finish_compile_error(
    unit: &Unit,
    shared: &Shared,
    deps: &[PathBuf],
    rendered: &str,
    ascii: &str,
    outcome: &mut Outcome,
) {
    // `--no-css` means no output-side effects at all: no error stylesheet, and
    // an existing output is left exactly as it was.
    //
    // A provisional run under `--watch` wants exactly that too, and for a
    // different reason: it compiles the instant a change is seen, which for a
    // slow save is a half-written file. Writing an error stylesheet for that,
    // or deleting the last good CSS, would make an editor's own write
    // sequence look like the user breaking their stylesheet.
    if shared.no_css || shared.provisional {
        return;
    }
    // …and the same for an output that IS one of this compile's sources.
    // The success arm declines to write there; this one used to write the
    // error stylesheet, or delete the file outright under `--no-error-css`.
    // Measured before this: `--watch main.scss main.scss`, then break a
    // dependency, and the entry is gone. Skipping a successful write and
    // then destroying the file on the next typo is worse than either.
    if shared.watch {
        if let Target::File(output) = &unit.target {
            if aliases_a_source_or_remembered(output, unit, deps, &shared.watch_known) {
                return;
            }
        }
    }
    match &unit.target {
        Target::Stdout => {
            if shared.stdout_error_css {
                outcome.stdout = error_css(rendered, ascii);
            }
        }
        Target::File(output) => {
            if shared.file_error_css {
                let existed = output.exists();
                if let Err(msg) = write_file(output, error_css(rendered, ascii).as_bytes()) {
                    outcome.stderr.push_str(&msg);
                    outcome.stderr.push('\n');
                    outcome.status = Status::IoError;
                } else if !existed {
                    outcome.disturbed.push(output.clone());
                }
            } else if let Err(e) = std::fs::remove_file(output) {
                if e.kind() != std::io::ErrorKind::NotFound {
                    // Said, but not made the verdict. `--no-error-css`
                    // means there is no output to produce, so a cleanup
                    // that fails does not change what went wrong with the
                    // stylesheet — and the run is still worth 65.
                    //
                    // Measured 2026-09-23 against dart 1.104.1, a stale
                    // output whose holding directory is read-only:
                    //
                    //   dart     65   says nothing about the removal
                    //   binary   66   says it                 (before)
                    //   npm      65   says it                 (#181)
                    //
                    // dart does ATTEMPT it — with a writable directory
                    // all three remove the stale file and all three exit
                    // 65 — so this is dart swallowing the failure rather
                    // than never trying. Telling someone their stale
                    // output could not be removed is useful and stays;
                    // making it the run's answer is what diverged.
                    outcome
                        .stderr
                        .push_str(&format!("error: cannot remove {}: {e}\n", output.display()));
                }
            } else {
                // A removal moves the directory's mtime exactly as a
                // creation does, and `--no-error-css` does one on every
                // failed save.
                outcome.disturbed.push(output.clone());
            }
        }
    }
}

#[cfg(test)]
mod disturbed_tests {
    use super::*;

    /// `--watch` with `--no-error-css`: the only combination that removes an
    /// output rather than writing an error stylesheet over it. `--watch`
    /// alone is what the created-file guards need, and the removal guards
    /// need both.
    fn shared() -> Shared {
        Shared {
            load_paths: Vec::new(),
            // These tests drive `finish_compile_error` directly, outside any
            // watch, so there is nothing read to remember.
            watch_known: Arc::new(BTreeSet::new()),
            style: OutputStyle::Expanded,
            unicode: true,
            dart_sass_2: false,
            charset: true,
            quiet: false,
            quiet_deps: false,
            update: false,
            silenced: Vec::new(),
            no_css: false,
            embed_sources: false,
            embed_source_map: false,
            source_map_urls: SourceMapUrls::Relative,
            file_source_map: false,
            watch: true,
            provisional: false,
            file_error_css: false,
            stdout_error_css: false,
        }
    }

    fn unit(dir: &Path) -> Unit {
        Unit {
            source: Source::File(dir.join("main.scss")),
            url: "main.scss".to_string(),
            syntax: Syntax::Scss,
            target: Target::File(dir.join("out.css")),
        }
    }

    fn scratch(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("sasso_{name}"));
        std::fs::remove_dir_all(&dir).ok();
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    /// A removal that removed nothing disturbed nothing.
    ///
    /// `disturbed` is a one-way door: `Snapshot::follow` puts the name into
    /// the directory's `minus` set and never takes it out again. Recording a
    /// removal that did not happen would therefore blind the watch to that
    /// filename for the rest of the run — so the push belongs on the `Ok`
    /// arm, and `NotFound` must reach neither it nor the error report.
    #[test]
    fn a_removal_of_an_absent_output_disturbs_nothing() {
        let dir = scratch("no_error_css_absent");
        let mut outcome = Outcome::failed(Status::CompileError, String::new());
        finish_compile_error(&unit(&dir), &shared(), &[], "boom", "boom", &mut outcome);
        let disturbed = outcome.disturbed.clone();
        let stderr = outcome.stderr.clone();
        std::fs::remove_dir_all(&dir).ok();
        assert!(disturbed.is_empty(), "{disturbed:?}");
        assert!(stderr.is_empty(), "{stderr:?}");
    }

    /// A write that FAILED still records what it created.
    ///
    /// `write_css_file` writes the map first and the CSS second, so an
    /// unwritable output leaves a brand-new `.map` behind and returns `Err`.
    /// Recording only on the `Ok` arm leaves that creation unowned: the
    /// directory holding it is not re-stamped and the name is not in its
    /// `minus` set, so our own sidecar can be read back as somebody else's
    /// arrival.
    ///
    /// The output is a DIRECTORY here — the one way to make the CSS write
    /// fail that needs no permission bit, and so behaves the same for root
    /// and in CI.
    #[test]
    fn a_failed_write_records_the_map_it_created() {
        let dir = scratch("partial_write");
        let out = dir.join("out.css");
        std::fs::create_dir(&out).unwrap();
        let shared = Shared {
            file_source_map: true,
            ..shared()
        };
        let unit = Unit {
            source: Source::File(dir.join("main.scss")),
            url: "main.scss".to_string(),
            syntax: Syntax::Scss,
            target: Target::File(out.clone()),
        };
        let outcome = compile_source(&unit, ".a { color: red; }\n", &shared);
        let disturbed = outcome.disturbed.clone();
        let map = append_ext(&out, "map");
        let map_landed = map.exists();
        let failed = outcome.status == Status::IoError;
        std::fs::remove_dir_all(&dir).ok();

        assert!(failed, "the CSS write was supposed to fail: {:?}", outcome.stderr);
        assert!(map_landed, "the map is written first, so it should be there");
        assert_eq!(
            disturbed,
            vec![map],
            "the map this compile created went unrecorded"
        );
    }

    /// …and a write that created nothing records nothing, so the guard above
    /// cannot be satisfied by recording unconditionally.
    #[test]
    fn a_failed_write_that_created_nothing_records_nothing() {
        let dir = scratch("partial_write_nothing");
        let out = dir.join("out.css");
        std::fs::create_dir(&out).unwrap();
        // The map is already there, so this compile creates neither file.
        std::fs::write(append_ext(&out, "map"), "{}").unwrap();
        let shared = Shared {
            file_source_map: true,
            ..shared()
        };
        let unit = Unit {
            source: Source::File(dir.join("main.scss")),
            url: "main.scss".to_string(),
            syntax: Syntax::Scss,
            target: Target::File(out.clone()),
        };
        let outcome = compile_source(&unit, ".a { color: red; }\n", &shared);
        let disturbed = outcome.disturbed.clone();
        let failed = outcome.status == Status::IoError;
        std::fs::remove_dir_all(&dir).ok();

        assert!(failed, "the CSS write was supposed to fail");
        assert!(disturbed.is_empty(), "{disturbed:?}");
    }

    /// …and one that did remove a file did, because that moves the
    /// directory's mtime exactly as a creation does.
    #[test]
    fn a_removal_of_a_present_output_is_a_disturbance() {
        let dir = scratch("no_error_css_present");
        let out = dir.join("out.css");
        std::fs::write(&out, ".a{}").unwrap();
        let mut outcome = Outcome::failed(Status::CompileError, String::new());
        finish_compile_error(&unit(&dir), &shared(), &[], "boom", "boom", &mut outcome);
        let disturbed = outcome.disturbed.clone();
        let survived = out.exists();
        std::fs::remove_dir_all(&dir).ok();
        assert_eq!(disturbed, vec![out]);
        assert!(!survived, "the stale output outlived the failed compile");
    }
}

/// [`compile_unit`] for an already-read `source`.
fn compile_source(unit: &Unit, source: &str, shared: &Shared) -> Outcome {
    let importer = RecordingImporter::new(shared.load_paths.clone());
    let warnings = Rc::new(RefCell::new(String::new()));
    let opts = options_for(
        unit,
        shared,
        &importer,
        importer.dependencies(),
        shared.unicode,
        buffered_warn_handler(shared, Rc::clone(&warnings)),
    );

    // No map when nothing will be written (`--no-css`): mapping is not free.
    let want_map = !shared.no_css
        && match &unit.target {
            Target::File(_) => shared.file_source_map,
            Target::Stdout => shared.embed_source_map,
        };
    // `(css, map)`: the map is `Some` only when one was requested.
    let compiled: Result<(String, Option<SourceMap>), sasso::Error> = if want_map {
        compile_with_source_map(source, &opts).map(|r| (r.css, Some(r.source_map)))
    } else {
        compile(source, &opts).map(|css| (css, None))
    };
    // A stdin unit's text: dart records it in the map as a `data:` URI.
    let stdin_text = match &unit.source {
        Source::Text(text) => Some(text.as_str()),
        Source::File(_) | Source::InvalidUtf8 => None,
    };

    let mut outcome = Outcome {
        stderr: std::mem::take(&mut *warnings.borrow_mut()),
        stdout: String::new(),
        status: Status::Ok,
        // Taken whether or not this is a watch: the compile has already
        // resolved the graph, and a second walk to learn it would be the
        // cost `--update`'s comment explains away.
        loaded: importer.loaded_stamps(),
        unresolved: importer.unresolved_urls(),
        disturbed: Vec::new(),
        aliased_source: false,
    };
    match compiled {
        // `--no-css`: the compile (and its diagnostics) was all that was wanted.
        Ok(_) if shared.no_css => {}
        Ok((css, map)) => match &unit.target {
            Target::Stdout => {
                outcome.stdout = match map {
                    Some(map) => {
                        // dart embeds a stdout map with absolute `file://` sources and
                        // no `file` field.
                        let sources = adjust_sources(
                            &map.sources,
                            &unit.url,
                            stdin_text,
                            Path::new(""),
                            SourceMapUrls::Absolute,
                        );
                        let json =
                            dart_map_json(None, &sources, map.sources_content.as_deref(), &map.mappings);
                        append_source_map_footer(&css, &data_uri(&json), shared.style)
                    }
                    // The library API omits the trailing newline dart-sass's CLI
                    // writes to non-empty output (empty output stays empty).
                    None if css.is_empty() => css,
                    None => format!("{css}\n"),
                };
            }
            // `--update`: the compile has run, so the importer knows every
            // file that fed it. If the output on disk is at least as new as
            // all of them, leave it alone — including its mtime, which is
            // what downstream watchers key on and the point of the flag.
            //
            // Compiling first looks like the wrong order for a flag whose job
            // is to avoid compiling, and is the right one here: `[measured]`
            // on Lichess's 147 entry points, dart's `--update` takes 1.19s to
            // decide nothing changed where sasso compiles the whole tree in
            // 0.48s. Learning the graph any earlier would mean resolving
            // `@use`/`@import` a second time, outside the compiler that
            // already does it.
            // Never write over a file this compile READ. `sasso main.scss
            // main.scss` and `sasso main.scss _v.scss` both replace a
            // stylesheet with its own CSS — dart does that too for a
            // one-shot compile, so it is not ours to change there. Under
            // `--watch` dart declines, and the reason is visible the moment
            // you try it: the write is a change, the change is a compile,
            // and the compile writes again. Measured before this,
            // `--watch main.scss main.scss` for 2.5 seconds:
            //
            //   dart     Compiled x0   source untouched
            //   npm      Compiled x0   source untouched
            //   binary   Compiled x24  source DESTROYED
            //
            // Silent, because dart is silent.
            // The history is NOT consulted here: this compile SUCCEEDED, so
            // its `deps` are the truth about what it read. See
            // `aliases_a_source_or_remembered`.
            Target::File(output)
                if shared.watch && aliases_a_source(output, unit, &importer.attempted_paths()) =>
            {
                outcome.aliased_source = true;
            }
            Target::File(output)
                if shared.update && output_is_fresh(output, unit.source_path(), &importer.loaded_paths()) => {
            }
            Target::File(output) => {
                // Both files this write can CREATE. The sidecar is the one
                // that is easy to forget: it is written by the same call and
                // lands in the same directory, so a compile that recreates a
                // deleted `.map` disturbs that directory just as a new CSS
                // file would.
                let existed = output.exists();
                let map_path = append_ext(output, "map");
                let map_existed = map_path.exists();
                let wrote = write_css_file(output, &css, map.as_ref(), &unit.url, stdin_text, shared);
                // Asked of the filesystem, and asked whether or not the write
                // returned `Ok`: a failure is not a write that did nothing.
                // The map goes first and the CSS second, `write_file` creates
                // the parent chain before either, and `std::fs::write` creates
                // a file before it fills it — so a failed write can leave a
                // map with no CSS beside it, or an empty CSS file, and an
                // unrecorded creation is a directory change nobody owns. The
                // rule this list states is "what this compile CREATED", not
                // "what it finished".
                if !existed && output.exists() {
                    outcome.disturbed.push(output.clone());
                }
                if !map_existed && map_path.exists() {
                    outcome.disturbed.push(map_path);
                }
                if let Err(msg) = wrote {
                    outcome.stderr.push_str(&msg);
                    outcome.stderr.push('\n');
                    outcome.status = Status::IoError;
                } else if (shared.update || shared.watch) && !shared.quiet {
                    // dart narrates `--update` and `--watch`, and only those
                    // two: one line per file actually WRITTEN, on stdout,
                    // timestamped to the minute in local time (measured
                    // 2026-09-19 and 2026-09-20). A skipped output and a
                    // failed compile are both silent, which is why this sits
                    // on the success arm after the write rather than beside
                    // the freshness check.
                    //
                    // Under `--watch` a provisional run reaches here too, and
                    // its whole `stdout` is dropped by `run_watch` — so one
                    // save is one line, from the authoritative run, rather
                    // than the two the npm CLI prints for a `@warn`.
                    //
                    // `outcome.stdout` is flushed in command-line order, so a
                    // parallel build reports in argument order like dart's.
                    // Nothing else can be in it here: `--update` with a stdout
                    // destination is a usage error.
                    let stamp = localtime::local_stamp(localtime::now());
                    let source = unit
                        .source_path()
                        .map_or_else(|| "stdin".to_string(), |p| p.display().to_string());
                    if let Some(stamp) = stamp {
                        outcome.stdout.push_str(&stamp);
                        outcome.stdout.push(' ');
                    }
                    outcome
                        .stdout
                        .push_str(&format!("Compiled {source} to {}.\n", output.display()));
                }
            }
        },
        Err(err) => {
            let rendered = err.to_string();
            outcome.stderr.push_str(&rendered);
            outcome.stderr.push('\n');
            outcome.status = Status::CompileError;
            let want_error_css = match &unit.target {
                Target::File(_) => shared.file_error_css,
                Target::Stdout => shared.stdout_error_css,
            };
            // The comment block always uses the ASCII glyph set (dart avoids
            // non-ASCII there so the file needs no @charset); re-render the
            // error that way when the terminal rendering was Unicode.
            let ascii = if want_error_css && shared.unicode {
                let ascii_opts = options_for(
                    unit,
                    shared,
                    &importer,
                    importer.dependencies(),
                    false,
                    silent_warn_handler(),
                );
                compile(source, &ascii_opts)
                    .err()
                    .map(|e| e.to_string())
                    .unwrap_or_else(|| rendered.clone())
            } else {
                rendered.clone()
            };
            finish_compile_error(
                unit,
                shared,
                // Every attempted load, not just the successful ones: a
                // dependency that is there and unreadable must not be
                // overwritten by the error stylesheet describing why.
                &importer.attempted_paths(),
                &rendered,
                &ascii,
                &mut outcome,
            );
        }
    }
    outcome
}

/// Throughput mode (`--loop N`): a warm/correctness pass reports diagnostics
/// once, then the whole set is recompiled N times with a silent logger.
/// `--watch`: compile, then keep compiling whenever anything the entry loaded
/// changes.
///
/// The watcher itself is in `watch.rs` — what to poll, how often, and how a
/// burst of saves becomes two compiles. This is the part that knows about
/// units: which files to follow, what to print, and what a provisional run is
/// allowed to do.
///
/// It never returns. dart's `--watch` exits only on a signal, and so does
/// this: a compile error is reported and waited on, not fatal.
fn run_watch(units: &[Unit], shared: &Shared, jobs: usize, stop_on_error: bool) -> ExitCode {
    use std::io::Write;

    // A provisional run differs from an authoritative one in what it is
    // ALLOWED to do, not in how it compiles, so these are the same `Shared`
    // with a flag flipped rather than a second code path. (`..*shared` moves
    // only `Copy` fields — the two `Vec`s are listed above it — so the
    // borrow is never moved out of.)
    //
    // `--update` is honoured for the FIRST compile and never again, and that
    // is a correctness fix rather than an optimisation. Its freshness check
    // asks whether the output is newer than every input, and after the first
    // compile the output is one THIS SESSION wrote — so a provisional run
    // that caught a save half-written, succeeded, and wrote the wrong CSS
    // makes its own output look up to date, and the authoritative run behind
    // it skips the write that would have corrected it. Measured, writing
    // `$c: bl` and finishing `ue;` 400 ms into a 680 ms compile: 6 of 6 runs
    // stuck on `color: bl` forever. dart's own `--watch --update` is worse
    // here — it left the first change uncompiled entirely — so there is no
    // behaviour of its to copy.
    // Rebuilt per round rather than twice up front, because it now carries
    // the set of files this watch has read — which grows as the watch runs.
    // Two `Vec` clones against a whole compile is not a cost worth shaping
    // the code around.
    let round_shared = |provisional: bool, known: &Arc<BTreeSet<PathBuf>>| Shared {
        update: false,
        provisional,
        load_paths: shared.load_paths.clone(),
        silenced: shared.silenced.clone(),
        // The HANDLE, not the set.
        watch_known: Arc::clone(known),
        ..*shared
    };

    // Every file any round has read as a stylesheet, entries included.
    //
    // Kept across a FAILURE on purpose, which is the whole point: a failed
    // compile reports no dependencies, so without this the error-stylesheet
    // guard cannot tell that the output symlink points at one (#177). The
    // npm CLI keeps its own `known` set for the same reason.
    // In the `Arc` itself, so no round ever copies it. `Arc::make_mut` below
    // copies only when the handle is still shared, and the round's `Shared` is
    // scoped to drop before then — so in the steady state this is mutated in
    // place and each round's clone is a refcount bump.
    let mut ever_read: Arc<BTreeSet<PathBuf>> = Arc::new(BTreeSet::new());
    let watch_cwd = std::env::current_dir().unwrap_or_default();

    let mut snapshot = watch::Snapshot::default();
    let mut coalesce = watch::Coalesce::new(watch::WINDOW);
    let started = Instant::now();
    let mut interval = watch::MIN_INTERVAL;
    // The first compile is authoritative: nothing is half-written yet, and a
    // watch that started against a broken stylesheet has to say so.
    let mut step = watch::Step::Run { provisional: false };
    let mut started_once = false;

    // What each unit was last seen to depend on, by index into `units` —
    // what lets a change recompile only the units it touches, as dart does
    // (#198). A unit's record is replaced whenever it compiles and kept while
    // it does not, so the snapshot, which is rebuilt from ALL of them after
    // every round, never stops following a unit that simply was not called
    // for.
    let mut deps: Vec<watch::Deps> = units.iter().map(|_| watch::Deps::default()).collect();
    // The units a change has called for and no AUTHORITATIVE run has
    // compiled yet. A provisional run compiles them and leaves them here,
    // since the catch-up behind it has to compile them again; a change seen
    // while cooling joins them, which is how the catch-up covers it. The
    // first compile is every unit.
    let mut pending: BTreeSet<usize> = (0..units.len()).collect();

    loop {
        if let watch::Step::Run { provisional } = step {
            let first = !started_once;
            let chosen: Vec<usize> = pending.iter().copied().collect();
            // Before the compile, for the units it may never reach.
            // `--stop-on-error` can stop before a later unit is even read,
            // and that unit's entry still has to be followed — from BEFORE
            // the run, or an edit made while the failing compile was
            // running is adopted as the baseline and no later poll can see
            // it. A unit that does compile brings its own read-time stamp
            // back and that one wins.
            let before_run: Vec<Option<(PathBuf, watch::Stamp)>> = chosen
                .iter()
                .map(|&i| {
                    units[i]
                        .source_path()
                        .map(|p| (p.to_path_buf(), watch::Stamp::of(p)))
                })
                .collect();
            let to_run: Vec<&Unit> = chosen.iter().map(|&i| &units[i]).collect();
            // The very first compile is the only one `--update` applies to;
            // it is also never provisional, and has read nothing yet.
            //
            // Scoped, so the round's `Shared` — and with it its handle on the
            // history — is dropped before the history is extended below. That
            // is what lets `Arc::make_mut` mutate in place instead of copying.
            let outcomes = {
                let round_owned;
                let run_shared = if started_once {
                    round_owned = round_shared(provisional, &ever_read);
                    &round_owned
                } else {
                    shared
                };
                started_once = true;
                compile_all(&to_run, run_shared, jobs, stop_on_error)
            };
            let mut ok = true;
            let mut disturbed: Vec<PathBuf> = Vec::new();
            let mut aliased_outputs: Vec<&Path> = Vec::new();
            {
                let mut stdout = std::io::stdout().lock();
                let mut stderr = std::io::stderr().lock();
                let mut stderr_ends_blank = true;
                for ((&i, outcome), entry) in chosen.iter().zip(outcomes).zip(before_run) {
                    let Some(outcome) = outcome else {
                        // Not reached (`--stop-on-error`): it keeps what it
                        // was following, gains its entry if it had none yet
                        // — the first round — and stays pending, so the next
                        // change compiles it, as it compiled every unit
                        // before.
                        if let Some((p, s)) = entry {
                            if !deps[i].files.iter().any(|(f, _)| *f == p) {
                                deps[i].files.push((p, s));
                            }
                        }
                        continue;
                    };
                    if outcome.status != Status::Ok {
                        ok = false;
                    }
                    if outcome.aliased_source {
                        if let Target::File(output) = &units[i].target {
                            aliased_outputs.push(output.as_path());
                        }
                    }
                    // Follow the ENTRY too. A compile that failed before
                    // reading anything — a parse error in the entry, an
                    // unreadable file — records no loads at all, and
                    // without this the watch would sit there forever with
                    // nothing to notice. `Snapshot::follow` keeps the
                    // earliest observation of a path, so adding the pre-run
                    // stamp beside the read-time one is safe and the older
                    // wins.
                    let mut files = outcome.loaded;
                    files.extend(entry);
                    deps[i] = unit_deps(files, &outcome.unresolved, &shared.load_paths);
                    disturbed.extend(outcome.disturbed);
                    if !provisional {
                        pending.remove(&i);
                    }
                    // A provisional run reports NOTHING. Its diagnostics are
                    // about a file that may still be being written, and the
                    // authoritative run 50 ms behind it will print whatever
                    // is really wrong. Measured on the npm CLI, which does
                    // report from both: one save with a `@warn` prints the
                    // warning TWICE there and once in dart.
                    if provisional {
                        continue;
                    }
                    if !outcome.stderr.is_empty() {
                        if !stderr_ends_blank {
                            let _ = stderr.write_all(b"\n");
                        }
                        let _ = stderr.write_all(outcome.stderr.as_bytes());
                        stderr_ends_blank = outcome.stderr.ends_with("\n\n");
                    }
                    let _ = stdout.write_all(outcome.stdout.as_bytes());
                }
                let _ = stdout.flush();
                let _ = stderr.flush();
            }
            // After the first round, not before it: dart prints this once
            // every initial output is written and narrated — failures
            // included, which it reports first on stderr — and `--quiet`
            // does not suppress it (measured 2026-09-27 against dart-sass
            // 1.104.1, one entry and 147). Tools match on this line to mean
            // "the initial build is done" (#199), so printing it first told
            // them so before a single file was on disk. The npm CLI already
            // has this order.
            if first {
                let mut stdout = std::io::stdout().lock();
                let _ = stdout.write_all(b"Sass is watching for changes. Press Ctrl-C to stop.\n\n");
                let _ = stdout.flush();
            }
            // Remember what was read for the NEXT round: files, not the
            // directories the records also hold.
            //
            // Reduced HERE rather than at comparison time, and each file
            // contributes what it names as well as its own name — the
            // importer reports the link it read (`_v.scss`) and the output
            // link resolves to the target (`real_v.scss`), so remembering
            // only one of the two leaves the other unrecognised.
            {
                let known = Arc::make_mut(&mut ever_read);
                for &i in &chosen {
                    for (f, _) in &deps[i].files {
                        known.insert(resolved_dir_key(f, &watch_cwd));
                        if let Some(dest) = link_destination(&watch_cwd.join(f)) {
                            known.insert(resolved_dir_key(&dest, &watch_cwd));
                        }
                    }
                }
                // On case-insensitive macOS, an output symlink `out.css ->
                // _dep.scss` can spell the dependency differently from the
                // importer's `_Dep.scss`. Recording aliased output targets
                // while `_Dep.scss` still exists keeps the dangling target
                // protected after `_Dep.scss` is deleted.
                for output in aliased_outputs {
                    known.insert(resolved_dir_key(output, &watch_cwd));
                    if let Some(dest) = link_destination(&watch_cwd.join(output)) {
                        known.insert(resolved_dir_key(&dest, &watch_cwd));
                    }
                }
            }
            // The directories this compile actually DISTURBED — where it
            // created or removed a file, which is what moves a directory's
            // mtime. Only those are re-stamped; every other directory keeps
            // what it had, or a dependency created while the compile was
            // running would become the baseline.
            //
            // From what was written rather than from the targets: in the
            // ordinary `main.scss` / `main.css` layout the output's
            // directory IS the sources' directory, so "we have a target
            // there" would re-stamp it on every compile and absorb an
            // arrival. Overwriting an existing file disturbs nothing.
            //
            // Keyed through `dirs_key`, like the records' directories: the
            // outputs are spelled as they were typed and the dependencies as
            // the importer resolved them, so `out.css` and `/work/out.css`
            // are one directory only once both are.
            // The FILES this compile created or removed, keyed like the
            // directories they live in. `follow` turns them into "what in
            // this directory is ours", so our own output is neither an
            // arrival nor a mask for one.
            let ours: Vec<PathBuf> = disturbed.iter().map(|f| dirs_key(f)).collect();
            // From EVERY unit's record, not only the ones that just ran:
            // `follow` replaces the watched set, and a unit this round did
            // not call for still depends on what it depended on. A path that
            // was already followed keeps its stamp, so re-offering the older
            // records changes nothing about them.
            //
            // The directories deduplicated first: units in one tree share
            // most of them, and one this watch wrote into is re-read each
            // time it is offered.
            let dirs: BTreeSet<PathBuf> = deps.iter().flat_map(|d| d.dirs.iter().cloned()).collect();
            snapshot.follow(
                deps.iter().flat_map(|d| d.files.iter().cloned()),
                dirs,
                &ours,
                watch::Stamp::of,
            );
            coalesce.finished(provisional, ok);
        }

        std::thread::sleep(interval);
        let swept = Instant::now();
        let changes = snapshot.changes(watch::Stamp::of);
        interval = watch::next_interval(swept.elapsed(), watch::SWEEP_BUDGET);
        // Called for NOW, when the change is seen, not when the run that
        // compiles it comes round: a change seen while cooling is not
        // compiled until the catch-up, and by then the snapshot has long
        // since stopped reporting it.
        pending.extend(watch::dependents(&deps, &changes));

        let now_ms = started.elapsed().as_millis() as u64;
        // A change is told to the coalescer FIRST and always, even when a
        // catch-up is already due this tick. The old order asked the tick
        // first and took its run, dropping the change on the floor — and
        // `Snapshot::changes` has already advanced the stamp by then, so the
        // next sweep sees nothing and a save can be lost.
        //
        // Ordering it this way costs nothing: `on_change` while cooling only
        // sets the dirty bit, and having set it, `on_tick` cannot answer
        // `Run` in the same breath — it starts the cool-down. So the two
        // cannot both fire, and the catch-up still wins when it is due.
        let from_change = if changes.is_empty() {
            watch::Step::Wait
        } else {
            coalesce.on_change(now_ms)
        };
        step = match (coalesce.on_tick(now_ms), from_change) {
            (run @ watch::Step::Run { .. }, _) => run,
            (_, from_change) => from_change,
        };
    }
}

/// One unit's [`watch::Deps`]: the files its compile read, entry included,
/// and the directories a dependency it could not find yet might arrive in.
fn unit_deps(
    files: Vec<(PathBuf, watch::Stamp)>,
    unresolved: &[String],
    load_paths: &[PathBuf],
) -> watch::Deps {
    // The directories the files live in, so a dependency that does not
    // exist YET can arrive. A missing `@use` target has no path to stat;
    // its directory does, and its mtime moves when the file is created.
    let mut dirs: Vec<PathBuf> = files
        .iter()
        .filter_map(|(f, _)| f.parent().map(Path::to_path_buf))
        .collect();
    dirs.extend(load_paths.iter().cloned());
    // A url that resolved to NOTHING names a directory none of those cover
    // as soon as it has a segment of its own: `@use "sub/new"` would be
    // found in `<base>/sub`, and `sub/` is in no compile's dependency list
    // because nothing in it was ever read. Following a directory that does
    // not exist yet costs nothing here — `Stamp::MISSING` compares equal to
    // itself and becomes a change the moment the directory appears.
    //
    // Paired with THIS unit's bases only. Those are where its importer
    // looks — beside the file that asked, then the load paths — so another
    // unit's directories are nowhere its missing dependency could appear.
    let bases: Vec<PathBuf> = dirs.clone();
    for url in unresolved {
        let Some(within) = Path::new(url).parent().filter(|p| !p.as_os_str().is_empty()) else {
            continue;
        };
        for base in &bases {
            dirs.push(base.join(within));
        }
    }
    let mut dirs: Vec<PathBuf> = dirs.iter().map(|d| dirs_key(d)).collect();
    dirs.sort();
    dirs.dedup();
    watch::Deps { files, dirs }
}

fn run_loop(units: &[Unit], shared: &Shared, n: u32) -> ExitCode {
    let mut sources = Vec::with_capacity(units.len());
    for unit in units {
        // Read once; the warm pass and the timed loop share the text.
        let source = match read_source(unit) {
            Ok(s) => s.into_owned(),
            Err(outcome) => {
                eprint!("{}", outcome.stderr);
                return ExitCode::from(if outcome.status == Status::IoError {
                    EXIT_IO
                } else {
                    EXIT_COMPILE
                });
            }
        };
        let outcome = compile_source(unit, &source, shared);
        eprint!("{}", outcome.stderr);
        if outcome.status != Status::Ok {
            return ExitCode::from(if outcome.status == Status::IoError {
                EXIT_IO
            } else {
                EXIT_COMPILE
            });
        }
        sources.push(source);
    }
    let importer = FsImporter::new(shared.load_paths.clone());
    let mut last = String::new();
    let start = Instant::now();
    for _ in 0..n {
        for (unit, source) in units.iter().zip(&sources) {
            let opts = options_for(
                unit,
                shared,
                &importer,
                importer.dependencies(),
                shared.unicode,
                silent_warn_handler(),
            );
            match compile(source, &opts) {
                Ok(css) => last = css,
                Err(e) => {
                    eprintln!("{e}");
                    return ExitCode::from(EXIT_COMPILE);
                }
            }
        }
    }
    let elapsed = start.elapsed();
    let per = elapsed.as_secs_f64() * 1000.0 / f64::from(n);
    let per_sec = if per > 0.0 { 1000.0 / per } else { f64::INFINITY };
    eprintln!("sasso: {n} compiles in {elapsed:.3?} => {per:.3} ms/compile, {per_sec:.1} compiles/sec");
    if !shared.no_css && !last.is_empty() {
        // Match the CLI's single trailing newline (the library API omits it;
        // dart-sass emits nothing at all for empty output).
        println!("{last}");
    }
    ExitCode::SUCCESS
}

/// Standard input as a unit source, read on first use and handed out again
/// afterwards (a `-` entry and a `-:out` pair may both name it). Invalid
/// UTF-8 becomes [`Source::InvalidUtf8`] so the unit fails like a file would
/// (dart itself crashes on this); an I/O failure is reported here and mapped
/// to the exit code the caller should return with.
fn stdin_source(cache: &mut Option<Source>) -> Result<Source, ExitCode> {
    if let Some(source) = cache {
        return Ok(source.clone());
    }
    let source = match read_stdin() {
        Ok(text) => Source::Text(text),
        Err(e) if is_invalid_utf8(&e) => Source::InvalidUtf8,
        Err(e) => {
            eprintln!("error: failed to read stdin: {e}");
            return Err(ExitCode::from(EXIT_IO));
        }
    };
    *cache = Some(source.clone());
    Ok(source)
}

fn read_stdin() -> std::io::Result<String> {
    use std::io::Read as _;
    let mut s = String::new();
    std::io::stdin().read_to_string(&mut s)?;
    Ok(s)
}

fn is_invalid_utf8(e: &std::io::Error) -> bool {
    e.kind() == std::io::ErrorKind::InvalidData
}

// ---------------------------------------------------------------------------
// File output
// ---------------------------------------------------------------------------

/// Write `bytes` to `path`, creating missing parent directories like dart-sass.
fn write_file(path: &Path, bytes: &[u8]) -> Result<(), String> {
    if let Some(parent) = path.parent() {
        if !parent.as_os_str().is_empty() {
            std::fs::create_dir_all(parent)
                .map_err(|e| format!("error: cannot create {}: {e}", parent.display()))?;
        }
    }
    std::fs::write(path, bytes).map_err(|e| format!("error: cannot write {}: {e}", path.display()))
}

/// Write compiled CSS to `output`. With a map: either a `<output>.map` sidecar
/// plus a `sourceMappingURL` footer, or (`--embed-source-map`) the map inlined
/// as a `data:` URI in the footer — byte-for-byte what dart-sass writes.
/// `input_url` is the input path as given on the command line.
fn write_css_file(
    output: &Path,
    css: &str,
    map: Option<&SourceMap>,
    input_url: &str,
    stdin_text: Option<&str>,
    shared: &Shared,
) -> Result<(), String> {
    match map {
        Some(map) => {
            // The sidecar lives next to the CSS as `<output>.map`; the footer URL
            // is its basename (dart writes e.g. `out.css.map` and footers
            // `out.css.map`). An embedded map keeps the same relative sources.
            let map_path = append_ext(output, "map");
            // Both the map's `file` and the footer's URL are URLs, not paths:
            // dart percent-encodes the basename (`out%20file%231.css`).
            let file = encode_url_segment(&path_basename(output));
            let sources = adjust_sources(
                &map.sources,
                input_url,
                stdin_text,
                &map_path,
                shared.source_map_urls,
            );
            let map_json = dart_map_json(
                Some(&file),
                &sources,
                map.sources_content.as_deref(),
                &map.mappings,
            );
            if shared.embed_source_map {
                let css = append_source_map_footer(css, &data_uri(&map_json), shared.style);
                write_file(output, css.as_bytes())
            } else {
                // The map goes first (dart's order too): if it cannot be
                // written, no CSS pointing at a missing map gets published.
                let map_url = encode_url_segment(&path_basename(&map_path));
                let css = append_source_map_footer(css, &map_url, shared.style);
                write_file(&map_path, map_json.as_bytes())?;
                write_file(output, css.as_bytes())
            }
        }
        None => {
            // dart terminates a CSS FILE with exactly one newline, an empty
            // stylesheet included (`\n` alone); only stdout gets nothing for
            // empty output. The library API omits the newline.
            let css = format!("{css}\n");
            write_file(output, css.as_bytes())
        }
    }
}

/// dart's `sourceMappingURL` footer. The library CSS has no trailing newline,
/// so EXPANDED appends `\n\n/*# … */\n` (the line terminator plus dart's blank
/// separator line, yielding `…}\n\n/*# … */\n`); COMPRESSED appends
/// `/*# … */\n` with no leading newline. Any `*/` in the URL is escaped as
/// `%2A/` so it cannot terminate the comment early.
fn append_source_map_footer(css: &str, url: &str, style: OutputStyle) -> String {
    let url = url.replace("*/", "%2A/");
    let mut out = String::with_capacity(css.len() + url.len() + 32);
    out.push_str(css);
    match style {
        OutputStyle::Expanded => out.push_str(&format!("\n\n/*# sourceMappingURL={url} */\n")),
        OutputStyle::Compressed => out.push_str(&format!("/*# sourceMappingURL={url} */\n")),
    }
    out
}

/// dart's error stylesheet (`--error-css`): the ASCII-rendered diagnostic as a
/// leading comment, then a `body::before` whose `content` shows the full
/// diagnostic in the browser. `rendered` is the error as printed to the
/// terminal (Unicode glyphs unless `--no-unicode`); `ascii` the same error
/// rendered with the ASCII glyph set.
fn error_css(rendered: &str, ascii: &str) -> String {
    let ascii = ascii.trim_end_matches('\n');
    let rendered = rendered.trim_end_matches('\n');
    // `*/` inside the message would close the comment; dart swaps the slash
    // for U+2215 DIVISION SLASH.
    let comment = ascii.replace("*/", "*\u{2215}").replace('\n', "\n * ");
    let mut content = String::with_capacity(rendered.len() + 32);
    for c in rendered.chars() {
        match c {
            '"' => content.push_str("\\\""),
            '\\' => content.push_str("\\\\"),
            '\n' => content.push_str("\\a "),
            c if !c.is_ascii() => content.push_str(&format!("\\{:x} ", c as u32)),
            c => content.push(c),
        }
    }
    format!(
        "/* {comment} */\n\n\
         body::before {{\n  \
         font-family: \"Source Code Pro\", \"SF Mono\", Monaco, Inconsolata, \"Fira Mono\",\n      \
         \"Droid Sans Mono\", monospace, monospace;\n  \
         white-space: pre;\n  \
         display: block;\n  \
         padding: 1em;\n  \
         margin-bottom: 1em;\n  \
         border-bottom: 2px solid black;\n  \
         content: \"{content}\";\n\
         }}\n"
    )
}

/// The inline form of a source map (`--embed-source-map`): dart's
/// `Uri.dataFromString` output, i.e. `data:application/json;charset=utf-8,`
/// followed by the JSON with every byte outside the URI "uric" set
/// (unreserved + sub-delims + `;/?:@&=+$,`) percent-encoded as uppercase `%XX`.
fn data_uri(json: &str) -> String {
    format!("data:application/json;charset=utf-8,{}", uric_encode(json))
}

/// Percent-encode `s` the way dart's `Uri.dataFromString` does: every byte
/// outside the URI "uric" set (unreserved + sub-delims + `;/?:@&=+$,`) becomes
/// uppercase `%XX`.
fn uric_encode(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for b in s.bytes() {
        let keep = b.is_ascii_alphanumeric()
            || matches!(
                b,
                b'-' | b'.'
                    | b'_'
                    | b'~'
                    | b'!'
                    | b'*'
                    | b'\''
                    | b'('
                    | b')'
                    | b';'
                    | b'/'
                    | b'?'
                    | b':'
                    | b'@'
                    | b'&'
                    | b'='
                    | b'+'
                    | b'$'
                    | b','
            );
        if keep {
            out.push(b as char);
        } else {
            out.push('%');
            out.push(hex_upper(b >> 4));
            out.push(hex_upper(b & 0xf));
        }
    }
    out
}

/// Serialize the map JSON in dart-sass's exact field order:
/// `version, sourceRoot:"", sources, names:[], mappings[, file][, sourcesContent]`.
/// Hand-built (zero-dep) with the same string escaping dart uses. `file` is
/// omitted for a map embedded in stdout output, as dart does.
fn dart_map_json(
    file: Option<&str>,
    sources: &[String],
    contents: Option<&[String]>,
    mappings: &str,
) -> String {
    let mut s = String::from("{\"version\":3,\"sourceRoot\":\"\",\"sources\":[");
    for (i, src) in sources.iter().enumerate() {
        if i > 0 {
            s.push(',');
        }
        json_str(src, &mut s);
    }
    s.push_str("],\"names\":[],\"mappings\":");
    json_str(mappings, &mut s);
    if let Some(file) = file {
        s.push_str(",\"file\":");
        json_str(file, &mut s);
    }
    if let Some(contents) = contents {
        s.push_str(",\"sourcesContent\":[");
        for (i, c) in contents.iter().enumerate() {
            if i > 0 {
                s.push(',');
            }
            json_str(c, &mut s);
        }
        s.push(']');
    }
    s.push('}');
    s
}

/// Append a JSON string literal (quotes + escaping) to `out`, matching the
/// library's `sourcemap::json_str` so map fields are byte-identical to dart.
fn json_str(value: &str, out: &mut String) {
    out.push('"');
    for c in value.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            '\u{08}' => out.push_str("\\b"),
            '\u{0c}' => out.push_str("\\f"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
}

/// The basename (last path component) of `p` as a lossy string.
fn path_basename(p: &Path) -> String {
    p.file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_else(|| p.to_string_lossy().into_owned())
}

/// `<p>.<ext>` — append a new extension component (e.g. `out.css` -> `out.css.map`).
fn append_ext(p: &Path, ext: &str) -> PathBuf {
    let mut s = p.as_os_str().to_os_string();
    s.push(".");
    s.push(ext);
    PathBuf::from(s)
}

/// Rewrite each source URL to dart's form for the chosen `--source-map-urls`:
/// `relative` = the lexically-normalized path from the `.map` file's directory
/// to the source (URL-encoded); `absolute` = a canonicalized `file://` URL.
/// The library hands us the input path(s) as stamped during eval (the entry is
/// `input_url`); we adjust each one the same way dart does. A stdin entry has
/// no path: dart records its text as a `data:;charset=utf-8,…` URI.
fn adjust_sources(
    sources: &[String],
    input_url: &str,
    stdin_text: Option<&str>,
    map_path: &Path,
    mode: SourceMapUrls,
) -> Vec<String> {
    let cwd = sasso::__private::canonicalize_fs_path(&std::env::current_dir().unwrap_or_default());
    let map_dir = match mode {
        SourceMapUrls::Relative => {
            let dir = normalize_path(&cwd.join(map_path.parent().unwrap_or(Path::new(""))));
            // On Windows, `map_path` itself may be an absolute path typed with
            // an 8.3 short segment (e.g. `RUNNER~1`); resolving its directory
            // matches `FsImporter`'s canonical keys while `relative_path` still
            // compares casing insensitively. Keep macOS `map_dir` lexical so
            // `MySub/main.scss` -> `mysub/out.css` emits `../MySub/main.scss`.
            #[cfg(windows)]
            let dir = sasso::__private::canonicalize_fs_path(&dir);
            Some(dir)
        }
        SourceMapUrls::Absolute => None,
    };
    sources
        .iter()
        .map(|src| {
            // The entry source equals `input_url`; imports carry their own paths.
            let is_entry = src == "stdin" || src == input_url;
            if let (true, Some(text)) = (is_entry, stdin_text) {
                return format!("data:;charset=utf-8,{}", uric_encode(text));
            }
            // Treat each as a filesystem path relative to cwd.
            let raw: &str = if src == "stdin" { input_url } else { src.as_str() };
            let joined = normalize_path(&cwd.join(raw));
            let abs = if is_entry {
                sasso::__private::canonicalize_fs_path(&joined)
            } else {
                joined
            };
            match map_dir.as_deref() {
                None => file_url(&abs),
                Some(dir) => match relative_path(dir, &abs) {
                    Some(rel) => encode_url_path(&rel),
                    // A source on another drive or share: dart's `p.relative`
                    // returns the absolute path there and `p.toUri` spells it
                    // as a `file:` URL. A `..` chain across roots would name
                    // nothing at all.
                    None => file_url(&abs),
                },
            }
        })
        .collect()
}

/// A path reduced to the key the two directory-relationship tests compare —
/// "is this file inside the destination" and "is its destination itself".
///
/// On Windows the filesystem is case-insensitive and `Src:src/css` names one
/// directory two ways, so the CLI directory-relationship and watch-directory
/// dedup tests fold case to recognize them as the same path even when user
/// CLI spelling differs from on-disk casing (`FsImporter` resolves real
/// on-disk casing instead of lowercasing, #332). Everywhere else the path is
/// compared as written, again like dart — which case-folds for no other
/// style, not even on a case-insensitive macOS volume. The key is lexical
/// either way: no `realpath`, so a symlink is not resolved.
fn path_key_in(style: pathstyle::Style, p: &Path) -> PathBuf {
    match style {
        pathstyle::Style::Windows => PathBuf::from(p.to_string_lossy().to_lowercase()),
        pathstyle::Style::Posix => p.to_path_buf(),
    }
}

/// [`path_key_in`] under this platform's rules.
fn path_key(p: &Path) -> PathBuf {
    path_key_in(pathstyle::HOST, p)
}

/// Is the key `p_key` the key `dir_key` itself, or one inside it?
///
/// `starts_with` compares whole COMPONENTS, so `src2` is not inside `src` —
/// a string prefix would make `.:cssx` skip a tree it never writes to.
///
/// Both arguments are [`path_key_in`] output, not raw paths. Keeping the
/// keying out of here is what lets `expand_dir` key the destination once
/// instead of once per file; the style question lives in `path_key_in`, and
/// these two rules are then pure comparisons.
fn key_inside(dir_key: &Path, p_key: &Path) -> bool {
    p_key.starts_with(dir_key)
}

/// Is the destination nested STRICTLY inside the source tree — the case where
/// a second run would mirror the output directory into itself?
///
/// Equal is not nested: `sasso dir` is `dir:dir`, and it still compiles every
/// file. Both arguments are [`path_key_in`] output.
fn dest_nested_in_src(src_key: &Path, dest_key: &Path) -> bool {
    dest_key != src_key && key_inside(src_key, dest_key)
}

/// The two directory-relationship rules, asked of BOTH styles.
///
/// Item 2 of #172: the case-folding half of `path_key` was covered for
/// diagnostic path spelling (`pathstyle`, 29 tests) and for the watch
/// snapshot's directory key, but not for the use it was filed about — "is
/// this file inside the destination". It was `#[cfg(windows)]`-gated, so a
/// POSIX run compiled the other body and had nothing to check.
///
/// The POSIX column is measured against dart-sass 1.104.1 on macOS, with a
/// stylesheet already sitting in the destination:
///
/// ```text
///   sass Src:src/css   ->  src/css/a.css AND src/css/css/old.css
///   sass src:src/css   ->  src/css/a.css only
/// ```
///
/// The first is the proof that dart does NOT fold case off Windows, even on
/// a case-insensitive volume where `Src/` and `src/` are one directory on
/// disk: it read the two spellings as two trees, called the destination not
/// nested, and mirrored the destination into itself.
#[cfg(test)]
mod dir_pair_tests {
    use super::{dest_nested_in_src, key_inside, path_key_in};
    use crate::pathstyle::Style;
    use std::path::{Path, PathBuf};

    /// A path as the loop would key it. The style is the ONLY thing that
    /// differs between platforms here, which is why it is the only thing
    /// these tests vary.
    fn k(style: Style, p: &str) -> PathBuf {
        path_key_in(style, Path::new(p))
    }

    /// `Src:src/css` — one directory under two spellings.
    #[test]
    fn case_decides_nesting_only_under_the_windows_rules() {
        for (style, nested) in [(Style::Windows, true), (Style::Posix, false)] {
            assert_eq!(
                dest_nested_in_src(&k(style, "/w/Src"), &k(style, "/w/src/css")),
                nested,
                "{style:?}: Src:src/css",
            );
        }
    }

    /// The same fold, for the per-file question the loop asks.
    #[test]
    fn a_file_is_inside_the_destination_by_the_same_rules() {
        for (style, inside) in [(Style::Windows, true), (Style::Posix, false)] {
            assert_eq!(
                key_inside(&k(style, "/w/src/CSS"), &k(style, "/w/src/css/old.scss")),
                inside,
                "{style:?}: is src/css/old.scss under src/CSS",
            );
        }
    }

    /// …and for "is this file its own destination", which the loop asks as an
    /// equality between two keys.
    #[test]
    fn a_file_is_its_own_destination_by_the_same_rules() {
        for (style, same) in [(Style::Windows, true), (Style::Posix, false)] {
            assert_eq!(
                k(style, "/w/DIR/plain.css") == k(style, "/w/dir/plain.css"),
                same,
                "{style:?}: DIR/plain.css vs dir/plain.css",
            );
        }
    }

    /// Equal is not nested, or `sasso dir` (which is `dir:dir`) would skip
    /// every file it was asked to compile.
    #[test]
    fn a_destination_equal_to_the_source_is_not_nested() {
        for style in [Style::Posix, Style::Windows] {
            assert!(!dest_nested_in_src(&k(style, "/w/dir"), &k(style, "/w/dir")));
        }
        // …and under Windows, not even spelled differently.
        assert!(!dest_nested_in_src(
            &k(Style::Windows, "/w/Dir"),
            &k(Style::Windows, "/w/dir")
        ));
    }

    /// Nesting is by whole components: a sibling whose name merely starts
    /// with the source's is not inside it. Without this, `.:cssx` would skip
    /// everything under a directory it never writes to.
    #[test]
    fn a_prefix_of_a_name_is_not_a_parent() {
        for style in [Style::Posix, Style::Windows] {
            assert!(!dest_nested_in_src(&k(style, "/w/src"), &k(style, "/w/src2")));
            assert!(!key_inside(&k(style, "/w/src"), &k(style, "/w/src2/a.scss")));
        }
    }

    /// It is the DESTINATION that bounds the skip, not an intermediate
    /// directory: `.:css/deep` still compiles `css/stale.scss`.
    #[test]
    fn only_what_is_under_the_destination_is_skipped() {
        let style = Style::Posix;
        let dest = k(style, "/w/css/deep");
        assert!(key_inside(&dest, &k(style, "/w/css/deep/old.scss")));
        assert!(!key_inside(&dest, &k(style, "/w/css/stale.scss")));
    }
}

/// Lexically normalize a path: resolve `.`/`..` components without touching the
/// filesystem (so it works for paths that may not exist yet), like dart's URL
/// normalization. Keeps it absolute if it started absolute.
fn normalize_path(p: &Path) -> PathBuf {
    use std::path::Component;
    let mut out: Vec<Component<'_>> = Vec::new();
    for comp in p.components() {
        match comp {
            Component::CurDir => {}
            Component::ParentDir => {
                if matches!(out.last(), Some(Component::Normal(_))) {
                    out.pop();
                } else if !matches!(out.last(), Some(Component::RootDir | Component::Prefix(_))) {
                    out.push(comp);
                }
            }
            c => out.push(c),
        }
    }
    out.iter().collect()
}

/// The relative path from directory `base` to `target`, as forward-slash
/// segments (dart emits `/`-separated source URLs on every platform). Both must
/// be normalized absolute paths.
///
/// `None` when the two have no relative spelling: different Windows drives or
/// shares. The comparison is the platform's, not the string's — a canonical key
/// is lowercased on Windows while the working directory is not, and comparing
/// those literally is #146.
/// The entry stylesheet's path as dart spells it in a stack frame: lexically
/// normalized, then relative to the working directory in the platform's
/// separator — `p.prettyUri`, the same rule every LOADED file's frame goes
/// through.
///
/// dart makes no exception for the entry, so the spelling on the command line
/// does not survive into a diagnostic: `./src/a.scss`, `src/../src/a.scss`,
/// `src//a.scss` and an absolute path all report `src/a.scss` from that
/// directory. We used to echo the argument verbatim (#151), which on Windows
/// also left the entry `/`-separated while every loaded file beside it was
/// `\`-separated — one warning block, two spellings.
///
/// The value also reaches `adjust_sources` as the source map's entry, which is
/// safe in both of its uses: it re-derives each url from `cwd.join(src)`, so a
/// respelling normalizes to the same absolute path, and its stdin test compares
/// against `-`, which never gets here.
fn entry_display_url(cwd: &Path, path: &Path) -> String {
    let abs = normalize_path(&cwd.join(path));
    pathstyle::pretty(pathstyle::HOST, &abs.to_string_lossy(), &cwd.to_string_lossy())
}

fn relative_path(base: &Path, target: &Path) -> Option<String> {
    let base = base.to_string_lossy();
    let target = target.to_string_lossy();
    pathstyle::relative_parts(pathstyle::HOST, &base, &target).map(|parts| parts.join("/"))
}

/// A `file://` URL for an absolute path, percent-encoding each segment the way
/// dart's `Uri` does (and forward-slash separated).
fn file_url(abs: &Path) -> String {
    use std::path::Component;
    let mut s = String::from("file://");
    for comp in abs.components() {
        match comp {
            Component::RootDir => {}
            // Windows prefixes, spelled as dart's `Uri.file` does: a drive is
            // the first segment (`file:///C:/…`), a UNC share is the authority
            // (`file://server/share/…`); verbatim (`\\?\`) forms drop the marker.
            Component::Prefix(prefix) => {
                use std::path::Prefix;
                match prefix.kind() {
                    Prefix::Disk(letter) | Prefix::VerbatimDisk(letter) => {
                        s.push('/');
                        s.push(letter as char);
                        s.push(':');
                    }
                    Prefix::UNC(server, share) | Prefix::VerbatimUNC(server, share) => {
                        s.push_str(&encode_url_segment(&server.to_string_lossy()));
                        s.push('/');
                        s.push_str(&encode_url_segment(&share.to_string_lossy()));
                    }
                    Prefix::Verbatim(rest) | Prefix::DeviceNS(rest) => {
                        s.push('/');
                        s.push_str(&encode_url_segment(&rest.to_string_lossy()));
                    }
                }
            }
            c => {
                s.push('/');
                s.push_str(&encode_url_segment(&c.as_os_str().to_string_lossy()));
            }
        }
    }
    s
}

/// The local path a canonical URL names, or `None` when this cannot say.
///
/// The inverse of [`file_url`], deliberately partial: a non-`file:` URL from a
/// custom importer has no path, and neither does a relative one.
///
/// # What `None` means, per caller
///
/// It is read in opposite directions, which the doc here used to get wrong by
/// naming only the first:
///
/// | caller | `None` means | direction |
/// |---|---|---|
/// | [`RecordingImporter::loaded_paths`] — `--update` freshness | "unknowable input, rebuild" | safe: costs one extra write |
/// | [`RecordingImporter::load`] — the watch's pre-read stamp | no stamp is recorded for that file | NOT safe: a save landing mid-read is not seen |
///
/// Latent rather than live, because the `file:` arm below is unreachable
/// today: `FsImporter`'s canonical form IS the absolute filesystem path, so
/// every canonical the binary sees takes the first arm. Measured by
/// instrumenting both arms and running the CLI suite — 11 hits on the path
/// arm, 0 on the `file:` one — so the second column is a warning about a
/// future importer, not a bug anyone can reach now.
///
/// Reading the canonical as a URL was this function's FIRST bug: every
/// dependency parsed as `None`, the list came back empty, and `--update`
/// reported a stale output as fresh — passing the "nothing changed" test while
/// failing the one the flag exists for. Hence the arm order.
fn url_to_path(url: &str) -> Option<PathBuf> {
    if !url.starts_with("file:") {
        let p = Path::new(url);
        return p.is_absolute().then(|| p.to_path_buf());
    }
    // One line, because the decoder lives in the `sasso` crate. This file had
    // the third copy of it (#188, after #163 unified the other two), with its
    // own `percent_decode` beside it, and it had drifted the same way the
    // others had: it declined a `localhost` authority, and it declined a UNC
    // form that `pathstyle` resolves on Windows and correctly refuses on
    // POSIX. The strict reading is the right one here — this path is about to
    // be `stat`ed.
    sasso::file_url_to_path(url).map(PathBuf::from)
}

/// [`url_to_path`], including the arm production cannot reach.
///
/// The `file:` arm is unreachable today — `FsImporter` hands back absolute
/// paths, so the CLI suite hits it 0 times — which is exactly why it needs
/// cases of its own. Dead-but-defensive code that nobody checks is how the
/// third copy of the decoder drifted from the other two without anyone
/// noticing (#188).
#[cfg(test)]
mod url_to_path_tests {
    use super::url_to_path;
    use std::path::PathBuf;

    fn at(url: &str) -> Option<PathBuf> {
        url_to_path(url)
    }

    /// An absolute path, spelled the way THIS platform spells one.
    ///
    /// `/w/a` is not absolute on Windows: `Path::is_absolute` wants a prefix
    /// as well as a root there, so a bare rooted path answers `false`. The
    /// function under test asks the host (`is_absolute`, and `file_url_to_path`
    /// through `pathstyle::HOST`), so its tests have to as well — a POSIX
    /// spelling here would pass on this machine and fail the Windows job.
    #[cfg(unix)]
    const ABS: &str = "/w/src/a.scss";
    #[cfg(windows)]
    const ABS: &str = r"C:\w\src\a.scss";

    /// A decoded `file:` URL, spelled for this platform: `pathstyle` emits
    /// `\` under `Style::Windows` and roots a driveless path at `\`.
    fn want(posix: &str) -> Option<PathBuf> {
        #[cfg(unix)]
        {
            Some(PathBuf::from(posix))
        }
        #[cfg(windows)]
        {
            Some(PathBuf::from(posix.replace('/', "\\")))
        }
    }

    /// The arm that actually runs: a canonical IS an absolute path.
    #[test]
    fn an_absolute_path_is_its_own_answer() {
        assert_eq!(at(ABS), Some(PathBuf::from(ABS)));
        // …and a relative one names nothing to stat.
        assert_eq!(at("src/a.scss"), None);
        assert_eq!(at(""), None);
    }

    /// A custom importer's canonical has no filesystem path, and `--update`
    /// reads that as "unknowable input, rebuild".
    #[test]
    fn a_non_file_scheme_has_no_path() {
        assert_eq!(at("myscheme:thing"), None);
        assert_eq!(at("https://example.com/a.scss"), None);
        // `stdin` is the evaluator's synthetic name, not a path.
        assert_eq!(at("stdin"), None);
    }

    /// The `file:` arm, through the shared decoder.
    #[test]
    fn a_file_url_decodes_the_way_the_rest_of_the_crate_does() {
        assert_eq!(at("file:///w/a.scss"), want("/w/a.scss"));
        // A space arrives percent-encoded; a path that keeps `%20` is a path
        // nobody has.
        assert_eq!(at("file:///my%20docs/a.scss"), want("/my docs/a.scss"));
    }

    /// The drift this file's own copy had, now impossible to have on one side:
    /// `localhost` is this machine, exactly as the empty authority is.
    #[test]
    fn a_localhost_authority_is_this_machine() {
        assert_eq!(at("file://localhost/w/a.scss"), want("/w/a.scss"));
    }

    /// A UNC authority is a Windows spelling: no such path exists on POSIX,
    /// and `None` is the safe answer there for both callers.
    #[test]
    #[cfg(unix)]
    fn a_unc_authority_is_not_a_posix_path() {
        assert_eq!(at("file://server/share/a.scss"), None);
    }

    /// …and on Windows it IS a path. The copy this file used to carry refused
    /// it on every platform, including the one that can open it — which is
    /// half of #188 and the half no POSIX machine can check.
    #[test]
    #[cfg(windows)]
    fn a_unc_authority_is_a_windows_path() {
        assert_eq!(
            at("file://server/share/a.scss"),
            Some(PathBuf::from(r"\\server\share\a.scss"))
        );
    }

    /// The strings the `#[cfg(windows)]` arms above assert, pinned HERE —
    /// on every platform.
    ///
    /// Those arms run on one machine in CI and on none of ours, so their
    /// expected values are predictions. `Style` is a value precisely so a
    /// prediction like that can be checked anywhere: this asserts the same
    /// four answers against `Style::Windows` directly, and it caught the
    /// first draft of the UNC arm above, which had `\\\\server` — a raw
    /// string does not process escapes, so the literal carried four
    /// backslashes where the path has two.
    ///
    /// `want()` is the same rule as a `/` -> `\` replacement, which is why
    /// the first three can be written that way and the UNC one cannot.
    #[test]
    fn the_windows_arms_expect_what_the_windows_rules_produce() {
        use crate::pathstyle::{file_url_path, Style};
        let win = |url: &str| file_url_path(Style::Windows, url);
        assert_eq!(win("file:///w/a.scss").as_deref(), Some(r"\w\a.scss"));
        assert_eq!(win("file://localhost/w/a.scss").as_deref(), Some(r"\w\a.scss"));
        assert_eq!(
            win("file:///my%20docs/a.scss").as_deref(),
            Some(r"\my docs\a.scss")
        );
        assert_eq!(
            win("file://server/share/a.scss").as_deref(),
            Some(r"\\server\share\a.scss")
        );
    }

    /// Undecodable bytes are refused rather than substituted: a name with
    /// U+FFFD in it is a different name, and this path is about to be
    /// `stat`ed.
    #[test]
    fn a_name_that_is_not_utf8_is_not_guessed_at() {
        assert_eq!(at("file:///w/a%FFb.scss"), None);
    }
}

/// Percent-encode a forward-slash-separated relative URL path (keeping the `/`).
fn encode_url_path(path: &str) -> String {
    path.split('/')
        .map(encode_url_segment)
        .collect::<Vec<_>>()
        .join("/")
}

/// Percent-encode one URL path segment exactly like dart's `Uri`: keep the
/// unreserved set (`A-Za-z0-9-._~`), the sub-delims (`!$&'()*+,;=`) and `@`;
/// percent-encode every other byte (UTF-8) as uppercase `%XX`.
fn encode_url_segment(seg: &str) -> String {
    let mut out = String::with_capacity(seg.len());
    for b in seg.bytes() {
        let keep = b.is_ascii_alphanumeric()
            || matches!(
                b,
                b'-' | b'.'
                    | b'_'
                    | b'~'
                    | b'!'
                    | b'$'
                    | b'&'
                    | b'\''
                    | b'('
                    | b')'
                    | b'*'
                    | b'+'
                    | b','
                    | b';'
                    | b'='
                    | b'@'
            );
        if keep {
            out.push(b as char);
        } else {
            out.push('%');
            out.push(hex_upper(b >> 4));
            out.push(hex_upper(b & 0xf));
        }
    }
    out
}

fn hex_upper(nibble: u8) -> char {
    match nibble {
        0..=9 => (b'0' + nibble) as char,
        _ => (b'A' + (nibble - 10)) as char,
    }
}

#[cfg(test)]
mod silenced_tests {
    use super::{parse_silenced, DEPRECATION_IDS};

    // That every id the evaluator emits is on the list, and that the list is
    // dart's whole enum, is checked beside the list in `core/src/deprecation.rs`.
    #[test]
    fn every_listed_id_is_accepted() {
        for id in DEPRECATION_IDS {
            let mut into = Vec::new();
            assert!(
                parse_silenced(id, &mut into).is_ok(),
                "parse_silenced rejected {id:?}"
            );
        }
    }

    #[test]
    fn an_unknown_id_is_still_rejected() {
        let mut into = Vec::new();
        assert!(parse_silenced("no-such-deprecation", &mut into).is_err());
        assert!(parse_silenced("", &mut into).is_err());
    }
}
