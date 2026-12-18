/// Pure engine logic — no Bevy, no WASM, no I/O.
///
/// All functions here are deterministic and independently testable.
/// The ECS systems in main.rs call these; `cargo test --lib` exercises them.

pub mod audio;
pub mod bindings;
pub mod crash;
pub mod figure;
pub mod kit;
pub mod game;
pub mod gravity;
pub mod heist;
pub mod i18n;
pub mod palette;
pub mod sign;
pub mod soft_body;
pub mod vehicle;
pub mod persistence;
pub mod scaffold;

// ─── Anti-cheat / Trust ──────────────────────────────────────────────────────

/// Tracks P2P peer trust scores keyed by a raw u64 peer id.
/// Starts at 1.0; drops on suspected cheating; negative = banned.
#[derive(Default)]
pub struct TrustLedger {
    pub peer_scores: std::collections::HashMap<u64, f32>,
}

impl TrustLedger {
    /// Penalise a peer, reducing its trust score.
    pub fn penalize(&mut self, peer: u64, penalty: f32) {
        let score = self.peer_scores.entry(peer).or_insert(1.0);
        *score -= penalty;
    }

    /// Returns `true` if the peer is still considered trustworthy (score >= 0).
    pub fn is_trusted(&self, peer: u64) -> bool {
        self.peer_scores.get(&peer).copied().unwrap_or(1.0) >= 0.0
    }

    /// Returns the current trust score for a peer (default 1.0).
    pub fn score(&self, peer: u64) -> f32 {
        self.peer_scores.get(&peer).copied().unwrap_or(1.0)
    }
}

// ─── Anti-cheat geometry ──────────────────────────────────────────────────────

/// Returns `true` if the Euclidean distance between the player (px,py,pz) and
/// target (tx,ty,tz) is within `max_dist`.
///
/// This is the core anti-cheat predicate. It is a pure function so it can be
/// formally verified by Kani and property-tested by proptest.
pub fn is_action_physically_possible(
    px: f32, py: f32, pz: f32,
    tx: f32, ty: f32, tz: f32,
    max_dist: f32,
) -> bool {
    let dx = px - tx;
    let dy = py - ty;
    let dz = pz - tz;
    dx * dx + dy * dy + dz * dz <= max_dist * max_dist
}

// ─── Economy helpers ──────────────────────────────────────────────────────────

/// Unpack the economy params packed integer returned by the WASM mod.
/// Contract: high 16 bits = supply, low 16 bits = demand.
pub fn unpack_economy_params(packed: i32) -> (i32, i32) {
    ((packed >> 16) & 0xFFFF, packed & 0xFFFF)
}

/// Pack supply/demand into a single i32 for WASM return values.
pub fn pack_economy_params(supply: i32, demand: i32) -> i32 {
    ((supply & 0xFFFF) << 16) | (demand & 0xFFFF)
}

// ─── ModState helpers ─────────────────────────────────────────────────────────

/// Clamp a raw mod-state value returned from WASM into a safe range.
pub fn clamp_mod_state(value: i32, min: i32, max: i32) -> i32 {
    value.clamp(min, max)
}

/// Quiet seconds the mod's `tick` needs before it may decay a wanted star.
pub const WANTED_IDLE_SECS: f32 = 8.0;

/// Advance the idle window the host hands to the mod's `tick` (wanted decay).
///
/// The mod decays one star per quiet interval, so the window only runs while
/// the player is already wanted at the same level: a fresh crime or a clear
/// player restarts it, instead of a new crime inheriting time served before it
/// and decaying on the next frame.
///
/// Returns the window after `dt` and whether the mod should be ticked now.
pub fn advance_wanted_idle(elapsed: f32, dt: f32, state: u32, last_state: u32) -> (f32, bool) {
    if state == 0 || state > last_state {
        return (dt, false);
    }
    let next = elapsed + dt;
    (next, next >= WANTED_IDLE_SECS)
}

// ─── Teardown / fracture helpers ──────────────────────────────────────────────

/// A voxel is supported if it sits below the ground plane, or the cell
/// immediately underneath is solid. The engine supplies `below_is_solid`;
/// the predicate is pure so it can be property-tested and Kani-checked.
pub fn voxel_has_support(y: i32, below_is_solid: bool) -> bool {
    y < 0 || below_is_solid
}

/// Chebyshev (chessboard) distance between two voxel cells.
pub fn chebyshev_distance(ax: i32, ay: i32, az: i32, bx: i32, by: i32, bz: i32) -> i32 {
    (ax - bx).abs().max((ay - by).abs()).max((az - bz).abs())
}

/// Offsets in a Chebyshev ball of `spread`, excluding the origin.
/// The engine iterates these after a break and asks the mod what may collapse.
pub fn fracture_offsets(spread: i32) -> Vec<(i32, i32, i32)> {
    let spread = spread.max(0);
    let mut out = Vec::new();
    for x in -spread..=spread {
        for y in -spread..=spread {
            for z in -spread..=spread {
                if x == 0 && y == 0 && z == 0 {
                    continue;
                }
                out.push((x, y, z));
            }
        }
    }
    out
}

/// Pack a voxel catalog index into the 0..=255 material range used by the renderer.
pub fn clamp_voxel_type(voxel_type: i32) -> u8 {
    voxel_type.clamp(0, 255) as u8
}

/// Split a comma-separated name catalog. Empty fragments are dropped.
pub fn parse_name_catalog(csv: &str) -> Vec<String> {
    csv.split(',')
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(|s| s.to_string())
        .collect()
}

/// Look up a catalog name by meshing index. Missing index → None.
pub fn catalog_name(catalog: &[String], index: i32) -> Option<&str> {
    catalog.get(index as usize).map(String::as_str)
}

/// Lead catalog first; later mods append names the lead does not already have.
pub fn merge_name_catalogs(layers: &[Vec<String>]) -> Vec<String> {
    let mut out = Vec::new();
    for layer in layers {
        for name in layer {
            if !name.is_empty() && !out.iter().any(|existing| existing == name) {
                out.push(name.clone());
            }
        }
    }
    out
}

/// Look up a catalog index by English name.
pub fn catalog_index(catalog: &[String], name: &str) -> Option<u8> {
    catalog
        .iter()
        .position(|entry| entry == name)
        .and_then(|i| u8::try_from(i).ok())
}

/// Player edits `voxel-at` can see. Worldgen is used when a cell is absent.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum VoxelOverlay {
    Air,
    Solid(String),
}

static VOXEL_OVERLAY: std::sync::LazyLock<
    std::sync::RwLock<std::collections::HashMap<(i32, i32, i32), VoxelOverlay>>,
> = std::sync::LazyLock::new(|| std::sync::RwLock::new(std::collections::HashMap::new()));

pub fn overlay_get(x: i32, y: i32, z: i32) -> Option<VoxelOverlay> {
    VOXEL_OVERLAY
        .read()
        .ok()?
        .get(&(x, y, z))
        .cloned()
}

pub fn overlay_set(x: i32, y: i32, z: i32, voxel: VoxelOverlay) {
    crate::persistence::persist_overlay_set(x, y, z, voxel.clone());
    if let Ok(mut map) = VOXEL_OVERLAY.write() {
        map.insert((x, y, z), voxel);
    }
}

/// Guest `voxel-set` writes, flushed on the play thread (Luanti `core.set_node`).
#[derive(Clone, Debug)]
pub struct VoxelWrite {
    pub x: i32,
    pub y: i32,
    pub z: i32,
    pub name: String,
}

struct VoxelWriteQueue {
    pending: Vec<VoxelWrite>,
    shed: std::collections::HashSet<(i32, i32, i32)>,
}

static VOXEL_WRITES: std::sync::LazyLock<std::sync::Mutex<VoxelWriteQueue>> =
    std::sync::LazyLock::new(|| {
        std::sync::Mutex::new(VoxelWriteQueue {
            pending: Vec::new(),
            shed: std::collections::HashSet::new(),
        })
    });

/// Guest `voxel-set` pending-list cap. Overlay still records every write;
/// shed cells are flushed from overlay on the next take so the mesh is not lost.
pub const VOXEL_WRITE_CAP: usize = 256;

pub fn queue_voxel_write(x: i32, y: i32, z: i32, name: impl Into<String>) {
    let name = name.into();
    let overlay = if name.is_empty() || name == "air" {
        VoxelOverlay::Air
    } else {
        VoxelOverlay::Solid(name.clone())
    };
    overlay_set(x, y, z, overlay);
    if let Ok(mut queue) = VOXEL_WRITES.lock() {
        if queue.pending.len() >= VOXEL_WRITE_CAP {
            let dropped = queue.pending.remove(0);
            queue.shed.insert((dropped.x, dropped.y, dropped.z));
        }
        queue.shed.remove(&(x, y, z));
        queue.pending.push(VoxelWrite { x, y, z, name });
    }
}

pub fn take_voxel_writes() -> Vec<VoxelWrite> {
    let Ok(mut queue) = VOXEL_WRITES.lock() else {
        return Vec::new();
    };
    let mut writes = std::mem::take(&mut queue.pending);
    let shed = std::mem::take(&mut queue.shed);
    let queued: std::collections::HashSet<_> = writes
        .iter()
        .map(|write| (write.x, write.y, write.z))
        .collect();
    for (x, y, z) in shed {
        if queued.contains(&(x, y, z)) {
            continue;
        }
        let name = overlay_name(x, y, z).unwrap_or_else(|| "air".into());
        writes.push(VoxelWrite { x, y, z, name });
    }
    writes
}

/// Local player for guest `player()` (Luanti `get_player_by_name` snapshot).
#[derive(Clone, Copy, Debug)]
pub struct PlayerSnap {
    pub x: f32,
    pub y: f32,
    pub z: f32,
    pub yaw: f32,
    pub state: i32,
    pub wallet: i32,
}

static PLAYER_SNAP: std::sync::LazyLock<std::sync::RwLock<Option<PlayerSnap>>> =
    std::sync::LazyLock::new(|| std::sync::RwLock::new(None));

pub fn set_player_snap(snap: PlayerSnap) {
    if let Ok(mut slot) = PLAYER_SNAP.write() {
        *slot = Some(snap);
    }
}

pub fn player_snap() -> Option<PlayerSnap> {
    PLAYER_SNAP.read().ok().and_then(|slot| *slot)
}

pub fn clear_player_snap() {
    if let Ok(mut slot) = PLAYER_SNAP.write() {
        *slot = None;
    }
}

pub fn overlay_clear() {
    if let Ok(mut queue) = VOXEL_WRITES.lock() {
        queue.pending.clear();
        queue.shed.clear();
    }
    if let Ok(mut map) = VOXEL_OVERLAY.write() {
        map.clear();
    }
}

pub fn overlay_name(x: i32, y: i32, z: i32) -> Option<String> {
    match overlay_get(x, y, z)? {
        VoxelOverlay::Air => Some("air".into()),
        VoxelOverlay::Solid(name) => Some(name),
    }
}

// ─── Connectivity (Teardown support) ──────────────────────────────────────────

pub const FACE_NEIGHBORS: [(i32, i32, i32); 6] = [
    (1, 0, 0),
    (-1, 0, 0),
    (0, 1, 0),
    (0, -1, 0),
    (0, 0, 1),
    (0, 0, -1),
];

/// Maximum number of solid cells returned by `find_floating_component` before
/// treating the structure as too large to collapse on the main thread.
pub const MAX_FLOATING_COMPONENT_CELLS: usize = 2048;

/// 6-connected flood fill: can `start` walk through solid cells to bedrock (`y < 0`)
/// within `max_hops`? Used so cantilevers stay up if they still touch the ground.
pub fn find_floating_component(
    start: (i32, i32, i32),
    max_hops: u32,
    mut is_solid: impl FnMut(i32, i32, i32) -> bool,
) -> Option<std::collections::HashSet<(i32, i32, i32)>> {
    if start.1 < 0 {
        return None;
    }
    if !is_solid(start.0, start.1, start.2) {
        return None;
    }
    let mut visited = std::collections::HashSet::new();
    let mut solid = std::collections::HashSet::new();
    let mut queue = std::collections::VecDeque::new();
    visited.insert(start);
    solid.insert(start);
    queue.push_back((start, 0u32));
    while let Some(((x, y, z), hops)) = queue.pop_front() {
        if y < 0 {
            return None;
        }
        if hops >= max_hops {
            return None;
        }
        for (dx, dy, dz) in FACE_NEIGHBORS {
            let n = (x + dx, y + dy, z + dz);
            if !visited.insert(n) {
                continue;
            }
            if n.1 < 0 {
                return None;
            }
            if is_solid(n.0, n.1, n.2) {
                if solid.len() >= MAX_FLOATING_COMPONENT_CELLS {
                    return None;
                }
                solid.insert(n);
                queue.push_back((n, hops + 1));
            }
        }
    }
    Some(solid)
}

pub fn is_connected_to_ground(
    start: (i32, i32, i32),
    max_hops: u32,
    mut is_solid: impl FnMut(i32, i32, i32) -> bool,
) -> bool {
    if start.1 < 0 {
        return true;
    }
    if !is_solid(start.0, start.1, start.2) {
        return false;
    }
    let mut seen = std::collections::HashSet::new();
    let mut queue = std::collections::VecDeque::new();
    seen.insert(start);
    queue.push_back((start, 0u32));
    while let Some(((x, y, z), hops)) = queue.pop_front() {
        if y < 0 {
            return true;
        }
        if hops >= max_hops {
            continue;
        }
        for (dx, dy, dz) in FACE_NEIGHBORS {
            let n = (x + dx, y + dy, z + dz);
            if !seen.insert(n) {
                continue;
            }
            if n.1 < 0 || is_solid(n.0, n.1, n.2) {
                queue.push_back((n, hops + 1));
            }
        }
    }
    false
}

/// Default Matchbox host (signaling). Rooms are path suffixes on this URL.
pub const DEFAULT_P2P_HOST: &str = "localhost:3536";

/// Preset rooms the menu Room row cycles. Last step returns to off (single-player).
pub const DEFAULT_P2P_ROOMS: &[&str] = &["hanga_room", "hanga_heist", "hanga_test"];

/// Default Matchbox room. Only used when the player opts into `--p2p` or Multiplayer.
pub const DEFAULT_P2P_URL: &str = "ws://localhost:3536/hanga_room";

/// Last path segment of a Matchbox URL (`ws://host/room` → `room`).
pub fn p2p_room_name(url: &str) -> &str {
    url.rsplit('/')
        .next()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or(url)
}

/// Cycle None → first preset → … → last preset → None (P2P off).
/// A custom `--p2p` URL that is not a preset steps to off.
pub fn cycle_p2p_url(current: Option<&str>) -> Option<String> {
    let next = match current {
        None => DEFAULT_P2P_ROOMS[0],
        Some(url) => {
            let name = p2p_room_name(url);
            match DEFAULT_P2P_ROOMS.iter().position(|room| *room == name) {
                Some(i) if i + 1 < DEFAULT_P2P_ROOMS.len() => DEFAULT_P2P_ROOMS[i + 1],
                _ => return None,
            }
        }
    };
    Some(format!("ws://{DEFAULT_P2P_HOST}/{next}"))
}

/// `Some(url)` if `--p2p` is present. A following non-flag argument overrides the room URL.
pub fn parse_p2p_url(args: &[String]) -> Option<String> {
    let mut i = 0;
    while i < args.len() {
        if args[i] == "--p2p" {
            if i + 1 < args.len() && !args[i + 1].starts_with('-') {
                return Some(args[i + 1].clone());
            }
            return Some(DEFAULT_P2P_URL.to_string());
        }
        i += 1;
    }
    None
}

/// Graphical `nix run` shows a menu. Headless / text / agent / `--play` / `--p2p` skip it.
pub fn should_skip_menu(args: &[String]) -> bool {
    args.iter().any(|a| {
        matches!(
            a.as_str(),
            "--play" | "--skip-menu" | "--headless" | "--text-client" | "--agent-client" | "--p2p"
        )
    })
}

pub const DEFAULT_MOD: &str = "urban_chaos";

/// `--mod urban_chaos` or `--mod /path/to/mod.wasm`. Defaults to the lead of the default game.
pub fn parse_mod_spec(args: &[String]) -> String {
    args.windows(2)
        .find(|w| w[0] == "--mod")
        .map(|w| w[1].clone())
        .unwrap_or_else(|| DEFAULT_MOD.to_string())
}

/// Resolve a mod spec to a `.wasm` path. First existing candidate wins.
///
/// Search order: an explicit file, `HANGA_MODS`, next to the binary, `share/hanga/mods`,
/// then Cargo `target/...` and the historical `mods/<name>/target/...` layout.
pub fn resolve_wasm_path(
    spec: &str,
    cwd: &std::path::Path,
    exe_dir: Option<&std::path::Path>,
    env_mods: Option<&std::path::Path>,
) -> std::path::PathBuf {
    use std::path::{Path, PathBuf};

    let direct = Path::new(spec);
    if spec.ends_with(".wasm") || direct.is_file() {
        return if direct.is_absolute() {
            direct.to_path_buf()
        } else {
            cwd.join(direct)
        };
    }

    let file = format!("{spec}.wasm");
    let mut candidates: Vec<PathBuf> = Vec::new();
    // Authoring a scratch mod: a WASM built in the cwd wins over an installed
    // one, so `--mod hello-world` picks up `./hello-world.wasm`.
    candidates.push(cwd.join(&file));
    if let Some(dir) = env_mods {
        candidates.push(dir.join(&file));
    }
    if let Some(exe) = exe_dir {
        candidates.push(exe.join("mods").join(&file));
        if let Some(root) = exe.parent() {
            candidates.push(root.join("share/hanga/mods").join(&file));
        }
    }
    candidates.push(cwd.join("mods").join(&file));
    for profile in ["release", "debug"] {
        candidates.push(
            cwd.join("target/wasm32-unknown-unknown")
                .join(profile)
                .join(&file),
        );
        candidates.push(
            cwd.join("mods")
                .join(spec)
                .join("target/wasm32-unknown-unknown")
                .join(profile)
                .join(&file),
        );
    }

    for path in &candidates {
        if path.is_file() {
            return path.clone();
        }
    }

    env_mods
        .map(|dir| dir.join(&file))
        .or_else(|| exe_dir.map(|dir| dir.join("mods").join(&file)))
        .unwrap_or_else(|| {
            cwd.join("mods")
                .join(spec)
                .join("target/wasm32-unknown-unknown/debug")
                .join(file)
        })
}

fn fnv_mix(mut h: u64, w: u64) -> u64 {
    h ^= w;
    h.wrapping_mul(0x0000_0100_0000_01B3)
}

fn fingerprint_bytes(mut h: u64, bytes: &[u8]) -> u64 {
    for b in bytes {
        h = fnv_mix(h, *b as u64);
    }
    h
}

/// Stable fingerprint of an optimistic action (for logs / duplicate detection).
pub fn action_fingerprint(kind: &str, x: i32, y: i32, z: i32, extra: &str) -> u64 {
    let mut h = 0xcbf29ce484222325u64;
    h = fingerprint_bytes(h, kind.as_bytes());
    for w in [x as u64, y as u64, z as u64] {
        h = fnv_mix(h, w);
    }
    fingerprint_bytes(h, extra.as_bytes())
}

/// Peers reject an action whose claimed fingerprint does not match the payload.
/// This is a content hash, not a cryptographic signature (`sign` is Ed25519).
pub fn verify_action_signature(
    kind: &str,
    x: i32,
    y: i32,
    z: i32,
    extra: &str,
    claimed: u64,
) -> bool {
    action_fingerprint(kind, x, y, z, extra) == claimed
}

/// Hotbar row (digits 1–9). Selected index always lives in `0..HOTBAR_SLOTS`.
pub const HOTBAR_SLOTS: usize = 9;
/// Main bag below the hotbar (3×9).
pub const BAG_SLOTS: usize = 27;
/// Total player inventory length (`HOTBAR_SLOTS + BAG_SLOTS`).
pub const INVENTORY_SLOTS: usize = HOTBAR_SLOTS + BAG_SLOTS;

/// Put `item` into the first matching or empty slot. Returns false if the bag is full.
pub fn inventory_add(items: &mut [String], counts: &mut [u32], item: &str) -> bool {
    if item.is_empty() || items.len() != counts.len() {
        return false;
    }
    for i in 0..items.len() {
        if items[i] == item && counts[i] > 0 && counts[i] < 999 {
            counts[i] += 1;
            return true;
        }
    }
    for i in 0..items.len() {
        if items[i].is_empty() || counts[i] == 0 {
            items[i] = item.to_string();
            counts[i] = 1;
            return true;
        }
    }
    false
}

/// Take one item from `selected`. Clears the slot when the count hits zero.
pub fn inventory_take(items: &mut [String], counts: &mut [u32], selected: usize) -> Option<String> {
    if selected >= items.len() || items.len() != counts.len() {
        return None;
    }
    if items[selected].is_empty() || counts[selected] == 0 {
        return None;
    }
    let id = items[selected].clone();
    counts[selected] -= 1;
    if counts[selected] == 0 {
        items[selected].clear();
    }
    Some(id)
}

pub fn clamp_hotbar_index(index: i32) -> usize {
    index.clamp(0, (HOTBAR_SLOTS as i32) - 1) as usize
}

/// Swap two slots in place. No-op when indexes are equal or out of range.
pub fn inventory_swap_slots(
    items: &mut [String],
    counts: &mut [u32],
    a: usize,
    b: usize,
) -> bool {
    if items.len() != counts.len() || a >= items.len() || b >= items.len() {
        return false;
    }
    if a == b {
        return true;
    }
    items.swap(a, b);
    counts.swap(a, b);
    true
}

/// Drop stack `(item, count)` onto `dest`. Merges when same id; otherwise swaps
/// with whatever was in the destination. Returns the leftover cursor stack
/// `(item, count)` (empty item / 0 when fully placed).
pub fn inventory_place_stack(
    items: &mut [String],
    counts: &mut [u32],
    dest: usize,
    item: &str,
    count: u32,
) -> (String, u32) {
    if item.is_empty() || count == 0 || items.len() != counts.len() || dest >= items.len() {
        return (item.to_string(), count);
    }
    let dest_empty = items[dest].is_empty() || counts[dest] == 0;
    if dest_empty {
        let moved = count.min(999);
        items[dest] = item.to_string();
        counts[dest] = moved;
        let left = count - moved;
        return if left == 0 {
            (String::new(), 0)
        } else {
            (item.to_string(), left)
        };
    }
    if items[dest] == item {
        let space = 999u32.saturating_sub(counts[dest]);
        let moved = count.min(space);
        counts[dest] += moved;
        let left = count - moved;
        if left == 0 {
            (String::new(), 0)
        } else {
            (item.to_string(), left)
        }
    } else {
        let prev_item = items[dest].clone();
        let prev_count = counts[dest];
        items[dest] = item.to_string();
        counts[dest] = count.min(999);
        (prev_item, prev_count)
    }
}

/// Pull an entire stack out of `src` for drag-and-drop.
pub fn inventory_pick_stack(
    items: &mut [String],
    counts: &mut [u32],
    src: usize,
) -> Option<(String, u32)> {
    if items.len() != counts.len() || src >= items.len() {
        return None;
    }
    if items[src].is_empty() || counts[src] == 0 {
        return None;
    }
    let item = std::mem::take(&mut items[src]);
    let count = counts[src];
    counts[src] = 0;
    Some((item, count))
}

/// Merge/insert a whole stack into matching or empty slots. Returns leftover count.
pub fn inventory_insert_stack(
    items: &mut [String],
    counts: &mut [u32],
    item: &str,
    mut count: u32,
) -> u32 {
    if item.is_empty() || count == 0 || items.len() != counts.len() {
        return count;
    }
    for i in 0..items.len() {
        if items[i] == item && counts[i] > 0 && counts[i] < 999 {
            let space = 999u32.saturating_sub(counts[i]);
            let moved = count.min(space);
            counts[i] += moved;
            count -= moved;
            if count == 0 {
                return 0;
            }
        }
    }
    for i in 0..items.len() {
        if items[i].is_empty() || counts[i] == 0 {
            let moved = count.min(999);
            items[i] = item.to_string();
            counts[i] = moved;
            count -= moved;
            if count == 0 {
                return 0;
            }
        }
    }
    count
}

/// Parsed `container-kit` reply. Empty `kind` / zero slots = not a container.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct ContainerKit {
    pub kind: String,
    pub slots: usize,
}

pub fn parse_container_kit_node(node: &crate::kit::Node) -> ContainerKit {
    if node.is_empty() {
        return ContainerKit::default();
    }
    let kind = match node {
        crate::kit::Node::Text(text) => text.clone(),
        _ => node.get("kind").map(crate::kit::Node::text).unwrap_or_default(),
    };
    let slots = match node {
        crate::kit::Node::Text(_) => {
            if kind.is_empty() {
                0
            } else {
                27
            }
        }
        _ => node
            .get("slots")
            .and_then(crate::kit::Node::as_i32)
            .unwrap_or(0)
            .max(0) as usize,
    };
    if kind.is_empty() || slots == 0 {
        ContainerKit::default()
    } else {
        ContainerKit {
            kind,
            slots: slots.min(54),
        }
    }
}

pub const LOOK_SENSITIVITY: f32 = 0.0025;

// ─── Movement impulses (text / agent clients) ────────────────────────────────
//
// The graphical client holds a key and `player_movement` re-derives `walk`
// velocity every frame. Text and agent clients send one-shot commands instead,
// so they cannot hold a key: the host turns the command into a short coalesced
// walk velocity that the physics clock actually integrates.

/// How long a one-shot `move forward` keeps walking velocity, in milliseconds.
pub const MOVE_PULSE_MS: f32 = 350.0;

/// Fraction of `walk` still available at the end of a pulse. Exported for tests.
pub fn move_pulse_speed(walk: f32, remaining_ms: f32) -> f32 {
    if walk <= 0.0 || remaining_ms <= 0.0 {
        return 0.0;
    }
    let t = (remaining_ms / MOVE_PULSE_MS).clamp(0.0, 1.0);
    walk * t
}

/// Coalesce one-shot movement commands into the remaining pulse duration.
///
/// Repeated commands while already moving extend the pulse instead of stacking
/// speed, and a higher `walk` from a gravity kit never shortens a live pulse.
pub fn pulse_remaining(remaining_ms: f32, _wired_walk: f32) -> f32 {
    if !remaining_ms.is_finite() {
        return MOVE_PULSE_MS;
    }
    remaining_ms.max(MOVE_PULSE_MS)
}
pub const LOOK_PITCH_LIMIT: f32 = std::f32::consts::FRAC_PI_2 - 0.02;

/// Integrate mouse delta into yaw/pitch. `dx` right and `dy` down are screen-space.
pub fn apply_mouse_look(yaw: f32, pitch: f32, dx: f32, dy: f32, sensitivity: f32) -> (f32, f32) {
    let yaw = yaw - dx * sensitivity;
    let pitch = (pitch - dy * sensitivity).clamp(-LOOK_PITCH_LIMIT, LOOK_PITCH_LIMIT);
    (yaw, pitch)
}

fn inventory_remove_one(items: &mut [String], counts: &mut [u32], item: &str) -> bool {
    if item.is_empty() || items.len() != counts.len() {
        return false;
    }
    for i in 0..items.len() {
        if items[i] == item && counts[i] > 0 {
            counts[i] -= 1;
            if counts[i] == 0 {
                items[i].clear();
            }
            return true;
        }
    }
    false
}

/// Spend one `a` and one `b` (two of the same if `a == b`) and add `result`.
pub fn inventory_craft_pair(
    items: &mut [String],
    counts: &mut [u32],
    a: &str,
    b: &str,
    result: &str,
) -> bool {
    if items.len() != counts.len() || result.is_empty() || a.is_empty() || b.is_empty() {
        return false;
    }
    let mut next_items = items.to_vec();
    let mut next_counts = counts.to_vec();
    if !inventory_remove_one(&mut next_items, &mut next_counts, a) {
        return false;
    }
    if !inventory_remove_one(&mut next_items, &mut next_counts, b) {
        return false;
    }
    if !inventory_add(&mut next_items, &mut next_counts, result) {
        return false;
    }
    items.clone_from_slice(&next_items);
    counts.copy_from_slice(&next_counts);
    true
}

/// Item currently selected on the hotbar, if the slot is occupied.
pub fn inventory_selected<'a>(
    items: &'a [String],
    counts: &[u32],
    selected: usize,
) -> Option<&'a str> {
    if selected >= items.len() || items.len() != counts.len() {
        return None;
    }
    if !items[selected].is_empty() && counts[selected] > 0 {
        Some(items[selected].as_str())
    } else {
        None
    }
}

/// Wallet / score integer owned by the mod; engine only clamps to a safe range.
pub fn clamp_wallet(value: i32) -> i32 {
    value.clamp(0, 1_000_000)
}

/// A contract offer is live when the mod returns a non-empty kind name.
pub fn contract_is_offered(kind: &str) -> bool {
    !kind.is_empty()
}

// ─── Tests ────────────────────────────────────────────────────────────────────

#[cfg(test)]
mod tests {
    use super::*;

    // ── Movement impulses ─────────────────────────────────────────────────────

    #[test]
    fn move_pulse_speed_is_bounded_by_walk() {
        assert_eq!(move_pulse_speed(10.0, 0.0), 0.0);
        assert_eq!(move_pulse_speed(0.0, MOVE_PULSE_MS), 0.0);
        assert_eq!(move_pulse_speed(10.0, MOVE_PULSE_MS), 10.0);
        assert!((move_pulse_speed(10.0, MOVE_PULSE_MS / 2.0) - 5.0).abs() < 1e-6);
        // A stale pulse never exceeds walk, and extra ms never adds speed.
        assert_eq!(move_pulse_speed(10.0, MOVE_PULSE_MS * 4.0), 10.0);
    }

    #[test]
    fn pulse_remaining_coalesces_repeats() {
        assert_eq!(pulse_remaining(0.0, 0.0), MOVE_PULSE_MS);
        // Repeat while moving extends the pulse; it does not stack speed.
        assert_eq!(pulse_remaining(80.0, 0.0), MOVE_PULSE_MS);
        // A slower kit walk never cuts a live pulse short.
        assert_eq!(pulse_remaining(500.0, 0.0), 500.0);
        // Every pulse is at least MOVE_PULSE_MS, even for a faster kit.
        assert_eq!(pulse_remaining(100.0, 250.0), MOVE_PULSE_MS);
    }

    // ── TrustLedger ───────────────────────────────────────────────────────────

    #[test]
    fn trust_starts_at_full() {
        let ledger = TrustLedger::default();
        assert!(ledger.is_trusted(42));
        assert!((ledger.score(42) - 1.0).abs() < 1e-6);
    }

    #[test]
    fn penalize_reduces_score() {
        let mut ledger = TrustLedger::default();
        ledger.penalize(1, 0.3);
        assert!((ledger.score(1) - 0.7).abs() < 1e-5, "expected 0.7, got {}", ledger.score(1));
    }

    #[test]
    fn penalize_accumulates_across_calls() {
        let mut ledger = TrustLedger::default();
        ledger.penalize(2, 0.4);
        ledger.penalize(2, 0.4);
        // 1.0 - 0.4 - 0.4 = 0.2
        assert!((ledger.score(2) - 0.2).abs() < 1e-5);
    }

    #[test]
    fn penalize_below_zero_marks_untrusted() {
        let mut ledger = TrustLedger::default();
        ledger.penalize(3, 0.6);
        ledger.penalize(3, 0.6); // 1.0 - 1.2 = -0.2
        assert!(!ledger.is_trusted(3));
    }

    #[test]
    fn full_penalty_leaves_score_at_zero_still_trusted() {
        let mut ledger = TrustLedger::default();
        ledger.penalize(4, 1.0);
        assert!((ledger.score(4) - 0.0).abs() < 1e-6);
        assert!(ledger.is_trusted(4)); // exactly 0.0 is still on the boundary
    }

    #[test]
    fn unknown_peer_is_trusted_by_default() {
        let ledger = TrustLedger::default();
        assert!(ledger.is_trusted(9999));
        assert!((ledger.score(9999) - 1.0).abs() < 1e-6);
    }

    #[test]
    fn multiple_peers_are_independent() {
        let mut ledger = TrustLedger::default();
        ledger.penalize(10, 0.5);
        // peer 11 should be unaffected
        assert!((ledger.score(10) - 0.5).abs() < 1e-5);
        assert!((ledger.score(11) - 1.0).abs() < 1e-6);
    }

    // ── is_action_physically_possible ────────────────────────────────────────

    #[test]
    fn action_at_same_position_is_possible() {
        assert!(is_action_physically_possible(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 10.0));
    }

    #[test]
    fn action_just_within_range_is_possible() {
        assert!(is_action_physically_possible(0.0, 0.0, 0.0, 9.9, 0.0, 0.0, 10.0));
    }

    #[test]
    fn action_exactly_at_range_boundary_is_possible() {
        assert!(is_action_physically_possible(0.0, 0.0, 0.0, 10.0, 0.0, 0.0, 10.0));
    }

    #[test]
    fn action_beyond_range_is_impossible() {
        assert!(!is_action_physically_possible(0.0, 0.0, 0.0, 10.1, 0.0, 0.0, 10.0));
    }

    #[test]
    fn action_negative_direction_is_symmetric() {
        assert!(is_action_physically_possible(0.0, 0.0, 0.0, -9.9, 0.0, 0.0, 10.0));
        assert!(!is_action_physically_possible(0.0, 0.0, 0.0, -10.1, 0.0, 0.0, 10.0));
    }

    #[test]
    fn action_diagonal_within_range() {
        // sqrt(3^2+3^2+3^2) = sqrt(27) ≈ 5.196 < 10
        assert!(is_action_physically_possible(0.0, 0.0, 0.0, 3.0, 3.0, 3.0, 10.0));
    }

    #[test]
    fn action_diagonal_outside_range() {
        // sqrt(7^2+7^2+7^2) = sqrt(147) ≈ 12.12 > 10
        assert!(!is_action_physically_possible(0.0, 0.0, 0.0, 7.0, 7.0, 7.0, 10.0));
    }

    #[test]
    fn anticheat_invariant_no_axis_exceeds_range_when_possible() {
        // CRITICAL PROPERTY: if action is physically possible, no individual axis
        // can exceed the max range. Violating this would allow fraudulent packets.
        let cases: &[(f32, f32, f32, f32, f32, f32, f32)] = &[
            (0.0, 0.0, 0.0, 5.0, 0.0, 0.0, 10.0),
            (100.0, 50.0, 200.0, 107.0, 50.0, 200.0, 10.0),
            (-5.0, 0.0, 0.0, 5.0, 0.0, 0.0, 10.1),
            (0.0, 0.0, 0.0, 3.0, 3.0, 3.0, 10.0),
        ];
        for &(px, py, pz, tx, ty, tz, range) in cases {
            if is_action_physically_possible(px, py, pz, tx, ty, tz, range) {
                assert!((px - tx).abs() <= range);
                assert!((py - ty).abs() <= range);
                assert!((pz - tz).abs() <= range);
            }
        }
    }

    // ── Economy pack/unpack ───────────────────────────────────────────────────

    #[test]
    fn pack_unpack_roundtrip() {
        let packed = pack_economy_params(5, 8);
        let (s, d) = unpack_economy_params(packed);
        assert_eq!(s, 5);
        assert_eq!(d, 8);
    }

    #[test]
    fn pack_unpack_zero() {
        let (s, d) = unpack_economy_params(pack_economy_params(0, 0));
        assert_eq!(s, 0);
        assert_eq!(d, 0);
    }

    #[test]
    fn pack_unpack_max_16bit() {
        let (s, d) = unpack_economy_params(pack_economy_params(0xFFFF, 0xFFFF));
        assert_eq!(s, 0xFFFF);
        assert_eq!(d, 0xFFFF);
    }

    #[test]
    fn pack_unpack_known_value() {
        // (5 << 16) | 8 = 327688 — this is what urban_chaos WASM returns
        let packed = (5 << 16) | 8;
        let (s, d) = unpack_economy_params(packed);
        assert_eq!(s, 5);
        assert_eq!(d, 8);
    }

    // ── clamp_mod_state ───────────────────────────────────────────────────────

    #[test]
    fn clamp_mod_state_within_range() {
        assert_eq!(clamp_mod_state(3, 0, 5), 3);
    }

    #[test]
    fn clamp_mod_state_at_min_boundary() {
        assert_eq!(clamp_mod_state(0, 0, 5), 0);
    }

    #[test]
    fn clamp_mod_state_at_max_boundary() {
        assert_eq!(clamp_mod_state(5, 0, 5), 5);
    }

    #[test]
    fn clamp_mod_state_above_max() {
        assert_eq!(clamp_mod_state(99, 0, 5), 5);
    }

    #[test]
    fn clamp_mod_state_below_min() {
        assert_eq!(clamp_mod_state(-10, 0, 5), 0);
    }

    #[test]
    fn clamp_mod_state_wasm_wantedlevel_overflow() {
        // A WASM mod returning 6 for a 0-5 wanted level must be clamped.
        assert_eq!(clamp_mod_state(6, 0, 5), 5, "WASM overflow must be clamped");
        assert_eq!(clamp_mod_state(i32::MAX, 0, 5), 5);
        assert_eq!(clamp_mod_state(i32::MIN, 0, 5), 0);
    }

    #[test]
    fn wanted_idle_restarts_on_a_fresh_crime() {
        // 7.9 s of quiet must not count towards the crime that just happened.
        let (elapsed, fire) = advance_wanted_idle(7.9, 0.1, 3, 2);
        assert!(!fire, "a fresh crime must not decay immediately");
        assert_eq!(elapsed, 0.1);
    }

    #[test]
    fn wanted_idle_decays_after_eight_quiet_seconds() {
        let mut window = (0.0, false);
        for _ in 0..7 {
            window = advance_wanted_idle(window.0, 1.0, 2, 2);
            assert!(!window.1, "decay must wait for the full interval");
        }
        window = advance_wanted_idle(window.0, 1.0, 2, 2);
        assert!(window.1, "eight quiet seconds must ask the mod to tick");
    }

    #[test]
    fn wanted_idle_never_accumulates_while_clear() {
        let (elapsed, fire) = advance_wanted_idle(9.0, 0.5, 0, 0);
        assert!(!fire, "a clear player must not carry a full window");
        assert_eq!(elapsed, 0.5);
    }

    // ── voxel_has_support / fracture_offsets ──────────────────────────────────

    #[test]
    fn bedrock_is_always_supported() {
        assert!(voxel_has_support(-1, false));
        assert!(voxel_has_support(-100, false));
    }

    #[test]
    fn surface_unsupported_without_solid_below() {
        assert!(!voxel_has_support(0, false));
        assert!(!voxel_has_support(12, false));
    }

    #[test]
    fn surface_supported_with_solid_below() {
        assert!(voxel_has_support(0, true));
        assert!(voxel_has_support(12, true));
    }

    #[test]
    fn fracture_offsets_excludes_origin() {
        let offsets = fracture_offsets(1);
        assert!(!offsets.contains(&(0, 0, 0)));
        assert_eq!(offsets.len(), 26); // 3^3 - 1
    }

    #[test]
    fn fracture_offsets_zero_spread_is_empty() {
        assert!(fracture_offsets(0).is_empty());
        assert!(fracture_offsets(-3).is_empty());
    }

    #[test]
    fn chebyshev_distance_matches_spread_membership() {
        for &(a, b, c) in &[(1, 0, 0), (2, 2, 2), (0, -4, 1)] {
            let d = chebyshev_distance(0, 0, 0, a, b, c);
            let inside = fracture_offsets(d).contains(&(a, b, c));
            assert!(inside, "offset ({a},{b},{c}) must be in spread {d}");
        }
    }

    #[test]
    fn clamp_voxel_type_bounds() {
        assert_eq!(clamp_voxel_type(-1), 0);
        assert_eq!(clamp_voxel_type(3), 3);
        assert_eq!(clamp_voxel_type(300), 255);
    }

    #[test]
    fn name_catalog_maps_english_ids() {
        let catalog = parse_name_catalog("air, concrete, glass,");
        assert_eq!(catalog, ["air", "concrete", "glass"]);
        assert_eq!(catalog_name(&catalog, 1), Some("concrete"));
        assert_eq!(catalog_index(&catalog, "glass"), Some(2));
        assert_eq!(catalog_index(&catalog, "rail"), None);
        assert!(parse_name_catalog("  ").is_empty());
        let merged = merge_name_catalogs(&[
            parse_name_catalog("air,concrete,asphalt"),
            parse_name_catalog("air,concrete,glass"),
        ]);
        assert_eq!(merged, ["air", "concrete", "asphalt", "glass"]);
        overlay_clear();
        overlay_set(1, 2, 3, VoxelOverlay::Air);
        overlay_set(4, 5, 6, VoxelOverlay::Solid("glass".into()));
        assert_eq!(overlay_name(1, 2, 3).as_deref(), Some("air"));
        assert_eq!(overlay_name(4, 5, 6).as_deref(), Some("glass"));
        assert_eq!(overlay_name(0, 0, 0), None);
        overlay_clear();
        assert_eq!(overlay_name(1, 2, 3), None);
    }

    #[test]
    fn voxel_write_queue_drops_oldest() {
        overlay_clear();
        for i in 0..=VOXEL_WRITE_CAP {
            queue_voxel_write(i as i32, 0, 0, "glass");
        }
        let writes = take_voxel_writes();
        assert_eq!(writes.len(), VOXEL_WRITE_CAP + 1);
        assert!(writes.iter().any(|write| write.x == 0));
        assert!(writes.iter().any(|write| write.x == VOXEL_WRITE_CAP as i32));
        overlay_clear();
        assert!(take_voxel_writes().is_empty());
    }

    #[test]
    fn overlay_clear_drops_pending_voxel_writes() {
        overlay_clear();
        queue_voxel_write(3, 1, 4, "glass");
        overlay_clear();
        assert_eq!(overlay_name(3, 1, 4), None);
        assert!(take_voxel_writes().is_empty());
    }

    // ── is_connected_to_ground ────────────────────────────────────────────────

    #[test]
    fn bedrock_cell_is_grounded() {
        assert!(is_connected_to_ground((0, -1, 0), 4, |_, _, _| false));
    }

    #[test]
    fn air_is_not_grounded() {
        assert!(!is_connected_to_ground((0, 3, 0), 8, |_, _, _| false));
    }

    #[test]
    fn column_standing_on_bedrock_is_grounded() {
        let solid = |x: i32, y: i32, z: i32| x == 0 && z == 0 && (0..=3).contains(&y);
        assert!(is_connected_to_ground((0, 3, 0), 8, solid));
    }

    #[test]
    fn floating_block_is_not_grounded() {
        let solid = |x: i32, y: i32, z: i32| x == 0 && z == 0 && (2..=4).contains(&y);
        assert!(!is_connected_to_ground((0, 3, 0), 8, solid));
    }

    #[test]
    fn cantilever_connected_sideways_stays_up() {
        // A 1-wide arm at y=1 attached to a pillar on bedrock at x=0.
        let solid = |x: i32, y: i32, z: i32| {
            z == 0 && ((x == 0 && (0..=2).contains(&y)) || (x == 1 && y == 1) || (x == 2 && y == 1))
        };
        assert!(is_connected_to_ground((2, 1, 0), 8, solid));
    }

    #[test]
    fn hop_limit_prevents_infinite_search() {
        let solid = |_x: i32, y: i32, _z: i32| y >= 0;
        assert!(!is_connected_to_ground((0, 5, 0), 2, solid));
    }

    #[test]
    fn action_fingerprint_is_stable_and_sensitive() {
        let a = action_fingerprint("break", 4, 5, 6, "");
        let b = action_fingerprint("break", 4, 5, 6, "");
        let c = action_fingerprint("break", 4, 5, 7, "");
        assert_eq!(a, b);
        assert_ne!(a, c);
        assert_ne!(
            action_fingerprint("place", 4, 5, 6, "concrete"),
            action_fingerprint("place", 4, 5, 6, "glass")
        );
    }

    #[test]
    fn matching_fingerprint_is_accepted() {
        let fp = action_fingerprint("complete_contract", 10, 0, 0, "400");
        assert!(verify_action_signature("complete_contract", 10, 0, 0, "400", fp));
    }

    #[test]
    fn tampered_fingerprint_is_rejected() {
        let fp = action_fingerprint("break", 2, 3, 4, "");
        assert!(!verify_action_signature("break", 2, 3, 4, "", fp.wrapping_add(1)));
        assert!(!verify_action_signature("break", 2, 3, 5, "", fp));
    }

    #[test]
    fn wallet_clamp_rejects_overflow_and_debt() {
        assert_eq!(clamp_wallet(250), 250);
        assert_eq!(clamp_wallet(-80), 0);
        assert_eq!(clamp_wallet(i32::MAX), 1_000_000);
    }

    #[test]
    fn contract_kind_empty_is_not_an_offer() {
        assert!(!contract_is_offered(""));
        assert!(contract_is_offered("smash-and-grab"));
        assert!(contract_is_offered("armored-truck"));
    }

    fn empty_bag() -> ([String; INVENTORY_SLOTS], [u32; INVENTORY_SLOTS]) {
        (std::array::from_fn(|_| String::new()), [0u32; INVENTORY_SLOTS])
    }

    #[test]
    fn inventory_stacks_then_opens_a_new_slot() {
        let (mut items, mut counts) = empty_bag();
        assert!(inventory_add(&mut items, &mut counts, "glass"));
        assert!(inventory_add(&mut items, &mut counts, "glass"));
        assert_eq!((items[0].as_str(), counts[0]), ("glass", 2));
        assert!(inventory_add(&mut items, &mut counts, "concrete"));
        assert_eq!((items[1].as_str(), counts[1]), ("concrete", 1));
        assert_eq!(inventory_take(&mut items, &mut counts, 0).as_deref(), Some("glass"));
        assert_eq!(counts[0], 1);
        assert_eq!(inventory_take(&mut items, &mut counts, 0).as_deref(), Some("glass"));
        assert!(items[0].is_empty());
        assert_eq!(inventory_take(&mut items, &mut counts, 0), None);
    }

    #[test]
    fn hotbar_index_stays_in_range() {
        assert_eq!(clamp_hotbar_index(-2), 0);
        assert_eq!(clamp_hotbar_index(3), 3);
        assert_eq!(clamp_hotbar_index(99), HOTBAR_SLOTS - 1);
        let mut items: [String; INVENTORY_SLOTS] = std::array::from_fn(|_| String::new());
        items[0] = "glass".into();
        let mut counts = [0u32; INVENTORY_SLOTS];
        counts[0] = 2;
        assert_eq!(inventory_selected(&items, &counts, 0), Some("glass"));
        assert_eq!(inventory_selected(&items, &counts, 1), None);
    }

    #[test]
    fn drag_pick_place_swap_and_merge() {
        let (mut items, mut counts) = empty_bag();
        items[0] = "glass".into();
        counts[0] = 3;
        items[1] = "concrete".into();
        counts[1] = 1;
        assert!(inventory_swap_slots(&mut items, &mut counts, 0, 1));
        assert_eq!((items[0].as_str(), counts[0]), ("concrete", 1));
        assert_eq!((items[1].as_str(), counts[1]), ("glass", 3));
        let (picked, n) = inventory_pick_stack(&mut items, &mut counts, 1).unwrap();
        assert_eq!((picked.as_str(), n), ("glass", 3));
        assert!(items[1].is_empty());
        let (left_item, left_n) =
            inventory_place_stack(&mut items, &mut counts, 0, &picked, n);
        assert_eq!((left_item.as_str(), left_n), ("concrete", 1));
        assert_eq!((items[0].as_str(), counts[0]), ("glass", 3));
        let (merged, m) =
            inventory_place_stack(&mut items, &mut counts, 0, "glass", 2);
        assert!(merged.is_empty() && m == 0);
        assert_eq!(counts[0], 5);
        let left = inventory_insert_stack(&mut items, &mut counts, "brick", 4);
        assert_eq!(left, 0);
        assert_eq!((items[1].as_str(), counts[1]), ("brick", 4));
    }

    #[test]
    fn container_kit_requires_kind_and_slots() {
        use crate::kit::Node;
        assert_eq!(
            parse_container_kit_node(&Node::Empty),
            ContainerKit::default()
        );
        let node = Node::Dict(vec![
            ("kind".into(), Node::Text("chest".into())),
            ("slots".into(), Node::Int(27)),
        ]);
        assert_eq!(
            parse_container_kit_node(&node),
            ContainerKit {
                kind: "chest".into(),
                slots: 27,
            }
        );
    }

    #[test]
    fn mouse_look_yaws_left_and_clamps_pitch() {
        let (yaw, _pitch) = apply_mouse_look(0.0, 0.0, 10.0, 0.0, 0.01);
        assert!(yaw < 0.0, "mouse right turns clockwise / look left in YXZ");
        let (_, up) = apply_mouse_look(0.0, 0.0, 0.0, -4000.0, 0.01);
        assert!((up - LOOK_PITCH_LIMIT).abs() < 1e-5);
        let (_, down) = apply_mouse_look(0.0, 0.0, 0.0, 4000.0, 0.01);
        assert!((down + LOOK_PITCH_LIMIT).abs() < 1e-5);
    }

    #[test]
    fn craft_spends_two_and_gives_the_product() {
        let (mut items, mut counts) = empty_bag();
        items[0] = "concrete".into();
        counts[0] = 2;
        assert!(inventory_craft_pair(
            &mut items,
            &mut counts,
            "concrete",
            "concrete",
            "sidewalk"
        ));
        assert_eq!((items[0].as_str(), counts[0]), ("sidewalk", 1));
        assert!(!inventory_craft_pair(
            &mut items,
            &mut counts,
            "concrete",
            "concrete",
            "sidewalk"
        ));
        items[0] = "concrete".into();
        counts[0] = 1;
        items[1] = "glass".into();
        counts[1] = 1;
        assert!(inventory_craft_pair(
            &mut items,
            &mut counts,
            "concrete",
            "glass",
            "glass"
        ));
        assert_eq!(inventory_selected(&items, &counts, 0), Some("glass"));
        assert_eq!(counts.iter().sum::<u32>(), 1);
    }

    #[test]
    fn p2p_flag_is_opt_in() {
        assert_eq!(parse_p2p_url(&["hanga".into()]), None);
        assert_eq!(
            parse_p2p_url(&["hanga".into(), "--p2p".into()]),
            Some(DEFAULT_P2P_URL.into())
        );
        assert_eq!(
            parse_p2p_url(&["hanga".into(), "--p2p".into(), "ws://host/room".into()]),
            Some("ws://host/room".into())
        );
        assert!(!should_skip_menu(&["hanga".into()]));
        assert!(should_skip_menu(&["hanga".into(), "--play".into()]));
        assert!(should_skip_menu(&["hanga".into(), "--p2p".into()]));
        assert!(should_skip_menu(&["hanga".into(), "--headless".into()]));
    }

    #[test]
    fn p2p_room_cycles_presets_then_off() {
        assert_eq!(p2p_room_name(DEFAULT_P2P_URL), "hanga_room");
        assert_eq!(p2p_room_name("ws://host:3536/hanga_heist"), "hanga_heist");
        assert_eq!(cycle_p2p_url(None).as_deref(), Some(DEFAULT_P2P_URL));
        assert_eq!(
            cycle_p2p_url(Some(DEFAULT_P2P_URL)).as_deref(),
            Some("ws://localhost:3536/hanga_heist")
        );
        assert_eq!(
            cycle_p2p_url(Some("ws://localhost:3536/hanga_heist")).as_deref(),
            Some("ws://localhost:3536/hanga_test")
        );
        assert_eq!(cycle_p2p_url(Some("ws://localhost:3536/hanga_test")), None);
        assert_eq!(cycle_p2p_url(Some("ws://other.example/custom")), None);
    }

    #[test]
    fn mod_spec_defaults_to_urban_chaos() {
        assert_eq!(parse_mod_spec(&["hanga".into()]), DEFAULT_MOD);
        assert_eq!(
            parse_mod_spec(&["hanga".into(), "--mod".into(), "testbed".into()]),
            "testbed"
        );
    }

    #[test]
    fn default_mod_matches_default_game() {
        assert_eq!(DEFAULT_MOD, crate::game::DEFAULT_GAME);
    }

    #[test]
    fn wasm_path_prefers_env_mods_then_explicit_file() {
        use std::fs;

        let root = std::env::temp_dir().join(format!("hanga-wasm-{}", std::process::id()));
        let mods = root.join("installed");
        let cwd = root.join("cwd");
        fs::create_dir_all(&mods).unwrap();
        fs::create_dir_all(&cwd).unwrap();
        let installed = mods.join("urban_chaos.wasm");
        fs::write(&installed, b"\0asm").unwrap();
        let found = resolve_wasm_path("urban_chaos", &cwd, None, Some(&mods));
        assert_eq!(found, installed);

        let explicit = cwd.join("custom.wasm");
        fs::write(&explicit, b"\0asm").unwrap();
        let by_file = resolve_wasm_path(explicit.to_str().unwrap(), &cwd, None, Some(&mods));
        assert_eq!(by_file, explicit);

        let missing = resolve_wasm_path("testbed", &cwd, None, Some(&mods));
        assert_eq!(missing, mods.join("testbed.wasm"));
        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn wasm_path_cwd_wins_for_scratch_authoring() {
        use std::fs;
        let root = std::env::temp_dir().join(format!("hanga-wasm-cwd-{}", std::process::id()));
        let mods = root.join("installed");
        let cwd = root.join("cwd");
        fs::create_dir_all(&mods).unwrap();
        fs::create_dir_all(&cwd).unwrap();
        // Same name installed and in the cwd: the scratch build should win.
        fs::write(mods.join("demo.wasm"), b"\0asm-installed").unwrap();
        fs::write(cwd.join("demo.wasm"), b"\0asm-local").unwrap();
        let found = resolve_wasm_path("demo", &cwd, None, Some(&mods));
        assert_eq!(found, cwd.join("demo.wasm"));
        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn kani_replay_fingerprint_and_wallet() {
        for kind in 0u8..4 {
            let kind_name = match kind {
                0 => "break",
                1 => "place",
                2 => "explode",
                _ => "craft",
            };
            for extra in 0u8..3 {
                let extra_name = match extra {
                    0 => "",
                    1 => "concrete",
                    _ => "glass",
                };
                for (x, y, z) in [(0, 0, 0), (i32::MAX, -3, 9), (i32::MIN, 4, -1)] {
                    let fp = action_fingerprint(kind_name, x, y, z, extra_name);
                    assert!(verify_action_signature(kind_name, x, y, z, extra_name, fp));
                    assert!(!verify_action_signature(kind_name, x, y, z, extra_name, fp ^ 1));
                }
            }
        }
        for value in [i32::MIN, -1, 0, 1, 1_000_000, 1_000_001, i32::MAX] {
            let clamped = clamp_wallet(value);
            assert!((0..=1_000_000).contains(&clamped));
        }
        for stiff in [0, 50, 100] {
            let soft = soft_body::SoftBody::from_parts(
                &[vehicle::VehiclePartSpec {
                    name: "hull".into(),
                    size: [1.0, 1.0, 1.0],
                    offset: [0.0, 0.0, 0.0],
                    rgb: [1.0, 0.0, 0.0],
                }],
                &[],
                stiff,
            );
            assert!(!soft.nodes.is_empty());
            assert!(soft.nodes.iter().all(|n| n.mass > 0.0));
        }
    }

    #[test]
    fn kani_replay_pulse_and_clamps() {
        for rem in [0.0, 50.0, 240.0, 500.0, 1000.0] {
            for walk in [0.0, 10.0, 100.0, 300.0] {
                let next = pulse_remaining(rem, walk);
                assert!(next >= MOVE_PULSE_MS);
                assert!(next >= rem);
            }
        }
        for idx in [-10, 0, 1, 7, 8, 9, 100, i32::MAX] {
            let clamped = clamp_hotbar_index(idx);
            assert!(clamped < HOTBAR_SLOTS);
        }
        for (v, min, max) in [(-10, 0, 5), (0, 0, 5), (3, 0, 5), (5, 0, 5), (10, 0, 5)] {
            let clamped = clamp_mod_state(v, min, max);
            assert!(clamped >= min && clamped <= max);
        }
    }

    #[test]
    fn find_floating_component_excludes_air_shell() {
        let island = find_floating_component((5, 5, 5), 100, |x, y, z| {
            (x, y, z) == (5, 5, 5) || (x, y, z) == (5, 6, 5)
        })
        .expect("floating 2-block island should be detected");
        assert_eq!(island.len(), 2);
        assert!(island.contains(&(5, 5, 5)));
        assert!(island.contains(&(5, 6, 5)));
    }

    #[test]
    fn inventory_place_stack_preserves_excess_over_999() {
        let mut items = vec![String::new(); 2];
        let mut counts = vec![0u32; 2];
        let left = inventory_place_stack(&mut items, &mut counts, 0, "brick", 1200);
        assert_eq!(items[0], "brick");
        assert_eq!(counts[0], 999);
        assert_eq!(left, ("brick".to_string(), 201));
    }
}

#[cfg(kani)]
mod kani_verification {
    use super::*;

    #[kani::proof]
    fn verify_signature_roundtrip() {
        let kind: u8 = kani::any();
        let x: i32 = kani::any();
        let y: i32 = kani::any();
        let z: i32 = kani::any();
        let extra: u8 = kani::any();
        let kind_name = match kind % 4 {
            0 => "break",
            1 => "place",
            2 => "explode",
            _ => "craft",
        };
        let extra_name = match extra % 3 {
            0 => "",
            1 => "concrete",
            _ => "glass",
        };
        let fp = action_fingerprint(kind_name, x, y, z, extra_name);
        kani::assert(
            verify_action_signature(kind_name, x, y, z, extra_name, fp),
            "fingerprint must verify against its own payload",
        );
        
        let bad_fp = action_fingerprint(kind_name, x.wrapping_add(1), y, z, extra_name);
        kani::assert(
            fp != bad_fp,
            "fingerprint must change if coordinates are different",
        );
        kani::assert(
            !verify_action_signature(kind_name, x.wrapping_add(1), y, z, extra_name, fp),
            "modified packet must fail signature verification",
        );
        
        let different_extra = if extra_name == "" { "concrete" } else { "" };
        let extra_fp = action_fingerprint(kind_name, x, y, z, different_extra);
        kani::assert(
            fp != extra_fp,
            "fingerprint must change if extra string is different",
        );
        kani::assert(
            !verify_action_signature(kind_name, x, y, z, different_extra, fp),
            "modified packet with different extra data must fail signature verification",
        );
    }

    #[kani::proof]
    fn verify_wallet_clamp_is_non_negative() {
        let value: i32 = kani::any();
        let clamped = clamp_wallet(value);
        kani::assert(clamped >= 0 && clamped <= 1_000_000, "wallet clamp bounds");
    }

    #[kani::proof]
    fn verify_economy_params_roundtrip() {
        let supply: i16 = kani::any();
        let demand: i16 = kani::any();
        
        let supply_i32 = supply as i32;
        let demand_i32 = demand as i32;
        
        let packed = pack_economy_params(supply_i32, demand_i32);
        let (unpacked_supply, unpacked_demand) = unpack_economy_params(packed);
        
        // Because of the bitwise masking, we need to compare the lowest 16 bits,
        // or compare as u16 to handle negative numbers being sign extended differently
        // if we aren't careful, but pack/unpack masks with 0xFFFF.
        kani::assert(
            unpacked_supply == (supply_i32 & 0xFFFF),
            "supply roundtrip must match lower 16 bits",
        );
        kani::assert(
            unpacked_demand == (demand_i32 & 0xFFFF),
            "demand roundtrip must match lower 16 bits",
        );
    }

    #[kani::proof]
    fn verify_chebyshev_distance_properties() {
        let ax: i32 = kani::any();
        let ay: i32 = kani::any();
        let az: i32 = kani::any();
        let bx: i32 = kani::any();
        let by: i32 = kani::any();
        let bz: i32 = kani::any();

        // Constrain to prevent overflow when subtracting
        kani::assume(ax >= -1_000_000 && ax <= 1_000_000);
        kani::assume(ay >= -1_000_000 && ay <= 1_000_000);
        kani::assume(az >= -1_000_000 && az <= 1_000_000);
        kani::assume(bx >= -1_000_000 && bx <= 1_000_000);
        kani::assume(by >= -1_000_000 && by <= 1_000_000);
        kani::assume(bz >= -1_000_000 && bz <= 1_000_000);

        let dist_ab = chebyshev_distance(ax, ay, az, bx, by, bz);
        let dist_ba = chebyshev_distance(bx, by, bz, ax, ay, az);

        // Symmetry
        kani::assert(dist_ab == dist_ba, "distance must be symmetric");
        // Non-negativity
        kani::assert(dist_ab >= 0, "distance must be non-negative");

        // Identity of indiscernibles
        if ax == bx && ay == by && az == bz {
            kani::assert(dist_ab == 0, "distance to self must be 0");
        } else {
            kani::assert(dist_ab > 0, "distance to other must be positive");
        }
    }

    #[kani::proof]
    fn verify_voxel_has_support() {
        let y: i32 = kani::any();
        let below_is_solid: bool = kani::any();
        
        let has_support = voxel_has_support(y, below_is_solid);
        
        // Formally verify the logic conditions
        if y < 0 {
            kani::assert(has_support, "voxels below ground always have support");
        }
        
        if y >= 0 && !below_is_solid {
            kani::assert(!has_support, "voxels above ground without solid below lack support");
        }
        
        if below_is_solid {
            kani::assert(has_support, "voxels with solid below always have support");
        }
    }

    #[kani::proof]
    fn verify_clamp_voxel_type() {
        let voxel_type: i32 = kani::any();
        let clamped = clamp_voxel_type(voxel_type);
        
        // Assert the returned u8 is correctly bounded by the clamp rules
        if voxel_type < 0 {
            kani::assert(clamped == 0, "negative types clamp to 0");
        } else if voxel_type > 255 {
            kani::assert(clamped == 255, "types above 255 clamp to 255");
        } else {
            kani::assert(clamped == voxel_type as u8, "valid types remain unchanged");
        }
    }

    #[kani::proof]
    fn verify_pulse_remaining_bounds() {
        let remaining: f32 = kani::any();
        let wired_walk: f32 = kani::any();
        kani::assume(remaining.is_finite() && remaining >= 0.0 && remaining < 1e6);
        kani::assume(wired_walk.is_finite() && wired_walk >= 0.0 && wired_walk < 1e6);
        let next = pulse_remaining(remaining, wired_walk);
        kani::assert(next >= MOVE_PULSE_MS, "pulse_remaining is at least MOVE_PULSE_MS");
        kani::assert(next >= remaining, "pulse_remaining never cuts a live pulse short");
    }

    #[kani::proof]
    fn verify_clamp_hotbar_index_bounds() {
        let index: i32 = kani::any();
        let clamped = clamp_hotbar_index(index);
        kani::assert(clamped < HOTBAR_SLOTS, "clamped hotbar index must be valid slot");
    }

    #[kani::proof]
    fn verify_clamp_mod_state_bounds() {
        let value: i32 = kani::any();
        let min: i32 = kani::any();
        let max: i32 = kani::any();
        kani::assume(min <= max);
        let clamped = clamp_mod_state(value, min, max);
        kani::assert(clamped >= min && clamped <= max, "mod state stays within bounds");
    }
}

#[cfg(kani)]
mod anti_cheat_verification {
    use super::*;

    #[kani::proof]
    fn verify_trust_score_penalization() {
        let mut ledger = TrustLedger::default();
        let peer: u64 = kani::any();
        let penalty: f32 = kani::any();
        
        kani::assume(penalty >= 0.0 && penalty <= 1.0);
        
        ledger.penalize(peer, penalty);
        
        let score = ledger.score(peer);
        kani::assert((score - (1.0 - penalty)).abs() < 1e-5, "score correctly reflects penalty");
        
        if penalty <= 1.0 {
            kani::assert(ledger.is_trusted(peer), "peer is trusted until score drops below 0");
        }
    }

    #[kani::proof]
    fn verify_action_physically_possible() {
        let px: f32 = kani::any();
        let py: f32 = kani::any();
        let pz: f32 = kani::any();
        let tx: f32 = kani::any();
        let ty: f32 = kani::any();
        let tz: f32 = kani::any();
        let max_dist: f32 = kani::any();
        
        kani::assume(px.is_finite() && py.is_finite() && pz.is_finite());
        kani::assume(tx.is_finite() && ty.is_finite() && tz.is_finite());
        kani::assume(max_dist.is_finite() && max_dist >= 0.0);
        
        // Prevent huge float precision loss or overflow
        kani::assume(px.abs() < 1000.0 && py.abs() < 1000.0 && pz.abs() < 1000.0);
        kani::assume(tx.abs() < 1000.0 && ty.abs() < 1000.0 && tz.abs() < 1000.0);
        kani::assume(max_dist < 1000.0);
        
        let possible = is_action_physically_possible(px, py, pz, tx, ty, tz, max_dist);
        
        if px == tx && py == ty && pz == tz {
            kani::assert(possible, "same point is always possible");
        }
        
        let dx = px - tx;
        let dy = py - ty;
        let dz = pz - tz;
        let dist_sq = dx * dx + dy * dy + dz * dz;
        if dist_sq > max_dist * max_dist {
            kani::assert(!possible, "points outside max dist are impossible");
        }
    }
}
