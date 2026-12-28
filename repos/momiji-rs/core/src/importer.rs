//! The `Importer` trait plus the built-in filesystem importer (`FsImporter`)
//! and its dart-faithful partial / index / import-only resolver.

use std::path::{Path, PathBuf};

use crate::Syntax;

/// An opaque, importer-defined canonical identifier for a resolved stylesheet.
///
/// Two URLs that canonicalize to the same `CanonicalUrl` are the SAME loaded
/// file — it is the module-cache / dedup key. What "canonical" *means* is the
/// importer's to define; sasso only uses it as an `Eq`/`Hash` key. For
/// [`FsImporter`] it is the absolute filesystem path. The field is private so
/// constraints/normalization can be added later without an API break.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct CanonicalUrl(String);

impl CanonicalUrl {
    /// Wrap an importer-chosen canonical identifier.
    pub fn new(url: impl Into<String>) -> Self {
        CanonicalUrl(url.into())
    }

    /// The underlying string.
    pub fn as_str(&self) -> &str {
        &self.0
    }
}

/// The source an [`Importer::load`] produced for a [`CanonicalUrl`] — dart-sass's
/// `ImporterResult`.
#[derive(Clone, Debug)]
pub struct ImporterResult {
    /// The stylesheet source text.
    pub contents: String,
    /// The syntax `contents` should be parsed with (SCSS / indented / plain CSS).
    pub syntax: Syntax,
    /// The URL to record for this source in generated source maps (dart-sass
    /// `ImporterResult.sourceMapUrl`); `None` falls back to the canonical URL.
    pub source_map_url: Option<String>,
}

/// A real importer failure — an I/O error, a permission error, an ambiguous
/// match, an invalid URL, … — as distinct from a plain miss. Surfaced as an
/// actionable compile [`crate::Error`], never silently treated as "not found".
#[derive(Clone, Debug)]
pub struct ImporterError {
    /// Human-readable description, used as the compile error message.
    pub message: String,
}

/// Context passed to [`Importer::canonicalize`] (dart-sass's `CanonicalizeContext`).
pub struct CanonicalizeContext<'a> {
    /// `true` when resolving an `@import` (which additionally considers
    /// import-only `*.import.{scss,sass}` files), `false` for `@use`/`@forward`.
    pub from_import: bool,
    /// The canonical URL of the stylesheet containing the rule being resolved,
    /// if any (`None` only when there is no containing file). Relative URLs
    /// resolve against it.
    pub containing_url: Option<&'a CanonicalUrl>,
}

/// Resolves `@use` / `@forward` / `@import` URLs in dart-sass's two phases.
///
/// [`canonicalize`](Importer::canonicalize) maps a (possibly relative,
/// extension-less) URL to a stable canonical identity WITHOUT loading it (the
/// result is the module-cache key); [`load`](Importer::load) then fetches that
/// identity's source. Both methods distinguish three outcomes: `Ok(Some(_))` =
/// handled; `Ok(None)` = this importer doesn't handle the URL; `Err(_)` =
/// handled but failed (a real, reportable error).
///
/// Implementing this gives the caller full control over where partials come
/// from — and, crucially, keeps all file access on the caller's side of a
/// sandbox boundary.
pub trait Importer {
    /// Map `url` to its canonical identity, or `Ok(None)` if this importer
    /// cannot resolve it. MUST NOT load the file.
    fn canonicalize(
        &self,
        url: &str,
        ctx: &CanonicalizeContext<'_>,
    ) -> Result<Option<CanonicalUrl>, ImporterError>;

    /// Load the source for a [`CanonicalUrl`] previously returned by
    /// [`canonicalize`](Importer::canonicalize); `Ok(None)` if it can no longer
    /// be found.
    fn load(&self, canonical: &CanonicalUrl) -> Result<Option<ImporterResult>, ImporterError>;
}

/// A filesystem [`Importer`] resolving Sass partials (`_name.scss`,
/// `name/_index.scss`) against a list of load paths.
///
/// Intended for CLI/standalone use; an embedder inside a sandbox should
/// supply its own [`Importer`] that routes through the sandbox's file
/// capability instead of touching the disk directly.
pub struct FsImporter {
    load_paths: Vec<PathBuf>,
    dependencies: DependencySet,
    #[cfg(any(windows, target_os = "macos"))]
    real_case_cache: RealCaseCache,
}

impl FsImporter {
    /// Create an importer that searches `load_paths` in order.
    pub fn new(load_paths: Vec<PathBuf>) -> Self {
        FsImporter {
            load_paths,
            dependencies: DependencySet::default(),
            #[cfg(any(windows, target_os = "macos"))]
            real_case_cache: RealCaseCache::default(),
        }
    }

    /// The files this importer has resolved through a load path so far (see
    /// [`DependencySet`]): a shared handle that keeps filling in as the compile
    /// proceeds, so a diagnostic handler can consult it mid-compile. The record
    /// is per compilation, not per importer: hand it to
    /// [`crate::Options::with_quiet_deps`] and each compile starts it afresh.
    pub fn dependencies(&self) -> DependencySet {
        self.dependencies.clone()
    }
}

/// The files a [`FsImporter`] resolved through a load path — dart-sass's
/// "dependencies", the stylesheets `--quiet-deps` silences compiler warnings
/// from — keyed by canonical URL (what [`crate::WarnEvent::path`] carries).
///
/// dart's rule is about how a file was RESOLVED, not where it lives: a file
/// reached through a load path is a dependency, and so is anything a
/// dependency loads relatively; a file the entry (or any non-dependency) loads
/// relatively is not, even if it happens to sit under a load-path directory.
/// Clones share one set. A file reached both ways within one compilation
/// counts as a dependency (the record is a set, not a per-load trace).
///
/// The record is per compilation: a compile that receives the set through
/// [`crate::Options::with_quiet_deps`] starts it empty and, if it was itself
/// started from inside another compile (a warn handler running a nested
/// `compile` with the same importer), hands the outer compile's record back
/// when it finishes. A set shared by CONCURRENT compiles is not meaningful.
#[derive(Clone)]
pub struct DependencySet(std::sync::Arc<std::sync::Mutex<DependencyState>>);

impl std::fmt::Debug for DependencySet {
    /// Formats through [`DependencySet::lock`] (a derived impl would lock the
    /// mutex directly, which is the one access that must not happen with the
    /// arena active).
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self.lock() {
            Some((_paused, st)) => f
                .debug_struct("DependencySet")
                .field("set", &st.set)
                .field("depth", &st.depth)
                .finish(),
            None => f.write_str("DependencySet(<poisoned>)"),
        }
    }
}

impl Default for DependencySet {
    /// An empty set. Allocated with the bump arena paused, like every other
    /// access (see [`DependencySet::lock`]), so a set constructed from inside
    /// a compile does not have its `Arc` reclaimed by that compile's arena
    /// reset while the set lives on. (The library pauses the arena around
    /// importer, warn-handler, and host-function callbacks as well, so this
    /// guards the type on its own terms rather than relying on that.)
    fn default() -> Self {
        let _paused = crate::arena::pause();
        DependencySet(std::sync::Arc::new(std::sync::Mutex::new(
            DependencyState::default(),
        )))
    }
}

#[derive(Default, Debug)]
struct DependencyState {
    set: std::collections::HashSet<String>,
    /// How many compiles scoped on this set are running (nested ones count).
    depth: usize,
}

impl DependencySet {
    /// Lock the state with the bump arena paused. The set outlives any one
    /// compile, so nothing it owns may live in a compile's arena — and the
    /// std `Mutex` allocates its OS mutex lazily on FIRST lock: with the CLI's
    /// `ScopedAlloc` installed, a first lock from inside a compile would put
    /// that mutex in the arena, which the compile resets on the way out, and
    /// the next lock (the error-CSS re-render, a nested compile, the drop of
    /// the importer) would touch freed memory. Every access goes through here,
    /// and the guard is returned so the caller's own allocations under it
    /// (an inserted key) stay off the arena as well.
    fn lock(&self) -> Option<(crate::arena::Paused, std::sync::MutexGuard<'_, DependencyState>)> {
        let paused = crate::arena::pause();
        let guard = self.0.lock().ok()?;
        Some((paused, guard))
    }

    /// Whether the file at `canonical` was reached through a load path.
    pub fn is_dependency(&self, canonical: &str) -> bool {
        self.lock()
            .map(|(_paused, st)| st.set.contains(canonical))
            .unwrap_or(false)
    }

    /// Forget every recorded dependency. A compile scoped on this set (see
    /// [`crate::Options::with_quiet_deps`]) does this itself when it starts;
    /// an embedder reading the set by hand should do it between compiles.
    pub fn clear(&self) {
        if let Some((_paused, mut st)) = self.lock() {
            st.set.clear();
        }
    }

    /// Record `canonical` as a dependency. [`FsImporter`] calls this from its
    /// own resolution; an embedder whose importer resolves load paths itself —
    /// the wasm bridge, whose host does every file lookup — marks each
    /// dependency here, so `quietDeps` follows dart's provenance rule rather
    /// than guessing from where a file happens to live.
    pub fn mark(&self, canonical: &str) {
        if let Some((_paused, mut st)) = self.lock() {
            st.set.insert(canonical.to_string());
        }
    }

    /// Scope the record to the compile that is starting: it begins empty, and
    /// the guard restores the enclosing compile's record when a NESTED compile
    /// ends (an outermost compile leaves its record in place, readable
    /// afterwards).
    pub(crate) fn enter_compile(&self) -> DependencyScope {
        let saved = match self.lock() {
            Some((_paused, mut st)) => {
                st.depth += 1;
                std::mem::take(&mut st.set)
            }
            None => std::collections::HashSet::new(),
        };
        DependencyScope {
            set: self.clone(),
            saved,
        }
    }
}

/// Guard from [`DependencySet::enter_compile`]; see there.
pub(crate) struct DependencyScope {
    set: DependencySet,
    saved: std::collections::HashSet<String>,
}

impl Drop for DependencyScope {
    fn drop(&mut self) {
        if let Some((_paused, mut st)) = self.set.lock() {
            st.depth = st.depth.saturating_sub(1);
            if st.depth > 0 {
                // A nested compile ends: the outer compile's record comes back.
                st.set = std::mem::take(&mut self.saved);
            }
        }
    }
}

impl Importer for FsImporter {
    fn canonicalize(
        &self,
        url: &str,
        ctx: &CanonicalizeContext<'_>,
    ) -> Result<Option<CanonicalUrl>, ImporterError> {
        // dart-sass resolves a relative URL against the containing file's
        // directory first, then the configured load paths. A `CanonicalUrl`
        // here IS the absolute fs path, so the containing dir is its parent; a
        // containing URL with no parent (a bare entry name like `input.scss`)
        // means the current directory — reproducing the old base of
        // `dirname_of(url).unwrap_or_default()` (an empty string => CWD).
        //
        // NB: this `parent()`-based dirname must stay consistent with the
        // evaluator's `dirname_of` (eval/mod.rs), which derives
        // `current_file_dir` (the `@import` cache key) from the same canonical
        // URL — both use `Path::parent` + treat an empty parent as CWD.
        let base_dir: PathBuf = match ctx.containing_url {
            Some(c) => match Path::new(c.as_str()).parent() {
                Some(par) if !par.as_os_str().is_empty() => par.to_path_buf(),
                _ => PathBuf::new(),
            },
            None => PathBuf::new(),
        };
        let bases = std::iter::once(base_dir).chain(self.load_paths.iter().cloned());
        for (i, base) in bases.enumerate() {
            // `@use`/`@forward` (`from_import == false`) never consider
            // `.import` files (those are an `@import`-only escape hatch).
            match resolve_in_base(&base, url, ctx.from_import) {
                Resolution::Found(p) => {
                    // The canonical key is the absolute, lexically normalized
                    // path with real on-disk casing on Windows and macOS
                    // (dart `io.canonicalize`), so the same file loaded via
                    // different URLs is cached once. Symlinks are NOT resolved,
                    // as in dart-sass: a file reached through two links is two
                    // modules, and a source map names the link path (a pnpm
                    // `node_modules/<pkg>` path, not its `.pnpm` target).
                    let key = self.canonicalize_path(&p);
                    // Base 0 is the containing file's directory; anything
                    // else is a load path. A file found through a load path,
                    // or relatively from a file that was, is a dependency.
                    let via_load_path = i > 0;
                    let from_dependency = ctx
                        .containing_url
                        .map(|c| self.dependencies.is_dependency(c.as_str()))
                        .unwrap_or(false);
                    if via_load_path || from_dependency {
                        self.dependencies.mark(&key);
                    }
                    return Ok(Some(CanonicalUrl::new(key)));
                }
                // An error, not a miss: a miss would let a later importer
                // answer with a different file.
                Resolution::Ambiguous(found) => return Err(self.ambiguous(&found)),
                Resolution::NotFound => {}
            }
        }
        Ok(None)
    }

    fn load(&self, canonical: &CanonicalUrl) -> Result<Option<ImporterResult>, ImporterError> {
        let p = Path::new(canonical.as_str());
        match std::fs::read_to_string(p) {
            Ok(contents) => Ok(Some(ImporterResult {
                contents,
                syntax: syntax_for_path(p),
                source_map_url: None,
            })),
            // The file vanished between `canonicalize` and `load` -> a miss.
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(None),
            // Any other read failure (permission, invalid UTF-8, I/O) is a real,
            // reportable error via the `ImporterError` channel, not a misleading
            // "can't find stylesheet".
            Err(e) => Err(ImporterError {
                message: format!("Cannot read {}: {e}", p.display()),
            }),
        }
    }
}

/// The syntax a resolved file should be parsed with, from its extension: a
/// `.sass` file is the indented syntax, anything else (`.scss`) is SCSS.
fn syntax_for_path(p: &Path) -> Syntax {
    match p.extension().and_then(|e| e.to_str()) {
        Some(e) if e.eq_ignore_ascii_case("sass") => Syntax::Sass,
        Some(e) if e.eq_ignore_ascii_case("css") => Syntax::Css,
        _ => Syntax::Scss,
    }
}

/// Outcome of resolving an `@import` argument within a single load path.
enum Resolution {
    /// Exactly one candidate file matched.
    Found(PathBuf),
    /// Two or more candidates matched at the same precedence tier — dart-sass
    /// treats this as an error ("It's not clear which file to import.").
    Ambiguous(Vec<PathBuf>),
    /// No candidate matched in this base directory.
    NotFound,
}

/// Resolve `@import "path"` against `base`, following dart-sass precedence.
///
/// dart-sass tries, in strict order (each "tier" is checked together; if a
/// tier has more than one match it is ambiguous, if it has exactly one that
/// wins, otherwise fall through to the next tier):
///
/// 1. import-only, non-index: `name.import.{scss,sass}` + partials
/// 2. normal, non-index:      `name.{scss,sass}` + partials
/// 3. import-only index:      `name/index.import.{…}` + `_index.import.{…}`
/// 4. normal index:           `name/index.{…}` + `_index.{…}`
///
/// An explicit `.scss`/`.sass` extension keeps only the matching extension but
/// still honours the import-only override (`name.import.scss`).
///
/// We deliberately do **not** resolve plain `.css` files here: importing a CSS
/// file as a stylesheet is a distinct feature (with its own strict-CSS parsing
/// rules) that this build doesn't implement, and treating `foo.css` as a
/// stylesheet would mis-handle constructs that dart-sass rejects.
///
/// An import-only file whose body is only `@forward`/`@use` (the real-world
/// shape — re-exporting another module) is treated as unusable and skipped,
/// since this build has no module system; resolution then falls through to the
/// normal file, matching the output we can actually produce.
fn resolve_in_base(base: &Path, path: &str, allow_import_only: bool) -> Resolution {
    // dart-sass normalizes the URL lexically before touching the filesystem,
    // so `foo/bar/../baz` resolves even when `foo/bar` doesn't exist.
    let normalized = lexical_normalize(path);
    let path = normalized.as_str();
    let p = Path::new(path);
    let dir = match p.parent() {
        Some(par) if !par.as_os_str().is_empty() => base.join(par),
        _ => base.to_path_buf(),
    };
    let file = p.file_name().and_then(|s| s.to_str()).unwrap_or(path);

    // Explicit `.css` extension: only the plain-CSS candidate is considered.
    // (An `@import "x.css"` never reaches here — it's a passthrough upstream —
    // but `@use "x.css"` does.)
    if let Some(stem) = file.strip_suffix(".css") {
        return match tier_exact(&dir, stem, &["css"], false) {
            Tier::One(p) => Resolution::Found(p),
            Tier::Many(found) => Resolution::Ambiguous(found),
            Tier::None => Resolution::NotFound,
        };
    }

    // Explicit `.scss`/`.sass` extension: only that extension is considered.
    let explicit_ext = [".scss", ".sass"].into_iter().find(|ext| file.ends_with(ext));

    if let Some(ext) = explicit_ext {
        let stem = &file[..file.len() - ext.len()];
        // Strip the leading dot so `ext` is e.g. "scss".
        let ext = &ext[1..];
        // Tier 1: import-only override for the explicit extension.
        if allow_import_only {
            match tier_exact(&dir, stem, &[ext], true) {
                Tier::One(p) => return Resolution::Found(p),
                Tier::Many(found) => return Resolution::Ambiguous(found),
                Tier::None => {}
            }
        }
        // Tier 2: the file as written (+ partial).
        return match tier_exact(&dir, stem, &[ext], false) {
            Tier::One(p) => Resolution::Found(p),
            Tier::Many(found) => Resolution::Ambiguous(found),
            Tier::None => Resolution::NotFound,
        };
    }

    // Extensionless: scss/sass are equal precedence, css is a fallback.
    let mut non_index: Vec<(&str, bool)> = Vec::with_capacity(2);
    if allow_import_only {
        non_index.push((file, true));
    }
    non_index.push((file, false));
    for (stem, import_only) in &non_index {
        match tier_with_extensions(&dir, stem, *import_only) {
            Tier::One(p) => return Resolution::Found(p),
            Tier::Many(found) => return Resolution::Ambiguous(found),
            Tier::None => {}
        }
    }

    // A plain `.css` file (loaded in plain-CSS mode): after the Sass
    // candidates, but BEFORE index files (dart-sass `_tryPathWithExtensions`
    // tries `$path.css` before `_tryPathAsDirectory`).
    match tier_exact(&dir, file, &["css"], false) {
        Tier::One(p) => return Resolution::Found(p),
        Tier::Many(found) => return Resolution::Ambiguous(found),
        Tier::None => {}
    }

    // Index files live in a subdirectory named after the import path.
    let index_dir = dir.join(file);
    let index_modes: &[bool] = if allow_import_only {
        &[true, false]
    } else {
        &[false]
    };
    for import_only in index_modes {
        match tier_with_extensions(&index_dir, "index", *import_only) {
            Tier::One(p) => return Resolution::Found(p),
            Tier::Many(found) => return Resolution::Ambiguous(found),
            Tier::None => {}
        }
    }

    Resolution::NotFound
}

impl FsImporter {
    /// dart's error for several files matching at one precedence tier, each
    /// spelled relative to the working directory as in a stack frame.
    fn ambiguous(&self, found: &[PathBuf]) -> ImporterError {
        let cwd = resolve_cwd_pair(None, None);
        let (raw, canon) = match &cwd {
            Some((raw, canon)) => (Some(raw.as_str()), canon.as_deref()),
            None => (None, None),
        };
        let mut message = String::from("It's not clear which file to import. Found:");
        for path in found {
            let key = self.canonicalize_path(path);
            let shown = crate::pathstyle::pretty_name_with_cwd_fallback(&key, raw, canon);
            message.push_str("\n  ");
            message.push_str(shown.as_deref().unwrap_or(&key));
        }
        ImporterError { message }
    }

    /// Compute the canonical key for a resolved path: absolute, lexically
    /// normalized, and (on Windows and macOS) resolved to its real on-disk
    /// casing without following symlinks.
    ///
    /// Matches dart-sass 1.104.1 `lib/src/io.dart` (`canonicalize` /
    /// `_realCasePath`, addressing `sass/dart-sass#1169`): Windows and macOS
    /// volumes may be case-insensitive OR case-sensitive (per-directory
    /// case-sensitivity on Windows, APFS case-sensitive on macOS), so blindly
    /// lowercasing fails when a directory is case-sensitive and skips dedup
    /// on macOS. Measured against dart-sass 1.104.1 on macOS on 2026-12-17.
    ///
    /// Intentional improvement over dart-sass: `find_unique_symlink_match`
    /// checks all `read_dir` entries rather than only files, so symlinked
    /// directories also resolve their real on-disk casing.
    fn canonicalize_path(&self, p: &Path) -> String {
        let normalized = lexical_absolute_normalized(p);
        #[cfg(windows)]
        let normalized = match normalized.to_str().and_then(uppercase_windows_drive) {
            Some(up) => PathBuf::from(up),
            None => normalized,
        };
        #[cfg(any(windows, target_os = "macos"))]
        let normalized = real_case_path(
            &normalized,
            Some((&self.real_case_cache, active_compile_cache_epoch())),
        );
        normalized.to_string_lossy().into_owned()
    }
}

/// Resolve `p` to an absolute, lexically normalized path with real on-disk
/// casing on Windows and macOS (without following symlinks or using a
/// cross-compile cache). Used internally by CLI watch/source-map paths and
/// `pretty_name`.
pub fn canonicalize_fs_path(p: &Path) -> PathBuf {
    #[cfg(not(any(windows, target_os = "macos")))]
    {
        lexical_absolute_normalized(p)
    }
    #[cfg(any(windows, target_os = "macos"))]
    {
        let normalized = lexical_absolute_normalized(p);
        #[cfg(windows)]
        let normalized = match normalized.to_str().and_then(uppercase_windows_drive) {
            Some(up) => PathBuf::from(up),
            None => normalized,
        };
        real_case_path(&normalized, None)
    }
}

/// Return `(raw_cwd, canon_cwd)` for diagnostic frame relativization.
///
/// When `opt_cwd` is supplied (e.g. by the JS bridges), normalize existing
/// absolute directories on Windows/macOS while keeping the raw string for
/// `pretty_name_with_cwd_fallback`. When `None`, read `std::env::current_dir()`.
pub(crate) fn resolve_cwd_pair(
    opt_cwd: Option<&str>,
    opt_canon_cwd: Option<&str>,
) -> Option<(String, Option<String>)> {
    match opt_cwd {
        Some(c) => {
            let canon = if let Some(explicit) = opt_canon_cwd {
                Some(explicit.to_string())
            } else {
                let p = Path::new(c);
                if cfg!(any(windows, target_os = "macos"))
                    && p.is_absolute()
                    && std::fs::symlink_metadata(p).is_ok()
                {
                    Some(canonicalize_fs_path(p).to_string_lossy().into_owned())
                } else {
                    None
                }
            };
            Some((c.to_string(), canon))
        }
        None => match std::env::current_dir().ok() {
            Some(raw) => {
                let canon = opt_canon_cwd
                    .map(str::to_string)
                    .unwrap_or_else(|| canonicalize_fs_path(&raw).to_string_lossy().into_owned());
                Some((raw.to_string_lossy().into_owned(), Some(canon)))
            }
            None => opt_canon_cwd.map(|canon| (canon.to_string(), Some(canon.to_string()))),
        },
    }
}

#[cfg(any(windows, target_os = "macos", test))]
static NEXT_COMPILE_CACHE_EPOCH: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(1);

#[cfg(any(windows, target_os = "macos", test))]
thread_local! {
    static ACTIVE_COMPILE_CACHE_EPOCH: std::cell::Cell<u64> = const { std::cell::Cell::new(0) };
}

#[cfg(any(windows, target_os = "macos"))]
fn active_compile_cache_epoch() -> u64 {
    ACTIVE_COMPILE_CACHE_EPOCH.with(|c| c.get())
}

/// Guard scoping `RealCaseCache` entries to a single `compile()` call so a
/// reused `FsImporter` observes case-only directory renames between compiles.
pub(crate) struct CompileCacheScope {
    #[cfg(any(windows, target_os = "macos", test))]
    prev: u64,
}

#[cfg(any(windows, target_os = "macos", test))]
impl Drop for CompileCacheScope {
    fn drop(&mut self) {
        ACTIVE_COMPILE_CACHE_EPOCH.with(|c| c.set(self.prev));
    }
}

/// Enter a per-compilation scope for `FsImporter`'s ancestor casing cache.
pub(crate) fn enter_compile_cache_scope() -> CompileCacheScope {
    #[cfg(any(windows, target_os = "macos", test))]
    {
        let mut epoch = NEXT_COMPILE_CACHE_EPOCH.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
        if epoch == 0 {
            epoch = NEXT_COMPILE_CACHE_EPOCH.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
            if epoch == 0 {
                epoch = 1;
            }
        }
        let prev = ACTIVE_COMPILE_CACHE_EPOCH.with(|c| {
            let p = c.get();
            c.set(epoch);
            p
        });
        CompileCacheScope { prev }
    }
    #[cfg(not(any(windows, target_os = "macos", test)))]
    {
        CompileCacheScope {}
    }
}

#[cfg(any(windows, target_os = "macos", test))]
#[derive(Default)]
struct RealCaseCacheState {
    epoch: u64,
    map: std::collections::HashMap<PathBuf, PathBuf>,
}

/// Per-importer cache mapping normalized directory paths to their resolved
/// on-disk casing for the active compile epoch, matching dart-sass's
/// `_realCaseCache` while invalidating automatically between compiles.
///
/// Every access pauses the bump arena for the same reason as
/// [`DependencySet::lock`]: `FsImporter` outlives individual compiles, so
/// neither the lazily-initialized OS mutex nor cached `PathBuf` entries may
/// be allocated inside a compile's bump arena.
#[cfg(any(windows, target_os = "macos", test))]
#[derive(Default)]
struct RealCaseCache(std::sync::Mutex<RealCaseCacheState>);

#[cfg(any(windows, target_os = "macos", test))]
impl RealCaseCache {
    fn get(&self, epoch: u64, path: &Path) -> Option<PathBuf> {
        if epoch == 0 {
            return None;
        }
        let _paused = crate::arena::pause();
        let mut st = self.0.lock().ok()?;
        if st.epoch != epoch {
            st.map.clear();
            st.epoch = epoch;
            return None;
        }
        st.map.get(path).cloned()
    }

    fn insert(&self, epoch: u64, key: PathBuf, value: PathBuf) {
        if epoch == 0 {
            return;
        }
        let _paused = crate::arena::pause();
        if let Ok(mut st) = self.0.lock() {
            if st.epoch != epoch {
                st.map.clear();
                st.epoch = epoch;
            }
            st.map.insert(key, value);
        }
    }
}

/// Uppercase a leading Windows drive letter (`c:\...` -> `C:\...`), matching
/// Dart Sass 1.104.1 `lib/src/io.dart:37-42`. UNC (`\\SERVER\Share\...`,
/// `\\?\UNC\SERVER\Share\...`) and verbatim (`\\?\c:\...`, `\\.\c:\...`) roots
/// keep their spelling unchanged.
#[cfg(any(windows, test))]
fn uppercase_windows_drive(s: &str) -> Option<String> {
    let bytes = s.as_bytes();
    if bytes.len() >= 2 && bytes[0].is_ascii_lowercase() && bytes[1] == b':' {
        let mut out = String::with_capacity(s.len());
        out.push((bytes[0] as char).to_ascii_uppercase());
        out.push_str(&s[1..]);
        Some(out)
    } else {
        None
    }
}

/// Resolve `path` to its real on-disk casing iteratively (O(1) stack space)
/// without dereferencing symlinks.
#[cfg(any(windows, target_os = "macos", test))]
fn real_case_path(path: &Path, cache: Option<(&RealCaseCache, u64)>) -> PathBuf {
    use std::ffi::OsString;

    // Pass 1: walk upward from leaf to root or the deepest cached ancestor.
    let mut chain: Vec<&Path> = Vec::new();
    let mut cur = path;
    let base = loop {
        let Some(parent) = cur.parent() else {
            break cur.to_path_buf();
        };
        if parent.as_os_str().is_empty() || parent == cur || cur.file_name().is_none() {
            break cur.to_path_buf();
        }
        if !chain.is_empty() {
            if let Some((c, epoch)) = cache {
                if let Some(cached) = c.get(epoch, cur) {
                    break cached;
                }
            }
        }
        chain.push(cur);
        cur = parent;
    };

    if chain.is_empty() {
        return base;
    }

    // Pass 2: resolve each component bottom-up so `std::fs::canonicalize`
    // is called once across consecutive non-symlink components.
    let mut names: Vec<Option<OsString>> = vec![None; chain.len()];
    let mut is_sym = vec![false; chain.len()];
    let mut exists = vec![false; chain.len()];
    let mut real_hint: Option<PathBuf> = None;

    for (i, &p) in chain.iter().enumerate() {
        match std::fs::symlink_metadata(p) {
            Ok(m) if m.file_type().is_symlink() => {
                is_sym[i] = true;
                exists[i] = true;
                real_hint = None;
            }
            Ok(_) => {
                exists[i] = true;
                let rp = real_hint.take().or_else(|| std::fs::canonicalize(p).ok());
                if let Some(rp) = rp {
                    names[i] = rp.file_name().map(std::ffi::OsStr::to_os_string);
                    real_hint = rp.parent().map(Path::to_path_buf);
                }
            }
            Err(_) => {
                real_hint = None;
            }
        }
    }

    // Pass 3: reconstruct top-down, resolving symlinks by directory listing
    // against the already-resolved parent directory and caching existing
    // ancestors.
    let mut out = base;
    for i in (0..chain.len()).rev() {
        let orig_name = chain[i].file_name().unwrap_or_default();
        let next_name = if is_sym[i] {
            find_unique_symlink_match(&out, orig_name).unwrap_or_else(|| orig_name.to_os_string())
        } else {
            names[i].take().unwrap_or_else(|| orig_name.to_os_string())
        };
        out.push(next_name);
        if i > 0 && exists[i] {
            if let Some((c, epoch)) = cache {
                c.insert(epoch, chain[i].to_path_buf(), out.clone());
            }
        }
    }
    out
}

/// Find the unique directory entry in `dir` that refers to the same symlink
/// as `target` without dereferencing it.
///
/// Checks exact names across `read_dir` before touching any sibling metadata so
/// exactly-spelled symlinks pay zero `lstat` calls. Only when no exact name
/// matches does it compare `(dev, ino)` from `lstat`, which matches kernel
/// equivalence on macOS/Unix (case-insensitivity, NFC/NFD, APFS `ſ`/`s`) while
/// never collapsing distinct entries on case-sensitive volumes.
#[cfg(unix)]
#[cfg(any(windows, target_os = "macos", test))]
fn find_unique_symlink_match(dir: &Path, target: &std::ffi::OsStr) -> Option<std::ffi::OsString> {
    use std::os::unix::fs::MetadataExt;
    let entries = std::fs::read_dir(dir).ok()?;
    let mut names = Vec::new();
    for entry in entries.flatten() {
        let name = entry.file_name();
        if name == target {
            return Some(name);
        }
        names.push(name);
    }
    let target_meta = std::fs::symlink_metadata(dir.join(target)).ok()?;
    let target_id = (target_meta.dev(), target_meta.ino());
    let mut matched = None;
    for name in names {
        if let Ok(meta) = std::fs::symlink_metadata(dir.join(&name)) {
            if (meta.dev(), meta.ino()) == target_id {
                if matched.is_some() {
                    return None;
                }
                matched = Some(name);
            }
        }
    }
    matched
}

/// Windows counterpart to [`find_unique_symlink_match`]: checks exact spelling
/// first across all entries, then falls back to a unique Windows-equivalent
/// case-insensitive match in `dir`.
#[cfg(not(unix))]
#[cfg(any(windows, target_os = "macos", test))]
fn find_unique_symlink_match(dir: &Path, target: &std::ffi::OsStr) -> Option<std::ffi::OsString> {
    let entries = std::fs::read_dir(dir).ok()?;
    let mut names = Vec::new();
    for entry in entries.flatten() {
        let name = entry.file_name();
        if name == target {
            return Some(name);
        }
        names.push(name);
    }
    let mut matched = None;
    for name in names {
        if os_str_eq_ignore_case(&name, target) {
            if matched.is_some() {
                return None;
            }
            matched = Some(name);
        }
    }
    matched
}

#[cfg(any(windows, test))]
fn single_char_upper(c: char) -> Option<char> {
    let mut upper = c.to_uppercase();
    let first = upper.next()?;
    if upper.next().is_some() {
        None
    } else {
        Some(first)
    }
}

/// 1-to-1 Windows filename case equivalence: ASCII folds with ASCII, non-ASCII
/// folds only when both characters have the same single-character uppercase
/// mapping (excluding multi-char expansions like `'ß'` -> `"SS"` and mixed
/// ASCII/non-ASCII like `'ſ'` vs `'s'`).
#[cfg(any(windows, test))]
fn os_str_eq_ignore_case(a: &std::ffi::OsStr, b: &std::ffi::OsStr) -> bool {
    if a == b {
        return true;
    }
    let (Some(sa), Some(sb)) = (a.to_str(), b.to_str()) else {
        return false;
    };
    let mut ca = sa.chars();
    let mut cb = sb.chars();
    loop {
        match (ca.next(), cb.next()) {
            (None, None) => return true,
            (Some(x), Some(y)) => {
                let eq = if x == y {
                    true
                } else if x.is_ascii() && y.is_ascii() {
                    x.eq_ignore_ascii_case(&y)
                } else if !x.is_ascii() && !y.is_ascii() {
                    matches!((single_char_upper(x), single_char_upper(y)), (Some(ux), Some(uy)) if ux == uy)
                } else {
                    false
                };
                if !eq {
                    return false;
                }
            }
            _ => return false,
        }
    }
}

/// The absolute path with `.`/`..` segments removed lexically — no `realpath`,
/// so symlinks stay unresolved. A relative path is taken from the current
/// directory.
fn lexical_absolute_normalized(p: &Path) -> PathBuf {
    use std::path::Component;
    let abs = if p.is_absolute() {
        p.to_path_buf()
    } else {
        std::env::current_dir()
            .map(|cwd| cwd.join(p))
            .unwrap_or_else(|_| p.to_path_buf())
    };
    let mut out = PathBuf::new();
    for comp in abs.components() {
        match comp {
            Component::CurDir => {}
            Component::ParentDir => {
                // `/..` at the root stays at the root, like `p.normalize`.
                if matches!(out.components().next_back(), Some(Component::Normal(_))) {
                    out.pop();
                }
            }
            c => out.push(c),
        }
    }
    out
}

/// Lexically remove `.` and `..` segments from a URL path (no filesystem
/// access; leading `..` segments that would escape are kept).
fn lexical_normalize(path: &str) -> String {
    let mut out: Vec<&str> = Vec::new();
    for seg in path.split('/') {
        match seg {
            "" | "." => {}
            ".." => {
                if matches!(out.last(), Some(&s) if s != "..") {
                    out.pop();
                } else {
                    out.push("..");
                }
            }
            s => out.push(s),
        }
    }
    let mut s = out.join("/");
    if path.starts_with('/') {
        s.insert(0, '/');
    }
    if s.is_empty() {
        s.push('.');
    }
    s
}

/// One precedence tier's matches.
enum Tier {
    None,
    One(PathBuf),
    Many(Vec<PathBuf>),
}

impl Tier {
    fn from(mut found: Vec<PathBuf>) -> Tier {
        match found.len() {
            0 => Tier::None,
            1 => Tier::One(found.pop().unwrap_or_default()),
            _ => Tier::Many(found),
        }
    }
}

/// Try a tier with the standard extension grouping: `scss` and `sass` are
/// checked together (any match there wins the tier). Each extension is checked
/// in both non-partial and partial (`_name`) forms. The order shows only in the
/// message for an ambiguous match, where dart lists `.sass` first.
fn tier_with_extensions(dir: &Path, stem: &str, import_only: bool) -> Tier {
    tier_exact(dir, stem, &["sass", "scss"], import_only)
}

/// Collect existing candidate files for `stem` under `dir` across `exts`, in
/// non-partial and partial forms, optionally inserting the `.import` suffix
/// (import-only files). Returns how many matched.
fn tier_exact(dir: &Path, stem: &str, exts: &[&str], import_only: bool) -> Tier {
    let mut found = Vec::new();
    let suffix = if import_only { ".import" } else { "" };
    for ext in exts {
        for name in [format!("_{stem}{suffix}.{ext}"), format!("{stem}{suffix}.{ext}")] {
            let cand = dir.join(&name);
            if cand.is_file() {
                found.push(cand);
            }
        }
    }
    Tier::from(found)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::ffi::OsStr;

    fn scratch(tag: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("sasso_imp_{tag}_{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).expect("mkdir");
        dir
    }

    #[test]
    fn uppercase_windows_drive_matches_dart_sass_root_prefix_rule() {
        assert_eq!(uppercase_windows_drive(r"c:\a\b").as_deref(), Some(r"C:\a\b"));
        assert_eq!(uppercase_windows_drive(r"C:\a\b"), None);
        assert_eq!(uppercase_windows_drive(r"\\?\c:\a\b"), None);
        assert_eq!(uppercase_windows_drive(r"\\.\d:\x"), None);
        assert_eq!(uppercase_windows_drive(r"\\SERVER\Share\MySub\a.scss"), None);
        assert_eq!(
            uppercase_windows_drive(r"\\?\UNC\SERVER\Share\MySub\a.scss"),
            None
        );
        assert_eq!(uppercase_windows_drive("/a/b"), None);
    }

    #[test]
    fn os_str_eq_ignore_case_handles_ascii_unicode_and_aliases() {
        assert!(os_str_eq_ignore_case(
            OsStr::new("MyFile.scss"),
            OsStr::new("myfile.scss")
        ));
        assert!(os_str_eq_ignore_case(OsStr::new("ÄRGER"), OsStr::new("ärger")));
        assert!(os_str_eq_ignore_case(OsStr::new("ς"), OsStr::new("σ")));
        assert!(!os_str_eq_ignore_case(
            OsStr::new("_ß.scss"),
            OsStr::new("_SS.scss")
        ));
        assert!(!os_str_eq_ignore_case(
            OsStr::new("_ß.scss"),
            OsStr::new("_ss.scss")
        ));
        assert!(!os_str_eq_ignore_case(
            OsStr::new("_ſ.scss"),
            OsStr::new("_s.scss")
        ));
        assert!(!os_str_eq_ignore_case(
            OsStr::new("RUNNER~1"),
            OsStr::new("runneradmin")
        ));
    }

    #[test]
    fn find_unique_symlink_match_handles_unique_and_missing_entries() {
        let dir = scratch("unique_match");
        std::fs::write(dir.join("MyFile.scss"), "").unwrap();
        assert_eq!(
            find_unique_symlink_match(&dir, OsStr::new("MyFile.scss")),
            Some(std::ffi::OsString::from("MyFile.scss"))
        );
        if dir.join("myfile.scss").is_file() {
            assert_eq!(
                find_unique_symlink_match(&dir, OsStr::new("myfile.scss")),
                Some(std::ffi::OsString::from("MyFile.scss"))
            );
        }
        assert_eq!(find_unique_symlink_match(&dir, OsStr::new("missing.scss")), None);

        #[cfg(unix)]
        {
            std::os::unix::fs::symlink(dir.join("MyFile.scss"), dir.join("MyLink.scss")).unwrap();
            assert_eq!(
                find_unique_symlink_match(&dir, OsStr::new("MyLink.scss")),
                Some(std::ffi::OsString::from("MyLink.scss"))
            );
            #[cfg(target_os = "macos")]
            if dir.join("mylink.scss").exists() {
                assert_eq!(
                    find_unique_symlink_match(&dir, OsStr::new("mylink.scss")),
                    Some(std::ffi::OsString::from("MyLink.scss"))
                );
            }
        }

        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn fs_importer_preserves_on_disk_casing_and_symlinks() {
        let dir = scratch("real_case");
        let sub = dir.join("MySub");
        std::fs::create_dir_all(&sub).unwrap();
        std::fs::write(sub.join("_MyFile.scss"), ".a { color: red; }\n").unwrap();
        let entry = dir.join("entry.scss");
        std::fs::write(&entry, "").unwrap();
        let entry_canon = CanonicalUrl::new(entry.to_string_lossy().into_owned());
        let imp = FsImporter::new(Vec::new());
        let ctx = CanonicalizeContext {
            from_import: false,
            containing_url: Some(&entry_canon),
        };

        let exact = imp
            .canonicalize("MySub/MyFile", &ctx)
            .unwrap()
            .expect("exact match");
        let sep = std::path::MAIN_SEPARATOR;
        assert!(
            exact.as_str().ends_with(&format!("MySub{sep}_MyFile.scss")),
            "expected mixed case preserved, got {:?}",
            exact.as_str()
        );

        #[cfg(any(windows, target_os = "macos"))]
        if dir.join("mysub/_myfile.scss").is_file() {
            let lower = imp
                .canonicalize("mysub/myfile", &ctx)
                .unwrap()
                .expect("case-insensitive match");
            assert_eq!(lower, exact);
        }

        #[cfg(unix)]
        {
            let target_dir = dir.join("RealTargetDir");
            std::fs::create_dir_all(&target_dir).unwrap();
            std::fs::write(target_dir.join("_RealFile.scss"), ".sym { color: blue; }\n").unwrap();
            std::os::unix::fs::symlink(&target_dir, dir.join("SymDir")).unwrap();
            std::os::unix::fs::symlink(target_dir.join("_RealFile.scss"), dir.join("_SymFile.scss")).unwrap();

            let sym_dir_exact = imp
                .canonicalize("SymDir/RealFile", &ctx)
                .unwrap()
                .expect("symdir match");
            assert!(
                sym_dir_exact.as_str().ends_with("SymDir/_RealFile.scss"),
                "symlink dir should not be dereferenced, got {:?}",
                sym_dir_exact.as_str()
            );

            #[cfg(target_os = "macos")]
            if dir.join("symdir/_realfile.scss").is_file() {
                let sym_dir_lower = imp
                    .canonicalize("symdir/realfile", &ctx)
                    .unwrap()
                    .expect("case-insensitive symdir");
                assert_eq!(sym_dir_lower, sym_dir_exact);

                let sym_file_lower = imp
                    .canonicalize("symfile", &ctx)
                    .unwrap()
                    .expect("case-insensitive symfile");
                assert!(
                    sym_file_lower.as_str().ends_with("/_SymFile.scss"),
                    "expected _SymFile.scss, got {:?}",
                    sym_file_lower.as_str()
                );
            }
        }

        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn real_case_path_caches_ancestors_and_keeps_symlinks() {
        let dir = scratch("real_case_cache");
        let sub = dir.join("MySub");
        std::fs::create_dir_all(&sub).unwrap();
        let file_a = sub.join("_A.scss");
        let file_b = sub.join("_B.scss");
        std::fs::write(&file_a, "").unwrap();
        std::fs::write(&file_b, "").unwrap();

        let cache = RealCaseCache::default();
        let sep = std::path::MAIN_SEPARATOR;
        let res_a = real_case_path(&file_a, Some((&cache, 1)));
        let res_b = real_case_path(&file_b, Some((&cache, 1)));
        assert!(
            res_a.to_string_lossy().ends_with(&format!("MySub{sep}_A.scss")),
            "unexpected res_a: {res_a:?}"
        );
        assert!(
            res_b.to_string_lossy().ends_with(&format!("MySub{sep}_B.scss")),
            "unexpected res_b: {res_b:?}"
        );

        #[cfg(unix)]
        {
            let target_dir = dir.join("RealTargetDir");
            std::fs::create_dir_all(&target_dir).unwrap();
            std::fs::write(target_dir.join("_RealFile.scss"), "").unwrap();
            std::os::unix::fs::symlink(&target_dir, dir.join("SymDir")).unwrap();

            let res_sym = real_case_path(&dir.join("SymDir/_RealFile.scss"), Some((&cache, 1)));
            assert!(
                res_sym.to_string_lossy().ends_with("SymDir/_RealFile.scss"),
                "symlink should not be dereferenced: {res_sym:?}"
            );
        }

        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn real_case_path_handles_deep_paths_without_stack_overflow() {
        let dir = scratch("deep_path");
        let mut deep = dir.clone();
        for i in 0..1500 {
            deep.push(format!("d{i}"));
        }
        deep.push("_leaf.scss");
        let handle = std::thread::Builder::new()
            .stack_size(1024 * 1024)
            .spawn(move || {
                let cache = RealCaseCache::default();
                real_case_path(&deep, Some((&cache, 1)))
            })
            .expect("spawn");
        let resolved = handle.join().expect("no stack overflow");
        assert_eq!(resolved.file_name(), Some(OsStr::new("_leaf.scss")));
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[cfg(any(windows, target_os = "macos"))]
    #[test]
    fn real_case_cache_refreshes_between_compiles_after_case_rename() {
        let dir = scratch("rename_refresh");
        let sub = dir.join("MyDir");
        std::fs::create_dir_all(&sub).unwrap();
        std::fs::write(sub.join("_x.scss"), ".x {\n  a: 1;\n}\n").unwrap();
        if !dir.join("mydir/_x.scss").is_file() {
            let _ = std::fs::remove_dir_all(&dir);
            return;
        }

        let imp = FsImporter::new(vec![dir.clone()]);
        let opts = crate::Options::default().with_importer(&imp);
        let r1 = crate::compile_with_source_map("@use \"mydir/x\";\n", &opts).unwrap();
        let sep = std::path::MAIN_SEPARATOR;
        assert!(
            r1.source_map.sources[0].ends_with(&format!("MyDir{sep}_x.scss")),
            "expected MyDir/_x.scss, got {:?}",
            r1.source_map.sources
        );

        let tmp = dir.join("tmp_dir");
        let renamed = dir.join("MYDIR");
        std::fs::rename(&sub, &tmp).unwrap();
        std::fs::rename(&tmp, &renamed).unwrap();

        let r2 = crate::compile_with_source_map("@use \"mydir/x\" as a;\n@use \"MYDIR/x\" as b;\n", &opts)
            .unwrap();
        assert_eq!(r2.css, ".x {\n  a: 1;\n}");
        assert_eq!(r2.source_map.sources.len(), 1);
        assert!(
            r2.source_map.sources[0].ends_with(&format!("MYDIR{sep}_x.scss")),
            "expected refreshed MYDIR/_x.scss, got {:?}",
            r2.source_map.sources
        );

        let _ = std::fs::remove_dir_all(&dir);
    }

    #[cfg(target_os = "macos")]
    #[test]
    fn fs_importer_deduplicates_nfc_nfd_and_apfs_equivalent_names() {
        let dir = scratch("macos_unicode_equiv");
        let nfc_file = dir.join("_caf\u{00e9}.scss");
        std::fs::write(&nfc_file, ".cafe {\n  color: red;\n}\n").unwrap();
        if dir.join("_cafe\u{0301}.scss").is_file() {
            let imp = FsImporter::new(vec![dir.clone()]);
            let opts = crate::Options::default().with_importer(&imp);
            let r = crate::compile_with_source_map(
                "@use \"caf\u{00e9}\" as a;\n@use \"cafe\u{0301}\" as b;\n",
                &opts,
            )
            .unwrap();
            assert_eq!(r.css, ".cafe {\n  color: red;\n}");
            assert_eq!(r.source_map.sources.len(), 1);

            let nfc_link = dir.join("_caf\u{00e9}_link.scss");
            std::os::unix::fs::symlink(&nfc_file, &nfc_link).unwrap();
            let ctx = CanonicalizeContext {
                from_import: false,
                containing_url: None,
            };
            assert_eq!(
                imp.canonicalize("caf\u{00e9}_link", &ctx).unwrap(),
                imp.canonicalize("cafe\u{0301}_link", &ctx).unwrap()
            );
        }

        let long_s_file = dir.join("_\u{017f}tyle.scss");
        std::fs::write(&long_s_file, ".longs {\n  color: blue;\n}\n").unwrap();
        if dir.join("_style.scss").is_file() {
            let imp = FsImporter::new(vec![dir.clone()]);
            let opts = crate::Options::default().with_importer(&imp);
            let r =
                crate::compile_with_source_map("@use \"style\" as a;\n@use \"\u{017f}tyle\" as b;\n", &opts)
                    .unwrap();
            assert_eq!(r.css, ".longs {\n  color: blue;\n}");
            assert_eq!(r.source_map.sources.len(), 1);

            let long_s_link = dir.join("_\u{017f}ymlink.scss");
            std::os::unix::fs::symlink(&long_s_file, &long_s_link).unwrap();
            let ctx = CanonicalizeContext {
                from_import: false,
                containing_url: None,
            };
            assert_eq!(
                imp.canonicalize("symlink", &ctx).unwrap(),
                imp.canonicalize("\u{017f}ymlink", &ctx).unwrap()
            );
        }

        let _ = std::fs::remove_dir_all(&dir);
    }
}
