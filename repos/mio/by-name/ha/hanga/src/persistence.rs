use crossbeam_channel::{Sender, unbounded};
use rusqlite::{Connection, params};
use std::path::PathBuf;
use std::sync::{LazyLock, RwLock};
use std::time::Duration;

use crate::{VOXEL_OVERLAY, VoxelOverlay};

static PERSIST_TX: LazyLock<RwLock<Option<Sender<(i32, i32, i32, VoxelOverlay)>>>> =
    LazyLock::new(|| RwLock::new(None));

pub fn resolve_data_path() -> PathBuf {
    let base = std::env::var("XDG_DATA_HOME")
        .map(PathBuf::from)
        .or_else(|_| {
            std::env::var("HOME").map(|home| PathBuf::from(home).join(".local").join("share"))
        })
        .unwrap_or_else(|_| PathBuf::from("."));
    base.join("hanga").join("worlds")
}

/// Sanitize a collection key into a safe single filename component while
/// preserving existing `game:mod1+mod2` naming.
fn sanitize_db_stem(collection_key: &str) -> String {
    let clean: String = collection_key
        .chars()
        .map(|c| match c {
            'a'..='z' | 'A'..='Z' | '0'..='9' | '_' | '-' | ':' | '+' => c,
            _ => '_',
        })
        .collect();
    if clean.is_empty() {
        "world".to_string()
    } else {
        clean
    }
}

fn configure_conn(conn: &Connection) {
    let _ = conn.busy_timeout(Duration::from_secs(5));
    let _ = conn.pragma_update(None, "journal_mode", "WAL");
    let _ = conn.pragma_update(None, "synchronous", "NORMAL");
}

pub fn init_world_db(collection_key: &str) {
    let data_dir = resolve_data_path();
    if let Err(e) = std::fs::create_dir_all(&data_dir) {
        eprintln!("Failed to create worlds dir {}: {}", data_dir.display(), e);
    }
    let db_path = data_dir.join(format!("{}.db", sanitize_db_stem(collection_key)));

    crate::overlay_clear();

    let conn = match Connection::open(&db_path) {
        Ok(c) => c,
        Err(e) => {
            eprintln!("Failed to open world database {}: {}", db_path.display(), e);
            if let Ok(mut w) = PERSIST_TX.write() {
                *w = None;
            }
            return;
        }
    };
    configure_conn(&conn);
    if let Err(e) = conn.execute(
        "CREATE TABLE IF NOT EXISTS voxel_edits (
            x INTEGER,
            y INTEGER,
            z INTEGER,
            voxel_id TEXT,
            PRIMARY KEY (x, y, z)
        )",
        [],
    ) {
        eprintln!("Failed to create voxel_edits table: {}", e);
        if let Ok(mut w) = PERSIST_TX.write() {
            *w = None;
        }
        return;
    }

    if let Ok(mut stmt) = conn.prepare("SELECT x, y, z, voxel_id FROM voxel_edits") {
        if let Ok(rows) = stmt.query_map([], |row| {
            let x: i32 = row.get(0)?;
            let y: i32 = row.get(1)?;
            let z: i32 = row.get(2)?;
            let vid: Option<String> = row.get(3)?;
            let voxel = match vid {
                Some(s) => VoxelOverlay::Solid(s),
                None => VoxelOverlay::Air,
            };
            Ok(((x, y, z), voxel))
        }) {
            let mut map = VOXEL_OVERLAY
                .write()
                .unwrap_or_else(|e| e.into_inner());
            for row in rows.flatten() {
                map.insert(row.0, row.1);
            }
        }
    }

    let (tx, rx) = unbounded();
    if let Ok(mut w) = PERSIST_TX.write() {
        *w = Some(tx);
    }

    std::thread::spawn(move || {
        let mut conn = match Connection::open(&db_path) {
            Ok(c) => c,
            Err(e) => {
                eprintln!(
                    "Failed to open world database {} in writer thread: {}",
                    db_path.display(),
                    e
                );
                return;
            }
        };
        configure_conn(&conn);
        while let Ok((x, y, z, voxel)) = rx.recv() {
            let mut batch = vec![(x, y, z, voxel)];
            while let Ok(msg) = rx.try_recv() {
                batch.push(msg);
            }

            let tx = match conn.transaction() {
                Ok(tx) => tx,
                Err(e) => {
                    eprintln!("Failed to begin world DB transaction: {}", e);
                    continue;
                }
            };
            let ok = {
                match tx.prepare(
                    "INSERT INTO voxel_edits (x, y, z, voxel_id) VALUES (?1, ?2, ?3, ?4) \
                     ON CONFLICT(x, y, z) DO UPDATE SET voxel_id=excluded.voxel_id",
                ) {
                    Ok(mut stmt_ins) => {
                        let mut all_ok = true;
                        for (x, y, z, voxel) in batch {
                            let res = match voxel {
                                VoxelOverlay::Air => {
                                    stmt_ins.execute(params![x, y, z, rusqlite::types::Null])
                                }
                                VoxelOverlay::Solid(vid) => stmt_ins.execute(params![x, y, z, vid]),
                            };
                            if let Err(e) = res {
                                eprintln!("Failed to persist voxel edit ({x},{y},{z}): {e}");
                                all_ok = false;
                            }
                        }
                        all_ok
                    }
                    Err(e) => {
                        eprintln!("Failed to prepare voxel_edits statement: {}", e);
                        false
                    }
                }
            };
            if ok {
                if let Err(e) = tx.commit() {
                    eprintln!("Failed to commit world DB transaction: {}", e);
                }
            }
        }
    });
}

pub fn persist_overlay_set(x: i32, y: i32, z: i32, voxel: VoxelOverlay) {
    if let Ok(guard) = PERSIST_TX.read() {
        if let Some(tx) = guard.as_ref() {
            let _ = tx.send((x, y, z, voxel));
        }
    }
}
