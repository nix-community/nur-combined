//! `--watch` without a file-watching dependency: what to poll, how often, and
//! when a change becomes a compile.
//!
//! # Why polling
//!
//! Every native watcher — inotify, kqueue, `ReadDirectoryChangesW` — is a
//! syscall this crate cannot make. `[dependencies]` is empty and that is a
//! selling point, and `unsafe_code = "deny"` outside the Miri-verified arena,
//! so the FFI declarations those APIs need are not available either. What is
//! left in `std` is `fs::metadata`, and asking it repeatedly is a watcher.
//!
//! It is not a worse one here than it sounds. Measured on this machine, one
//! sweep of `fs::metadata` costs about 1.3 microseconds per file:
//!
//! | files | per sweep | at a 50 ms interval |
//! |---|---|---|
//! | 10 | 0.014 ms | 0.0% of a core |
//! | 200 | 0.262 ms | 0.5% |
//! | 500 | 0.665 ms | 1.3% |
//! | 2000 | 3.191 ms | 6.4% |
//! | 5000 | 9.138 ms | 18.3% |
//!
//! A stylesheet tree is the small end of that: a `--watch` session follows the
//! files ONE entry actually loaded, not a whole repository. But 18% of a core
//! for a tree that big is a real cost to leave running all afternoon, so the
//! interval is not a constant — see [`next_interval`].
//!
//! # Why the pieces here are pure
//!
//! The same reason `_coalesce.mjs` is its own module on the npm side: how many
//! compiles a burst of saves costs cannot be asserted from a `--watch` test.
//! The obvious check — save eight times, count the compiles — measures the
//! spacing of the writes against the window rather than the rule, and there is
//! no bound that both catches a regression and survives a loaded CI machine
//! stretching those gaps. Driven by a clock the test supplies, N changes
//! inside one window is exactly two runs, on any machine, every time.

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime};

/// The floor on the poll interval: fast enough that a save feels immediate,
/// and 50 ms is also the npm CLI's coalescing window, so the two front ends
/// answer a burst the same way.
pub(crate) const MIN_INTERVAL: Duration = Duration::from_millis(50);

/// The ceiling. A tree big enough to reach this is one where a person is
/// waiting on the compile anyway, and half a second of latency beats a
/// watcher that eats a core.
pub(crate) const MAX_INTERVAL: Duration = Duration::from_millis(500);

/// One part in this that the watcher may spend asking the filesystem
/// questions — 2%, which the measured 1.3 us per file turns into a 50 ms
/// interval for anything under about 800 files.
pub(crate) const SWEEP_BUDGET: u32 = 50;

/// How long to coalesce after a run, matching the npm CLI's `windowMs`.
pub(crate) const WINDOW: Duration = Duration::from_millis(50);

/// The next poll interval, from what the last sweep cost.
///
/// The watcher spends at most one part in `budget` of its time asking the
/// filesystem questions — 2% by default, which at the measured 1.3 us per
/// file is 50 ms for anything under about 800 files and stretches from there.
/// A constant interval cannot do that: 50 ms is free for ten files and 18% of
/// a core for five thousand.
pub(crate) fn next_interval(sweep: Duration, budget: u32) -> Duration {
    let want = sweep * budget;
    want.clamp(MIN_INTERVAL, MAX_INTERVAL)
}

/// What the watcher remembers about one file: enough to tell a save from a
/// touch, and cheap enough to take every tick.
///
/// The length sits beside the modification time because a filesystem with a
/// coarse timestamp — HFS+ and some network mounts keep whole seconds — can
/// leave the mtime unchanged across two saves a person makes in the same
/// second. Two fields disagree less often than one, but "less often" is not
/// "never": two same-length writes inside one tick of that clock are
/// indistinguishable, and the watch would leave stale CSS indefinitely.
///
/// So a third field, and it costs nothing where it is not needed. A
/// **whole-second mtime is itself the signal** that the clock is coarse, so
/// the digest is computed only for files whose timestamp has no sub-second
/// part. Measured on this machine (APFS), 40 same-length writes 1 ms apart:
/// 40 distinct mtimes, all with a sub-second part, 0 of 39 pairs
/// indistinguishable — so nothing is read. On a filesystem that keeps whole
/// seconds every file is read every sweep, and the poll interval already
/// scales with what a sweep costs (see [`next_interval`]), so that pays for
/// itself rather than pinning a core.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) struct Stamp {
    modified: Option<SystemTime>,
    len: u64,
    /// FNV-1a of the contents, or `0` when the timestamp was precise enough
    /// not to need one.
    digest: u64,
    /// The permission bits, because becoming READABLE is a change a watch
    /// has to act on and none of the three fields above moves for it.
    ///
    /// A dependency that exists and cannot be read fails the compile; the
    /// fix is `chmod`, which touches neither mtime nor length nor contents.
    /// Measured before this: `chmod 000` a dependency, then `chmod 644`, and
    /// the watch NEVER SAW it — a permanent dead end rather than a delay.
    ///
    /// The mode where there is one; elsewhere the one bit `std` exposes.
    /// `readonly()` alone would miss `000 -> 444`, which is exactly the
    /// unreadable-to-readable transition this exists for.
    mode: u32,
}

impl Stamp {
    /// A file that cannot be stat'd — deleted, or never there. It compares
    /// equal to itself, so a dependency that is missing and stays missing is
    /// not a change on every tick.
    pub(crate) const MISSING: Stamp = Stamp {
        modified: None,
        len: u64::MAX,
        digest: 0,
        mode: 0,
    };

    pub(crate) fn of(path: &Path) -> Stamp {
        let Ok(m) = std::fs::metadata(path) else {
            return Stamp::MISSING;
        };
        let modified = m.modified().ok();
        // `map_or`, not `is_none_or`: that one is stable since 1.82 and this
        // crate's MSRV is 1.74.
        let coarse = modified.map_or(true, |t| {
            t.duration_since(SystemTime::UNIX_EPOCH)
                .map(|d| !subsecond_is_fine(d.subsec_nanos()))
                .unwrap_or(true)
        });
        Stamp {
            modified,
            len: m.len(),
            digest: if coarse { digest_of(path, m.is_dir()) } else { 0 },
            mode: mode_of(&m),
        }
    }
}

impl Stamp {
    /// A directory judged by what is in it EXCEPT the given names.
    ///
    /// No mtime and no length: ours moved both, so neither can answer the
    /// question. Compare the possible import names after excluding our own writes.
    fn of_dir_minus(dir: &Path, ours: &[std::ffi::OsString]) -> Stamp {
        let Some(digest) = entry_set(dir, ours) else {
            return Stamp::MISSING;
        };
        Stamp {
            modified: None,
            len: 0,
            digest,
            mode: 0,
        }
    }
}

fn is_stylesheet_name(name: &std::ffi::OsStr) -> bool {
    // A case-insensitive volume can also match non-ASCII suffixes
    // (e.g. APFS resolves 'x.scss' to 'x.ſcſs').
    name.to_string_lossy().rsplit_once('.').is_some_and(|(_, ext)| {
        !ext.is_ascii()
            || ["scss", "sass", "css"]
                .iter()
                .any(|e| ext.eq_ignore_ascii_case(e))
    })
}

/// How a symlink can affect import resolution:
/// `0` = dangling, unreachable, or pointing to a non-stylesheet regular file;
/// `1` = pointing to a regular file with a stylesheet name;
/// `2` = pointing to a directory or other non-regular file.
fn symlink_kind(path: &Path, name: &std::ffi::OsStr) -> u8 {
    match std::fs::metadata(path) {
        Ok(meta) if meta.is_file() => u8::from(is_stylesheet_name(name)),
        Ok(_) => 2,
        Err(_) => 0,
    }
}

#[derive(Clone, Debug)]
struct DirState {
    digest: u64,
    /// Symlinks in this directory (excluding `ours`) and their last-observed
    /// `symlink_kind`. Checked even when the directory's own mtime did not
    /// move, because a symlink's target can appear, vanish, or change kind
    /// in another directory.
    symlinks: Vec<(PathBuf, u8)>,
}

fn symlinks_changed(symlinks: &[(PathBuf, u8)]) -> bool {
    symlinks.iter().any(|(path, prev)| {
        let now = path.file_name().map_or(0, |name| symlink_kind(path, name));
        now != *prev
    })
}

/// FNV-1a of names that can affect filesystem import resolution, excluding
/// our own outputs. An explicitly named CLI input is watched by its own stamp.
fn entry_set(dir: &Path, ours: &[std::ffi::OsString]) -> Option<u64> {
    scan_dir(dir, ours).map(|state| state.digest)
}

fn scan_dir(dir: &Path, ours: &[std::ffi::OsString]) -> Option<DirState> {
    let entries = std::fs::read_dir(dir).ok()?;
    let mut names: Vec<(std::ffi::OsString, u8)> = Vec::new();
    let mut symlinks: Vec<(PathBuf, u8)> = Vec::new();
    for entry in entries.flatten() {
        let name = entry.file_name();
        if ours.contains(&name) {
            continue;
        }
        // FsImporter looks for .scss, .sass and .css files, including
        // partials. Other regular files (e.g. an editor's .swp) cannot
        // satisfy a lookup. Directories of any name can supply an index,
        // including through a symlink. Keep uncertain types as well, and
        // omit dangling symlinks so their target appearing is an arrival.
        let kind = match entry.file_type() {
            Ok(ty) if ty.is_file() => {
                if !is_stylesheet_name(&name) {
                    continue;
                }
                1u8
            }
            Ok(ty) if ty.is_symlink() => {
                let path = entry.path();
                let kind = symlink_kind(&path, &name);
                symlinks.push((path, kind));
                if kind == 0 {
                    continue;
                }
                kind
            }
            Ok(_) => 2u8,
            Err(_) => 3u8,
        };
        names.push((name, kind));
    }
    names.sort();
    let mut h: u64 = 0xcbf2_9ce4_8422_2325;
    for (n, kind) in names {
        for b in n.to_string_lossy().as_bytes() {
            h ^= u64::from(*b);
            h = h.wrapping_mul(0x1000_0000_01b3);
        }
        h ^= 0;
        h = h.wrapping_mul(0x1000_0000_01b3);
        h ^= u64::from(kind);
        h = h.wrapping_mul(0x1000_0000_01b3);
    }
    Some(DirState { digest: h, symlinks })
}

/// Which of two observations of one file came first.
///
/// A missing file counts as earliest: whatever the other unit saw, "it was
/// not there" is the observation that will differ once it is.
fn earlier(a: &Stamp, b: &Stamp) -> bool {
    match (a.modified, b.modified) {
        (None, _) => true,
        (_, None) => false,
        (Some(x), Some(y)) => x < y,
    }
}

/// The permission bits, as far as this platform will say.
#[cfg(unix)]
fn mode_of(m: &std::fs::Metadata) -> u32 {
    use std::os::unix::fs::MetadataExt;
    m.mode()
}

/// Windows has no mode; the read-only flag is what `std` offers, and it is
/// the only permission change that can stop a stylesheet being read there.
#[cfg(not(unix))]
fn mode_of(m: &std::fs::Metadata) -> u32 {
    u32::from(m.permissions().readonly())
}

/// Whether a timestamp's sub-second part is fine enough to tell two saves
/// apart.
///
/// A non-zero sub-second part is NOT that proof, which is what this used to
/// test: a filesystem with millisecond stamps reports one, and two
/// same-length writes inside the same millisecond still share it. What the
/// value itself says is how far the clock actually ticks — a 1 ms clock can
/// only ever produce multiples of 1,000,000 ns, a 100 ns clock multiples of
/// 100 — so the trailing zeros are the resolution, and no extra syscall is
/// needed to learn it.
///
/// The line is one microsecond. Two saves inside a millisecond is an editor
/// and a formatter racing, which happens; two inside a microsecond is not a
/// thing a person's tooling does. A precise clock landing on an exact
/// multiple by chance costs one file one digest on one sweep.
fn subsecond_is_fine(subsec_nanos: u32) -> bool {
    subsec_nanos != 0 && subsec_nanos % 1_000 != 0
}

/// FNV-1a over what makes this path different from itself a moment ago.
///
/// For a file this covers its bytes. For a directory it covers the sorted
/// names that can affect import resolution. On a filesystem with whole-second
/// timestamps, this detects a new import even if the previous one arrived in
/// the same second. A loaded file's own stamp covers edits to its contents.
fn digest_of(path: &Path, is_dir: bool) -> u64 {
    if is_dir {
        return entry_set(path, &[]).unwrap_or(0);
    }
    let Ok(bytes) = std::fs::read(path) else {
        return 0;
    };
    let mut h: u64 = 0xcbf2_9ce4_8422_2325;
    for b in bytes {
        h ^= u64::from(b);
        h = h.wrapping_mul(0x1000_0000_01b3);
    }
    h
}

/// The set of files a watch is following, and what they looked like last time.
///
/// `BTreeMap` rather than a hash map: the sweep order is then stable, which
/// makes a failure reproducible and the cost above predictable.
#[derive(Default, Debug)]
pub(crate) struct Snapshot {
    files: BTreeMap<PathBuf, Stamp>,
    /// For a directory this watch WROTE into: the names it put there.
    ///
    /// Such a directory cannot be judged by its mtime, because ours moved
    /// it — but re-stamping it wholesale is worse, since a dependency that
    /// arrived during the same compile is then folded into the new
    /// baseline and never seen. So it is judged by its entry set with our
    /// own files taken out: our write cannot look like an arrival, and
    /// cannot hide one either.
    minus: BTreeMap<PathBuf, Vec<std::ffi::OsString>>,
    /// For every other directory: its entry set when its stamp was taken,
    /// or `None` when it could not be listed then.
    ///
    /// A directory is followed so a dependency can ARRIVE in it, and an
    /// arrival changes what is in it. Its mtime moves for more than that: an
    /// editor's atomic save writes a temporary file and renames it over the
    /// original, and the directory's mtime moves with the names unchanged.
    /// The file that was replaced is followed under its own name and its own
    /// stamp moves, so that save is seen either way — the directory reporting
    /// it TOO is what made every unit that follows the directory recompile.
    /// On Lichess's tree that is 56 entries sharing one directory, for a save
    /// to one of them (#198).
    ///
    /// When an mtime moves, a different set of possible imports is a change.
    /// A sweep of an idle tree lists nothing.
    entries: BTreeMap<PathBuf, Option<DirState>>,
}

impl Snapshot {
    /// Replace the watched set. Called after every compile, because the
    /// dependency set changes when an `@use` is added or removed.
    ///
    /// The two groups are treated differently, and the difference is the
    /// whole correctness of this:
    ///
    /// - a `file` already followed KEEPS the stamp it had, and one this
    ///   compile met for the first time takes the stamp the CALLER supplies
    ///   — which is what the file looked like when the compiler read it.
    ///   Stamping either of them here instead records whatever is on disk
    ///   NOW as the baseline for a build made from what was there earlier,
    ///   so a save that lands while a compile is running is absorbed and
    ///   never compiled. Measured before each half: 1 in 4 lost writing
    ///   into a 680 ms compile, and 3 in 5 lost writing into the FIRST
    ///   compile, where every file is new and there is no earlier stamp to
    ///   keep.
    /// - a `dir` keeps its stamp too, for the same reason and one more: a
    ///   dependency CREATED while the compile was running changes the
    ///   directory that was waiting for it, and re-stamping would record
    ///   that arrival as the baseline — the watch would sit on the failed
    ///   result with the fix already on disk.
    /// - a directory in `ours` — one this compile WROTE into — is always
    ///   re-stamped, because creating a file changes its directory's mtime
    ///   and keeping the old stamp would make the watch answer its own
    ///   output forever.
    ///
    /// `stamp` is injected so a test can drive this without a filesystem.
    pub(crate) fn follow<F>(
        &mut self,
        files: impl IntoIterator<Item = (PathBuf, Stamp)>,
        dirs: impl IntoIterator<Item = PathBuf>,
        ours: &[PathBuf],
        mut stamp: F,
    ) where
        F: FnMut(&Path) -> Stamp,
    {
        // `ours` is the FILES this compile created or removed. A directory
        // holding one of them is judged by its entry set minus those names
        // from here on.
        let mut minus: BTreeMap<PathBuf, Vec<std::ffi::OsString>> = BTreeMap::new();
        for f in ours {
            if let (Some(d), Some(n)) = (f.parent(), f.file_name()) {
                minus.entry(d.to_path_buf()).or_default().push(n.to_os_string());
            }
        }
        // Once ours, always ours: a file we created last compile and only
        // overwrote this one is still not somebody else's arrival.
        for (d, names) in &self.minus {
            let e = minus.entry(d.clone()).or_default();
            for n in names {
                if !e.contains(n) {
                    e.push(n.clone());
                }
            }
        }
        let mut next: BTreeMap<PathBuf, Stamp> = BTreeMap::new();
        let mut entries: BTreeMap<PathBuf, Option<DirState>> = BTreeMap::new();
        for (p, at_read) in files {
            let s = self.files.get(&p).copied().unwrap_or(at_read);
            // Two units can load the same dependency, and each brings the
            // stamp from when IT read the file. If one read before a save
            // and the other after, taking the later one makes the newer
            // bytes the baseline and the first unit's output is never
            // recompiled. The earliest observation is the one that still
            // differs from what is on disk, so that is the one to keep.
            match next.get(&p) {
                Some(seen) if !earlier(&s, seen) => {}
                _ => {
                    next.insert(p, s);
                }
            }
        }
        for d in dirs {
            let s = match minus.get(&d) {
                // Ours: its mtime is meaningless to us now, so the stamp is
                // the entry set without our files. Taken fresh, because an
                // arrival is a difference in THAT, not in the mtime our own
                // write already moved.
                Some(names) => Stamp::of_dir_minus(&d, names),
                // Not ours: keep what we knew, or an arrival during the
                // compile becomes the baseline — and its entry set with it,
                // taken at the same moment, so the two describe one state.
                None => match self.files.get(&d) {
                    Some(&s) => {
                        entries.insert(d.clone(), self.entries.get(&d).cloned().flatten());
                        s
                    }
                    None => {
                        entries.insert(d.clone(), scan_dir(&d, &[]));
                        stamp(&d)
                    }
                },
            };
            next.insert(d, s);
        }
        self.files = next;
        self.minus = minus;
        self.entries = entries;
    }

    /// Which followed paths have changed, in the keys they were followed
    /// under. Updates the remembered stamps, so a change is reported once.
    ///
    /// The paths rather than a yes/no, because the caller recompiles only the
    /// units that depend on them (see [`dependents`]).
    pub(crate) fn changes<F>(&mut self, mut stamp: F) -> Vec<PathBuf>
    where
        F: FnMut(&Path) -> Stamp,
    {
        let mut changed = Vec::new();
        for (path, known) in self.files.iter_mut() {
            // A directory we wrote into is asked the same question it was
            // stamped with — see `Snapshot::minus`.
            let now = match self.minus.get(path) {
                Some(names) => Stamp::of_dir_minus(path, names),
                None => stamp(path),
            };
            if now == *known {
                if let Some(before) = self.entries.get_mut(path) {
                    if before.as_ref().is_some_and(|s| symlinks_changed(&s.symlinks)) {
                        *before = scan_dir(path, &[]);
                        changed.push(path.clone());
                    }
                }
                continue;
            }
            // A directory whose names did not change: nothing arrived and
            // nothing left, whatever moved its mtime (see `entries`). Only
            // when both observations are of a directory that is THERE — one
            // appearing or vanishing is a change however it is listed.
            if let Some(before) = self.entries.get_mut(path) {
                let listed = scan_dir(path, &[]);
                let same = match (before.as_ref(), listed.as_ref()) {
                    (Some(a), Some(b)) => a.digest == b.digest,
                    _ => false,
                };
                *before = listed;
                if same && *known != Stamp::MISSING && now != Stamp::MISSING {
                    *known = now;
                    continue;
                }
            }
            *known = now;
            changed.push(path.clone());
        }
        changed
    }

    /// Has any followed file changed? The yes/no form of [`Self::changes`],
    /// which is all most of the tests below ask.
    #[cfg(test)]
    pub(crate) fn changed<F>(&mut self, stamp: F) -> bool
    where
        F: FnMut(&Path) -> Stamp,
    {
        !self.changes(stamp).is_empty()
    }

    /// How many files are followed. Only the tests ask — the watcher itself
    /// never needs to count them — so it is not compiled into the binary.
    #[cfg(test)]
    pub(crate) fn len(&self) -> usize {
        self.files.len()
    }
}

/// What one unit was last seen to depend on, in the keys [`Snapshot`]
/// follows them under: the files it read, each with its at-read stamp, and
/// the directories a dependency that does not exist yet could arrive in.
#[derive(Default, Debug, Clone)]
pub(crate) struct Deps {
    pub(crate) files: Vec<(PathBuf, Stamp)>,
    pub(crate) dirs: Vec<PathBuf>,
}

/// The units a set of changed paths calls for: every unit that follows one of
/// them, by index into `deps`.
///
/// dart recompiles only the entries whose dependency graph contains the
/// change, and so does this. Recompiling everything instead is not merely
/// slower — each recompile rewrites its output and prints a `Compiled` line,
/// and a build that wraps `--watch` post-processes per line (#198: one save
/// on a 147-entry tree was 147 lines for 10 changed outputs).
///
/// A directory counts like a file. A dependency that does not exist yet can
/// only arrive where some unit would look for it, and each unit follows
/// exactly those directories, so the units following a directory are the
/// ones an arrival there can matter to.
///
/// A path NO unit claims answers every unit. Every followed path comes from
/// some unit's record, so it should not happen; if it does, recompiling
/// everything is what `--watch` did before and is never wrong.
pub(crate) fn dependents(deps: &[Deps], changed: &[PathBuf]) -> BTreeSet<usize> {
    let mut hit = BTreeSet::new();
    for path in changed {
        let mut claimed = false;
        for (i, d) in deps.iter().enumerate() {
            if d.files.iter().any(|(f, _)| f == path) || d.dirs.iter().any(|x| x == path) {
                hit.insert(i);
                claimed = true;
            }
        }
        if !claimed {
            return (0..deps.len()).collect();
        }
    }
    hit
}

/// What the coalescing rule wants done at a given moment.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Step {
    /// Nothing to do yet.
    Wait,
    /// Compile. `provisional` marks the run at the head of a burst, where a
    /// failure is likelier to be a half-written file than anything the user
    /// did: such a run reports nothing and removes nothing, and is always
    /// followed by an authoritative one.
    Run { provisional: bool },
}

/// The leading-edge-with-catch-up rule, driven by a clock the caller owns.
///
/// The first change runs immediately — the common case is one save with
/// nothing after it, and making it wait for a window that will stay empty is
/// pure latency. A provisional run ALWAYS gets a catch-up, not only when it
/// fails: it compiles what is on disk the instant the change is seen, which
/// is not always what the save finally leaves there, and a run that succeeds
/// on stale content would otherwise be the last word.
///
/// `now_ms` is any monotonically non-decreasing millisecond count.
#[derive(Debug)]
pub(crate) struct Coalesce {
    window_ms: u64,
    cooling_until: Option<u64>,
    dirty: bool,
}

impl Coalesce {
    pub(crate) fn new(window: Duration) -> Self {
        Coalesce {
            window_ms: window.as_millis() as u64,
            cooling_until: None,
            dirty: false,
        }
    }

    /// A change was seen.
    pub(crate) fn on_change(&mut self, now_ms: u64) -> Step {
        if self.cooling_until.is_some() {
            self.dirty = true;
            return Step::Wait;
        }
        self.start_cooling(now_ms);
        self.dirty = true; // the catch-up a provisional run always earns
        Step::Run { provisional: true }
    }

    /// Time has passed and nothing new was seen.
    pub(crate) fn on_tick(&mut self, now_ms: u64) -> Step {
        match self.cooling_until {
            Some(until) if now_ms >= until => {
                self.cooling_until = None;
                if self.dirty {
                    self.dirty = false;
                    self.start_cooling(now_ms);
                    // Never provisional. When it was, every run in the chain
                    // declined to report and each failure asked for another,
                    // so a genuinely broken file span forever in silence.
                    Step::Run { provisional: false }
                } else {
                    Step::Wait
                }
            }
            _ => Step::Wait,
        }
    }

    /// The outcome of the run this rule asked for. An AUTHORITATIVE failure
    /// must not ask for another, or the error is reported, re-run, reported
    /// again.
    pub(crate) fn finished(&mut self, provisional: bool, ok: bool) {
        if !provisional && !ok {
            self.dirty = false;
        }
    }

    fn start_cooling(&mut self, now_ms: u64) {
        self.cooling_until = Some(now_ms + self.window_ms);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn stamp_of(n: u64) -> Stamp {
        Stamp {
            modified: Some(SystemTime::UNIX_EPOCH + Duration::from_secs(n)),
            len: n,
            digest: 0,
            mode: 0o644,
        }
    }

    /// The property a `--watch` test cannot assert: what a BURST costs. With
    /// the clock supplied, N changes inside one window is exactly two runs.
    #[test]
    fn a_burst_inside_one_window_costs_two_runs() {
        let mut c = Coalesce::new(Duration::from_millis(50));
        let mut runs = Vec::new();
        // Eight changes, 5 ms apart, all inside the first window.
        for i in 0..8u64 {
            if let Step::Run { provisional } = c.on_change(i * 5) {
                runs.push(provisional);
                c.finished(provisional, true);
            }
        }
        // The window closes.
        if let Step::Run { provisional } = c.on_tick(60) {
            runs.push(provisional);
            c.finished(provisional, true);
        }
        assert_eq!(runs, vec![true, false], "one provisional head, one catch-up");
    }

    /// The leading edge is the whole point: one save must not wait out a
    /// window that will stay empty.
    #[test]
    fn a_lone_save_compiles_immediately() {
        let mut c = Coalesce::new(Duration::from_millis(50));
        assert_eq!(c.on_change(0), Step::Run { provisional: true });
    }

    /// A provisional run earns a catch-up even when it SUCCEEDS: what it read
    /// is not always what the save finally left there.
    #[test]
    fn a_successful_provisional_run_still_gets_a_catch_up() {
        let mut c = Coalesce::new(Duration::from_millis(50));
        c.on_change(0);
        c.finished(true, true);
        assert_eq!(c.on_tick(49), Step::Wait, "not before the window closes");
        assert_eq!(c.on_tick(50), Step::Run { provisional: false });
    }

    /// …and an authoritative failure does NOT, or a broken file reports its
    /// error forever.
    #[test]
    fn an_authoritative_failure_does_not_ask_for_another() {
        let mut c = Coalesce::new(Duration::from_millis(50));
        c.on_change(0);
        c.finished(true, true);
        let step = c.on_tick(50);
        assert_eq!(step, Step::Run { provisional: false });
        c.finished(false, false);
        assert_eq!(c.on_tick(100), Step::Wait);
        assert_eq!(c.on_tick(1000), Step::Wait, "and stays quiet");
    }

    /// A change during the cool-down is not lost — it is what the catch-up is
    /// for.
    #[test]
    fn a_change_while_cooling_is_picked_up_by_the_catch_up() {
        let mut c = Coalesce::new(Duration::from_millis(50));
        c.on_change(0);
        c.finished(true, true);
        assert_eq!(c.on_change(10), Step::Wait, "coalesced into the window");
        assert_eq!(c.on_tick(50), Step::Run { provisional: false });
    }

    /// A file that is missing and stays missing is not a change on every
    /// tick — otherwise a watch with one unresolved `@use` would recompile
    /// forever.
    #[test]
    fn a_file_that_stays_missing_is_not_a_change() {
        let mut s = Snapshot::default();
        s.follow([(PathBuf::from("/gone.scss"), Stamp::MISSING)], [], &[], |_| {
            Stamp::MISSING
        });
        assert!(!s.changed(|_| Stamp::MISSING));
        // …and its appearance IS one.
        assert!(s.changed(|_| stamp_of(1)));
        assert!(!s.changed(|_| stamp_of(1)), "reported once");
    }

    /// The same second, twice: a filesystem with a one-second timestamp can
    /// leave the mtime alone across two saves, and the length catches it.
    #[test]
    fn a_same_second_save_of_a_different_length_is_a_change() {
        let mut s = Snapshot::default();
        let coarse = |len: u64| Stamp {
            modified: Some(SystemTime::UNIX_EPOCH + Duration::from_secs(1)),
            len,
            digest: 0,
            mode: 0o644,
        };
        s.follow([(PathBuf::from("/a.scss"), coarse(10))], [], &[], |_| coarse(10));
        assert!(s.changed(|_| coarse(11)));
    }

    /// Following a new set keeps what is known about the files that stay: a
    /// file that has just been READ has not just changed, and re-stamping the
    /// whole set on every compile would be a recompile on the next tick.
    #[test]
    fn following_again_does_not_invent_a_change() {
        let mut s = Snapshot::default();
        let at = |p: &str| (PathBuf::from(p), stamp_of(1));
        s.follow([at("/a.scss"), at("/b.scss")], [], &[], |_| stamp_of(1));
        s.follow([at("/a.scss"), at("/c.scss")], [], &[], |_| stamp_of(1));
        assert_eq!(s.len(), 2);
        assert!(!s.changed(|_| stamp_of(1)));
    }

    /// The interval is not a constant: measured, a 5000-file sweep is 9 ms,
    /// and repeating that every 50 ms is 18% of a core left running all
    /// afternoon.
    #[test]
    fn the_interval_grows_with_what_a_sweep_costs() {
        // Ten files: 0.014 ms. The floor decides.
        assert_eq!(next_interval(Duration::from_micros(14), 50), MIN_INTERVAL);
        // 500 files: 0.665 ms, 50x is 33 ms — still the floor.
        assert_eq!(next_interval(Duration::from_micros(665), 50), MIN_INTERVAL);
        // 2000 files: 3.2 ms, 50x is 160 ms.
        assert_eq!(
            next_interval(Duration::from_micros(3191), 50),
            Duration::from_micros(159_550)
        );
        // 5000 files: 9.1 ms, 50x is 457 ms.
        assert_eq!(
            next_interval(Duration::from_micros(9138), 50),
            Duration::from_micros(456_900)
        );
        // And a pathological sweep is capped rather than unbounded.
        assert_eq!(next_interval(Duration::from_millis(100), 50), MAX_INTERVAL);
    }

    /// A save that lands WHILE the compile is running must survive being
    /// followed again. Re-stamping the file after the compile records the
    /// new bytes as the baseline for output built from the old ones, and
    /// nothing ever compiles them — measured at 1 in 4, writing into a
    /// 680 ms compile.
    #[test]
    fn a_file_changed_during_the_compile_is_still_a_change() {
        let mut s = Snapshot::default();
        let f = PathBuf::from("/a.scss");
        s.follow([(f.clone(), stamp_of(1))], [], &[], |_| stamp_of(1));
        // The compile runs; the file is saved again; the watcher follows the
        // same set afterwards and must NOT adopt the new stamp.
        s.follow([(f.clone(), stamp_of(2))], [], &[], |_| stamp_of(2));
        assert!(s.changed(|_| stamp_of(2)), "the mid-compile save was absorbed");
    }

    /// A file this compile met for the FIRST time — the whole set, on the
    /// first compile of a watch — takes the stamp from when it was read,
    /// not from after. Otherwise a save that lands during that compile
    /// becomes the baseline and the CSS built from the older bytes stands.
    /// Measured before this: 3 of 5 lost, saving 300 ms into a 680 ms first
    /// compile.
    #[test]
    fn a_new_file_takes_the_stamp_from_when_it_was_read() {
        let mut s = Snapshot::default();
        let f = PathBuf::from("/new.scss");
        // Read at 1; saved again during the compile, so it is 2 by the time
        // the watcher follows it.
        s.follow([(f.clone(), stamp_of(1))], [], &[], |_| stamp_of(2));
        assert!(
            s.changed(|_| stamp_of(2)),
            "the save during the first compile was absorbed",
        );
    }

    /// The case two fields cannot see: same second, same length. On a
    /// filesystem that keeps whole seconds that is two ordinary saves, and
    /// without the digest the watch would sit on stale CSS forever.
    #[test]
    fn a_same_second_same_length_save_is_still_a_change() {
        let whole_second = |digest: u64| Stamp {
            modified: Some(SystemTime::UNIX_EPOCH + Duration::from_secs(1)),
            len: 10,
            digest,
            mode: 0o644,
        };
        let mut s = Snapshot::default();
        s.follow([(PathBuf::from("/a.scss"), whole_second(111))], [], &[], |_| {
            whole_second(111)
        });
        assert!(
            s.changed(|_| whole_second(222)),
            "the contents changed and nothing else did"
        );
        assert!(!s.changed(|_| whole_second(222)), "reported once");
    }

    /// …and a precise timestamp does not pay for it. `Stamp::of` reads the
    /// file only when the clock is too coarse to tell two saves apart, and
    /// `subsecond_is_fine` is what decides that — so where the stamps are
    /// fine the digest stays zero and no content is read.
    #[test]
    fn a_precise_timestamp_costs_no_read() {
        let dir = std::env::temp_dir().join(format!("sasso-stamp-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let p = dir.join("a.scss");
        std::fs::write(&p, "$c: red;\n").unwrap();
        let stamp = Stamp::of(&p);
        // Guarded by the rule itself, not by `subsec_nanos != 0`. The drift
        // that made the test below fail one Windows run in ten (e1265f2) was
        // the same weaker guard, and fixing it there left this copy: every
        // NTFS subsecond is a multiple of 100, so one in ten is also a
        // multiple of 1000 — a stamp `subsec_nanos != 0` calls precise and
        // the rule calls coarse, on which `Stamp::of` digests.
        let subsec = stamp
            .modified
            .and_then(|t| t.duration_since(SystemTime::UNIX_EPOCH).ok())
            .map_or(0, |d| d.subsec_nanos());
        if subsecond_is_fine(subsec) {
            assert_eq!(
                stamp.digest, 0,
                "a precise mtime ({subsec} ns) should not have read the file"
            );
        } else {
            // The other half of the same rule, so neither branch is a way
            // through this test that checks nothing.
            assert_ne!(
                stamp.digest, 0,
                "a coarse mtime ({subsec} ns) should have read the file"
            );
        }
        // A file that does not exist is never read either.
        assert_eq!(Stamp::of(&dir.join("nope.scss")), Stamp::MISSING);
        std::fs::remove_dir_all(&dir).ok();
    }

    /// The same, through `Stamp::of` rather than hand-made stamps: a
    /// whole-second mtime is the signal that the clock is coarse, and the
    /// digest has to actually be taken there. Forced with `set_modified`,
    /// so this does not need a filesystem that keeps whole seconds.
    #[test]
    fn a_whole_second_mtime_makes_stamp_of_read_the_contents() {
        let dir = std::env::temp_dir().join(format!("sasso-digest-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let p = dir.join("a.scss");
        // The digest rule keys on a whole-second mtime, and `set_modified`
        // (1.75) is above this crate's MSRV — so ask `Stamp::of` what it
        // would do with one, through the same private field the rule sets.
        let stamp_with = |text: &str| {
            std::fs::write(&p, text).unwrap();
            let live = Stamp::of(&p);
            Stamp {
                modified: Some(SystemTime::UNIX_EPOCH + Duration::from_secs(1_700_000_000)),
                len: live.len,
                digest: digest_of(&p, false),
                mode: live.mode,
            }
        };
        // Same length, same second: only the contents differ.
        let first = stamp_with("$c: red00;\n");
        let second = stamp_with("$c: blue0;\n");
        assert_ne!(
            first, second,
            "two same-length saves in one second must not look identical",
        );
        assert_ne!(first.digest, 0, "a whole-second mtime should have been digested");
        // …and the rule that decides it: a precise mtime reads nothing.
        //
        // Guarded by `subsecond_is_fine` itself, not by `subsec_nanos != 0`.
        // The two are not the same question — the rule also rejects a whole
        // number of microseconds — and on a 100 ns clock the gap is reachable:
        // every NTFS subsecond is a multiple of 100, so one in ten is also a
        // multiple of 1000, and on those runs `Stamp::of` digests while the
        // weaker guard still demanded that it had not. That is why this test
        // failed roughly one Windows run in ten, on master as well as here.
        let p2 = dir.join("b.scss");
        std::fs::write(&p2, "$c: red00;\n").unwrap();
        let precise = Stamp::of(&p2);
        let subsec = precise
            .modified
            .and_then(|t| t.duration_since(SystemTime::UNIX_EPOCH).ok())
            .map_or(0, |d| d.subsec_nanos());
        if subsecond_is_fine(subsec) {
            assert_eq!(
                precise.digest, 0,
                "a precise mtime ({subsec} ns) should not read the file"
            );
        } else {
            // The other half of the same rule, so neither branch is a way
            // through this test that checks nothing: a clock this coarse is
            // exactly when the contents MUST be read, which is what the two
            // saves above rely on.
            assert_ne!(
                precise.digest, 0,
                "a coarse mtime ({subsec} ns) should have read the file"
            );
        }
        std::fs::remove_dir_all(&dir).ok();
    }

    /// A directory's digest is its entries, because `fs::read` cannot read
    /// one — digesting a directory as though it were a file returned 0 every
    /// time, so on a coarse clock all three fields stayed put and a
    /// dependency arriving in it was never seen. That is the half of the
    /// watch that recovers from a missing `@use`.
    #[test]
    fn a_directorys_digest_is_what_is_in_it() {
        let dir = std::env::temp_dir().join(format!("sasso-dirdig-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let empty = digest_of(&dir, true);
        std::fs::write(dir.join("_a.scss"), "$a: 1;\n").unwrap();
        let one = digest_of(&dir, true);
        std::fs::write(dir.join("_b.scss"), "$b: 2;\n").unwrap();
        let two = digest_of(&dir, true);
        // …and a file's CONTENTS changing is not a directory change: that is
        // the file's own stamp's job, and counting it here would recompile
        // twice for one save.
        std::fs::write(dir.join("_a.scss"), "$a: 999;\n").unwrap();
        let after_edit = digest_of(&dir, true);
        // A directory of any name can provide an _index.scss.
        std::fs::create_dir(dir.join("theme.bundle")).unwrap();
        let with_directory = digest_of(&dir, true);
        std::fs::remove_dir_all(&dir).ok();

        assert_ne!(empty, one, "a file appeared");
        assert_ne!(one, two, "another file appeared");
        assert_eq!(two, after_edit, "editing a file is not a directory change");
        assert_ne!(after_edit, with_directory, "a directory appeared");
        // Reading a directory as a file is where this started.
        assert_eq!(digest_of(&std::env::temp_dir(), false), 0);
    }

    /// A directory we did NOT write into keeps its stamp, so a dependency
    /// created while the compile was running is still a change. Without
    /// this the watch records the arrival as the baseline and sits on the
    /// failed result with the fix already on disk.
    #[test]
    fn a_directory_changed_during_the_compile_is_still_a_change() {
        let mut s = Snapshot::default();
        let d = PathBuf::from("/sub");
        s.follow([], [d.clone()], &[], |_| stamp_of(1));
        // The compile ran; `_new.scss` appeared in it; we wrote nothing
        // there ourselves.
        s.follow([], [d.clone()], &[], |_| stamp_of(2));
        assert!(
            s.changed(|_| stamp_of(2)),
            "the arrival during the compile was absorbed"
        );
    }

    /// A sub-second part that is merely NON-ZERO proves nothing: a
    /// millisecond clock reports one and still cannot tell two saves inside
    /// one tick apart. What the value says is the resolution — its trailing
    /// zeros — and that is what decides whether the contents have to be
    /// read.
    #[test]
    fn the_resolution_is_read_from_the_timestamp_not_assumed() {
        // Whole seconds, and the two coarse-but-non-zero cases the old test
        // called precise.
        assert!(!subsecond_is_fine(0), "FAT and friends");
        assert!(!subsecond_is_fine(1_000_000), "a millisecond clock");
        assert!(!subsecond_is_fine(123_000_000), "still a millisecond clock");
        assert!(!subsecond_is_fine(456_000), "a microsecond clock");
        // Anything finer than a microsecond can tell two saves apart.
        assert!(subsecond_is_fine(100), "a 100 ns clock");
        assert!(subsecond_is_fine(123_456_789), "nanoseconds");
        assert!(subsecond_is_fine(1), "the finest there is");
    }

    /// Becoming readable is a change, and it is the one a watch is waiting
    /// for when a dependency exists but cannot be read. `chmod` moves no
    /// mtime, no length and no byte, so without the mode the stamp is
    /// identical before and after and the fix reaches nothing.
    #[cfg(unix)]
    #[test]
    fn a_permission_change_is_a_change() {
        use std::os::unix::fs::PermissionsExt;
        let dir = std::env::temp_dir().join(format!("sasso-mode-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let p = dir.join("_v.scss");
        std::fs::write(&p, "$c: red;\n").unwrap();
        std::fs::set_permissions(&p, std::fs::Permissions::from_mode(0o000)).unwrap();
        let locked = Stamp::of(&p);
        std::fs::set_permissions(&p, std::fs::Permissions::from_mode(0o644)).unwrap();
        let opened = Stamp::of(&p);
        std::fs::remove_dir_all(&dir).ok();
        assert_ne!(locked, opened, "chmod 000 -> 644 must be a change");
    }

    /// Two units, one dependency, read either side of a save. The later
    /// stamp used to win, which makes the new bytes the baseline and leaves
    /// the first unit's output built from the old ones forever.
    #[test]
    fn the_earliest_observation_of_a_shared_dependency_wins() {
        let mut s = Snapshot::default();
        let shared = PathBuf::from("/_v.scss");
        // Unit A read it at 1; unit B, after the save, at 2.
        s.follow(
            [(shared.clone(), stamp_of(1)), (shared.clone(), stamp_of(2))],
            [],
            &[],
            |_| stamp_of(2),
        );
        assert!(
            s.changed(|_| stamp_of(2)),
            "the save one unit compiled against was adopted as the baseline",
        );
        // …and the order it arrives in does not decide it.
        let mut s = Snapshot::default();
        s.follow(
            [(shared.clone(), stamp_of(2)), (shared.clone(), stamp_of(1))],
            [],
            &[],
            |_| stamp_of(2),
        );
        assert!(s.changed(|_| stamp_of(2)), "…in either order");
    }

    /// A file one unit could not find at all is the earliest observation
    /// there is: whatever the other saw, "not there" differs the moment it
    /// appears.
    #[test]
    fn a_missing_observation_beats_a_present_one() {
        let mut s = Snapshot::default();
        let p = PathBuf::from("/_v.scss");
        s.follow(
            [(p.clone(), stamp_of(5)), (p.clone(), Stamp::MISSING)],
            [],
            &[],
            |_| stamp_of(5),
        );
        assert!(
            s.changed(|_| stamp_of(5)),
            "the file is there and one unit had not seen it"
        );
    }

    /// A directory this watch wrote into is judged by what is in it apart
    /// from our own files.
    ///
    /// This replaces `a_directory_is_restamped_because_our_own_writes_move_it`,
    /// which asserted the older contract — `ours` was a list of DIRECTORIES
    /// and such a directory was re-stamped wholesale. That is what hid an
    /// arrival landing during the same compile. Both halves of the property
    /// are here: our own write is not a change, and somebody else's is — so the output landing there is not an arrival,
    /// and a dependency arriving there during the same compile is not
    /// hidden by it. Re-stamping such a directory wholesale did hide one.
    #[test]
    fn a_directory_we_wrote_into_still_sees_somebody_elses_arrival() {
        let dir = std::env::temp_dir().join(format!("sasso-minus-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        std::fs::write(dir.join("main.scss"), "a{b:1}\n").unwrap();
        let out = dir.join("main.css");

        let mut s = Snapshot::default();
        // The compile created its own output here.
        std::fs::write(&out, "a{b:1}\n").unwrap();
        s.follow([], [dir.clone()], std::slice::from_ref(&out), Stamp::of);
        assert!(!s.changed(Stamp::of), "our own output is not a change");

        // Overwriting it is not one either.
        std::fs::write(&out, "a{b:2}\n").unwrap();
        assert!(!s.changed(Stamp::of), "and neither is rewriting it");

        // Somebody else's file is.
        std::fs::write(dir.join("_v.scss"), "$c: red;\n").unwrap();
        let seen = s.changed(Stamp::of);
        std::fs::remove_dir_all(&dir).ok();
        assert!(seen, "a dependency arrived and the directory was ours");
    }

    /// On Linux, Dart Sass 1.104.1 recompiles only the saved entry when a
    /// poll falls between creating the swapfile and renaming it (2026-12-11).
    #[test]
    fn a_swapfile_visible_during_a_poll_leaves_the_directory_unchanged() {
        let dir = std::env::temp_dir().join(format!("sasso-swapfile-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let entry = dir.join("c.scss");
        let tmp = dir.join(".c.scss.swp");
        let output = dir.join("c.css");
        std::fs::write(&entry, "a{}").unwrap();
        std::fs::write(&output, "").unwrap();
        for ours in [&[][..], std::slice::from_ref(&output)] {
            let mut snapshot = Snapshot::default();
            snapshot.follow([(entry.clone(), stamp_of(1))], [dir.clone()], ours, |_| {
                stamp_of(1)
            });
            std::fs::write(&tmp, "a{b:c}").unwrap();
            // Drive directory and file stamps separately, independent of the
            // filesystem's mtime resolution.
            let changes = snapshot.changes(|path| if path == dir { stamp_of(2) } else { stamp_of(1) });
            assert!(changes.is_empty(), "{changes:?}");
            std::fs::rename(&tmp, &entry).unwrap();
            assert_eq!(snapshot.changes(|_| stamp_of(3)), std::slice::from_ref(&entry));
        }
        std::fs::remove_dir_all(dir).unwrap();
    }

    /// A dangling symlink to a non-stylesheet target cannot resolve an import
    /// yet, so excluding it from the directory fingerprint makes creating that
    /// target look like an arrival.
    #[cfg(unix)]
    #[test]
    fn a_dangling_dependency_symlink_becomes_an_arrival_when_its_target_appears() {
        let dir = std::env::temp_dir().join(format!("sasso-dangling-symlink-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        let entry = dir.join("main.scss");
        let output = dir.join("main.css");
        let link = dir.join("_dep.scss");
        let target = dir.join("dep.data");
        let swap = dir.join(".main.scss.swp");
        std::fs::write(&entry, "@use \"dep\";\n").unwrap();
        std::fs::write(&output, "").unwrap();
        std::os::unix::fs::symlink("dep.data", &link).unwrap();

        for ours in [&[][..], std::slice::from_ref(&output)] {
            let mut snapshot = Snapshot::default();
            snapshot.follow([(entry.clone(), stamp_of(1))], [dir.clone()], ours, |_| {
                stamp_of(1)
            });

            std::fs::write(&swap, "ignored").unwrap();
            let changes = snapshot.changes(|path| if path == dir { stamp_of(2) } else { stamp_of(1) });
            assert!(changes.is_empty(), "{changes:?}");
            std::fs::remove_file(&swap).unwrap();

            std::fs::write(&target, "$c: blue;\n").unwrap();
            assert_eq!(
                snapshot.changes(|path| if path == dir { stamp_of(3) } else { stamp_of(1) }),
                std::slice::from_ref(&dir)
            );

            std::fs::remove_file(&target).unwrap();
            assert_eq!(
                snapshot.changes(|path| if path == dir { stamp_of(4) } else { stamp_of(1) }),
                std::slice::from_ref(&dir)
            );
        }

        // Verify the coarse-clock directory digest directly as well.
        std::os::unix::fs::symlink("target.data", dir.join("other.data")).unwrap();
        let before_other = digest_of(&dir, true);
        std::fs::write(dir.join("target.data"), "ignored").unwrap();
        assert_eq!(before_other, digest_of(&dir, true));

        std::os::unix::fs::symlink("target_dir", dir.join("theme")).unwrap();
        let before_dir = digest_of(&dir, true);
        std::fs::create_dir(dir.join("target_dir")).unwrap();
        assert_ne!(before_dir, digest_of(&dir, true));

        std::fs::remove_dir_all(&dir).ok();
    }

    /// Creating a dangling symlink's target in another directory does not move
    /// the symlink's containing directory mtime, so symlink target availability
    /// must be checked independently.
    #[cfg(unix)]
    #[test]
    fn a_dangling_symlink_to_another_directory_triggers_without_moving_dir_mtime() {
        let dir = std::env::temp_dir().join(format!("sasso-cross-symlink-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        let src = dir.join("src");
        let generated = dir.join("generated");
        std::fs::create_dir_all(&src).unwrap();
        std::fs::create_dir_all(&generated).unwrap();

        let main = src.join("main.scss");
        let dep_sass = src.join("_dep.sass");
        let dep_link = src.join("_dep.scss");
        let dep_target = generated.join("dep.data");
        std::fs::write(&main, "@use \"dep\";\n.a { color: dep.$c; }\n").unwrap();
        std::fs::write(&dep_sass, "$c: red\n").unwrap();
        std::os::unix::fs::symlink("../generated/dep.data", &dep_link).unwrap();

        let mut snapshot = Snapshot::default();
        snapshot.follow(
            [(main.clone(), stamp_of(1)), (dep_sass.clone(), stamp_of(1))],
            [src.clone(), generated.clone()],
            &[],
            |_| stamp_of(1),
        );

        std::fs::write(&dep_target, "$c: blue;\n").unwrap();
        let changes = snapshot.changes(|p| if p == generated { stamp_of(2) } else { stamp_of(1) });
        assert_eq!(changes, std::slice::from_ref(&src));

        let idle = snapshot.changes(|p| if p == generated { stamp_of(2) } else { stamp_of(1) });
        assert!(idle.is_empty(), "{idle:?}");

        std::fs::remove_file(&dep_target).unwrap();
        let removed = snapshot.changes(|p| if p == generated { stamp_of(3) } else { stamp_of(1) });
        assert_eq!(removed, std::slice::from_ref(&src));

        // A dangling symlink created after `follow` moves `src`'s mtime without
        // changing its digest, and must still be tracked for later target creation.
        let late_link = src.join("_late.scss");
        let late_target = generated.join("late.data");
        std::os::unix::fs::symlink("../generated/late.data", &late_link).unwrap();
        let created_dangling = snapshot.changes(|p| {
            if p == src {
                stamp_of(2)
            } else if p == generated {
                stamp_of(3)
            } else {
                stamp_of(1)
            }
        });
        assert!(created_dangling.is_empty(), "{created_dangling:?}");

        std::fs::write(&late_target, "$l: green;\n").unwrap();
        let target_appeared = snapshot.changes(|p| {
            if p == src {
                stamp_of(2)
            } else if p == generated {
                stamp_of(4)
            } else {
                stamp_of(1)
            }
        });
        assert_eq!(target_appeared, std::slice::from_ref(&src));

        std::fs::remove_dir_all(&dir).ok();
    }

    /// An atomic save — write a temporary file, rename it over the original —
    /// moves the directory's mtime and leaves its names as they were. The
    /// FILE reports that save; the directory must not, or every unit that
    /// follows the directory recompiles for it (#198). Something arriving
    /// there still counts, and so does something leaving.
    #[test]
    fn an_atomic_save_is_not_an_arrival_in_its_directory() {
        let dir = std::env::temp_dir().join(format!("sasso-atomic-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let file = dir.join("_v.scss");
        std::fs::write(&file, "$c: red;\n").unwrap();

        let mut s = Snapshot::default();
        s.follow([(file.clone(), Stamp::of(&file))], [dir.clone()], &[], Stamp::of);
        let dir_before = Stamp::of(&dir);

        let tmp = dir.join(".v.scss.tmp");
        std::fs::write(&tmp, "$c: blue;\n").unwrap();
        std::fs::rename(&tmp, &file).unwrap();
        let moved = Stamp::of(&dir) != dir_before;
        let seen = s.changes(Stamp::of);

        // A pause before each step, or Windows reads the step as no change:
        // its timestamps have a 100 ns field and advance by the clock tick,
        // ~15.6 ms, so a directory created into and emptied inside one tick
        // keeps its stamp. CI failed on the departure without this. A poll
        // cannot see a change its clock does not record; neither can dart's.
        let tick = || std::thread::sleep(std::time::Duration::from_millis(50));
        tick();
        std::fs::write(dir.join("_new.scss"), "").unwrap();
        let arrival = s.changes(Stamp::of);
        tick();
        std::fs::remove_file(dir.join("_new.scss")).unwrap();
        let departure = s.changes(Stamp::of);
        std::fs::remove_dir_all(&dir).ok();

        // Verified on macOS; where a rename leaves the directory's mtime
        // alone the rest still holds, it just proves less.
        if cfg!(unix) {
            assert!(
                moved,
                "the rename did not move the directory's mtime, so this proves nothing"
            );
        }
        assert_eq!(seen, [file], "the save is the file's, not the directory's");
        assert_eq!(arrival, std::slice::from_ref(&dir), "a new name is an arrival");
        assert_eq!(departure, [dir], "and a name leaving is a change too");
    }

    fn deps(files: &[&str], dirs: &[&str]) -> Deps {
        Deps {
            files: files.iter().map(|f| (PathBuf::from(f), stamp_of(1))).collect(),
            dirs: dirs.iter().map(PathBuf::from).collect(),
        }
    }

    fn picked(deps: &[Deps], changed: &[&str]) -> Vec<usize> {
        let changed: Vec<PathBuf> = changed.iter().map(PathBuf::from).collect();
        dependents(deps, &changed).into_iter().collect()
    }

    /// #198: `a`, `b` and `c` side by side, `_x` used by `a` alone. dart
    /// recompiles `a` for a save to `_x`; so must this.
    #[test]
    fn a_change_recompiles_only_the_units_that_read_it() {
        let units = [
            deps(&["a.scss", "_x.scss", "_shared.scss"], &["/w"]),
            deps(&["b.scss", "_shared.scss"], &["/w"]),
            deps(&["c.scss"], &["/w"]),
        ];
        assert_eq!(picked(&units, &["_x.scss"]), [0]);
        assert_eq!(picked(&units, &["_shared.scss"]), [0, 1]);
        assert_eq!(picked(&units, &["c.scss"]), [2], "an entry is its own dependency");
        assert_eq!(picked(&units, &["_x.scss", "c.scss"]), [0, 2]);
    }

    /// A directory stands for the dependencies that could still arrive in it,
    /// so it calls for the units that would look there — and no others.
    #[test]
    fn a_changed_directory_recompiles_the_units_that_follow_it() {
        let units = [
            deps(&["a/main.scss"], &["/w/a", "/w/a/sub"]),
            deps(&["b/main.scss"], &["/w/b"]),
        ];
        assert_eq!(picked(&units, &["/w/a/sub"]), [0]);
        assert_eq!(picked(&units, &["/w/b"]), [1]);
    }

    /// Every followed path comes from some unit's record, so an unclaimed one
    /// means the bookkeeping is wrong somewhere — and the safe answer to that
    /// is the old one, everything.
    #[test]
    fn a_change_nobody_claims_recompiles_everything() {
        let units = [deps(&["a.scss"], &[]), deps(&["b.scss"], &[])];
        assert_eq!(picked(&units, &["elsewhere.scss"]), [0, 1]);
        assert_eq!(
            picked(&units, &[]),
            Vec::<usize>::new(),
            "and no change is no run"
        );
    }
}
