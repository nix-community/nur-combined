use std::collections::HashMap;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, mpsc};
use std::thread;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use chrono::Local;
use gpui::prelude::*;
use gpui::*;
use gpui_component::Disableable;
use gpui_component::Root;
use gpui_component::button::{Button, ButtonVariants};
use gpui_component::input::{Input, InputEvent, InputState, Textarea, TextareaState};
use gpui_platform::application;
use rusqlite::{Connection, params};

// ---------- data store ----------

#[derive(Clone)]
struct ReadingPoint {
    timestamp: f64,
    value: f64,
}

/// Oldest rows are deleted when the table grows past this size.
const MAX_READING_ROWS: i64 = 100_000;

struct ReadingStore {
    conn: Connection,
}

impl ReadingStore {
    fn new(path: &std::path::Path) -> Self {
        Self::from_connection(Connection::open(path).expect("open db"))
    }

    #[cfg(test)]
    fn in_memory() -> Self {
        Self::from_connection(Connection::open_in_memory().expect("open db"))
    }

    fn from_connection(conn: Connection) -> Self {
        conn.execute_batch(
            "CREATE TABLE IF NOT EXISTS readings (id INTEGER PRIMARY KEY AUTOINCREMENT, timestamp REAL NOT NULL, header TEXT NOT NULL, value TEXT);
             DELETE FROM readings WHERE id NOT IN (SELECT MIN(id) FROM readings GROUP BY timestamp, header);
             DROP INDEX IF EXISTS idx_readings_header_time;
             CREATE UNIQUE INDEX IF NOT EXISTS idx_readings_header_time ON readings(header, timestamp);
             CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT);",
        )
        .expect("schema");
        Self { conn }
    }

    fn add_reading_at(
        &self,
        ts: f64,
        headers: &[String],
        values: &[String],
    ) -> rusqlite::Result<()> {
        let tx = self.conn.unchecked_transaction()?;
        for (header, value) in headers.iter().zip(values) {
            if !header.is_empty() && is_valid_value(header, value) {
                tx.execute(
                    "INSERT OR IGNORE INTO readings(timestamp, header, value) VALUES (?1, ?2, ?3)",
                    params![ts, header, value],
                )?;
            }
        }
        trim_readings(&tx, MAX_READING_ROWS)?;
        tx.commit()
    }

    /// Store card log-dump points. A row is skipped when the DB already has the
    /// same numeric value for that header within `window` seconds (the card's
    /// 10-minute sample step), including data loaded earlier from SQLite.
    fn add_dumped_readings(
        &self,
        ts: f64,
        headers: &[String],
        values: &[String],
        window: f64,
    ) -> rusqlite::Result<()> {
        let tx = self.conn.unchecked_transaction()?;
        for (header, value) in headers.iter().zip(values) {
            if header.is_empty() || !is_valid_value(header, value) {
                continue;
            }
            if is_near_duplicate_reading(&tx, header, value, ts, window)? {
                continue;
            }
            tx.execute(
                "INSERT OR IGNORE INTO readings(timestamp, header, value) VALUES (?1, ?2, ?3)",
                params![ts, header, value],
            )?;
        }
        trim_readings(&tx, MAX_READING_ROWS)?;
        tx.commit()
    }

    fn saved_headers(&self) -> rusqlite::Result<Vec<String>> {
        let mut stmt = self.conn.prepare(
            "SELECT header FROM readings WHERE header != '' GROUP BY header ORDER BY MAX(id) DESC",
        )?;
        stmt.query_map([], |row| row.get(0))?.collect()
    }

    #[cfg(test)]
    fn latest_timestamp(&self) -> Option<f64> {
        self.conn
            .query_row("SELECT MAX(timestamp) FROM readings", [], |r| r.get(0))
            .ok()
    }

    fn read_points(&self, header: &str, start: f64, end: f64) -> Vec<ReadingPoint> {
        let mut stmt = self
            .conn
            .prepare("SELECT timestamp, value FROM readings WHERE header=?1 AND timestamp>=?2 AND timestamp<=?3 ORDER BY timestamp ASC, id ASC")
            .unwrap();
        let rows = stmt
            .query_map(params![header, start, end], |r| {
                Ok((r.get::<_, f64>(0)?, r.get::<_, Option<String>>(1)?))
            })
            .unwrap();
        let mut out = Vec::new();
        for row in rows.flatten() {
            let value = row.1.unwrap_or_default();
            if is_valid_value(header, &value)
                && let Ok(v) = value.trim().parse::<f64>()
            {
                out.push(ReadingPoint {
                    timestamp: row.0,
                    value: v,
                });
            }
        }
        out
    }

    /// Newest point strictly before `start`, but not older than `max_age` seconds.
    /// Used so the chart line continues from the left edge of the visible range.
    fn read_previous_point(
        &self,
        header: &str,
        start: f64,
        max_age: f64,
    ) -> Option<ReadingPoint> {
        let mut stmt = self
            .conn
            .prepare(
                "SELECT timestamp, value FROM readings \
                 WHERE header=?1 AND timestamp < ?2 AND timestamp >= ?3 \
                 ORDER BY timestamp DESC, id DESC",
            )
            .unwrap();
        let rows = stmt
            .query_map(params![header, start, start - max_age], |r| {
                Ok((r.get::<_, f64>(0)?, r.get::<_, Option<String>>(1)?))
            })
            .unwrap();
        for row in rows.flatten() {
            let value = row.1.unwrap_or_default();
            if is_valid_value(header, &value)
                && let Ok(v) = value.trim().parse::<f64>()
            {
                return Some(ReadingPoint {
                    timestamp: row.0,
                    value: v,
                });
            }
        }
        None
    }

    /// Newest saved numeric value for one header, used to fill the top row
    /// when the app starts before any new reading arrives.
    fn latest_value(&self, header: &str) -> Option<String> {
        let mut stmt = self
            .conn
            .prepare("SELECT value FROM readings WHERE header=?1 ORDER BY timestamp DESC, id DESC")
            .unwrap();
        let rows = stmt
            .query_map(params![header], |r| r.get::<_, Option<String>>(0))
            .unwrap();
        for row in rows.flatten() {
            if let Some(value) = row {
                let value = value.trim();
                if is_valid_value(header, value) {
                    return Some(value.to_string());
                }
            }
        }
        None
    }

    fn get_setting(&self, key: &str) -> Option<String> {
        self.conn
            .query_row(
                "SELECT value FROM settings WHERE key=?1",
                params![key],
                |r| r.get(0),
            )
            .ok()
    }

    fn set_setting(&self, key: &str, value: &str) {
        self.conn
            .execute(
                "INSERT INTO settings(key,value) VALUES (?1,?2) ON CONFLICT(key) DO UPDATE SET value=excluded.value",
                params![key, value],
            )
            .ok();
    }

    fn export_rows(&self) -> rusqlite::Result<Vec<(f64, String, String)>> {
        let mut stmt = self.conn.prepare(
            "SELECT timestamp, header, value FROM readings ORDER BY timestamp ASC, id ASC",
        )?;
        let rows = stmt.query_map([], |r| {
            Ok((
                r.get::<_, f64>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, Option<String>>(2)?.unwrap_or_default(),
            ))
        })?;
        let mut out = Vec::new();
        for row in rows {
            let (ts, header, value) = row?;
            if !header.is_empty() && is_valid_value(&header, &value) {
                out.push((ts, header, value));
            }
        }
        Ok(out)
    }
}

/// True when `readings` already has the same numeric value for `header` with a
/// timestamp closer than `window` seconds. Compares as REAL so "500" and
/// "500.0" match against data already loaded from the database.
fn is_near_duplicate_reading(
    conn: &Connection,
    header: &str,
    value: &str,
    ts: f64,
    window: f64,
) -> rusqlite::Result<bool> {
    let Ok(number) = value.trim().parse::<f64>() else {
        return Ok(false);
    };
    conn.query_row(
        "SELECT EXISTS(
            SELECT 1 FROM readings
            WHERE header = ?1
              AND ABS(timestamp - ?2) < ?3
              AND CAST(value AS REAL) = ?4
        )",
        params![header, ts, window, number],
        |row| row.get(0),
    )
}

/// Reject values a CO2 card sensor cannot really produce, such as 0 ppm CO2
/// or humidity outside 0-100 %.
fn is_valid_value(header: &str, value: &str) -> bool {
    let Ok(value) = value.trim().parse::<f64>() else {
        return false;
    };
    if !value.is_finite() {
        return false;
    }
    if header.eq_ignore_ascii_case("CO2") {
        return value > 0.0;
    }
    if header.eq_ignore_ascii_case("HUMIDITY") {
        return (0.0..=100.0).contains(&value);
    }
    true
}

/// Delete the oldest rows until no more than `keep` rows remain.
fn trim_readings(conn: &Connection, keep: i64) -> rusqlite::Result<()> {
    conn.execute(
        "DELETE FROM readings WHERE id IN (
            SELECT id FROM readings ORDER BY timestamp, id LIMIT
            MAX(0, (SELECT COUNT(*) FROM readings) - ?1)
        )",
        params![keep],
    )?;
    Ok(())
}

fn now_secs() -> f64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs_f64()
}

// ---------- constants ----------

const RANGES: [&str; 6] = ["10m", "30m", "1h", "8h", "1d", "3d"];
fn range_seconds(r: &str) -> i64 {
    match r {
        "10m" => 600,
        "30m" => 1800,
        "1h" => 3600,
        "8h" => 28800,
        "1d" => 86400,
        "3d" => 259200,
        _ => 600,
    }
}
fn grid_step(r: &str) -> i64 {
    match r {
        "10m" => 120,
        "30m" => 300,
        "1h" => 900,
        "8h" => 7200,
        "1d" => 21600,
        "3d" => 43200,
        _ => 120,
    }
}

#[cfg(windows)]
fn app_data_dir() -> std::path::PathBuf {
    dirs::data_local_dir()
        .expect("locate Windows local app data")
        .join("co2stats")
}

#[cfg(not(windows))]
fn app_data_dir() -> std::path::PathBuf {
    app_data_dir_from(
        std::env::var_os("XDG_DATA_HOME").as_deref(),
        std::env::var_os("HOME").as_deref(),
    )
}

#[cfg(not(windows))]
fn app_data_dir_from(
    xdg_data_home: Option<&std::ffi::OsStr>,
    home: Option<&std::ffi::OsStr>,
) -> std::path::PathBuf {
    if let Some(xdg) = xdg_data_home {
        let xdg = std::path::Path::new(xdg);
        if !xdg.as_os_str().is_empty() {
            return xdg.join("co2stats");
        }
    }
    match home {
        Some(home) => std::path::Path::new(home).join(".local/share/co2stats"),
        None => std::path::PathBuf::from("co2stats"),
    }
}

const CARD_COMMANDS: [(&str, &str); 9] = [
    ("AT+LED=ON", "Enable the CO2 status LEDs."),
    ("AT+LED=OFF", "Disable the CO2 status LEDs."),
    ("AT+RED=2000", "Set the red LED threshold to 2000 ppm."),
    (
        "AT+YELLOW=1000",
        "Set the yellow LED threshold to 1000 ppm.",
    ),
    (
        "AT+CHIRP=1200",
        "Sound two chirps each minute while CO2 is at least 1200 ppm.",
    ),
    ("AT+CHIRP=0", "Disable the CO2 sound alert."),
    (
        "AT+FREQ=1000",
        "Set the alert-chirp frequency and play a preview immediately. Valid range: 100-10000 Hz; default: 1000 Hz.",
    ),
    ("AT+TEMP=C", "Report temperatures in degrees Celsius."),
    ("AT+TEMP=F", "Report temperatures in degrees Fahrenheit."),
];

/// The card stores one sample every 10 minutes.
const LOG_DUMP_STEP_SECS: f64 = 600.0;

/// Ask the card for its whole retained log on connect. The onboard buffer is a
/// rolling ~3 days at 10-minute samples; requesting this span dumps everything
/// the card still has.
const CARD_LOG_WINDOW_SECS: i64 = 3 * 24 * 3600;

/// Chartty interprets LOG:<seconds> as the age of the newest sample, then
/// assigns each following (older) row a timestamp 10 minutes earlier.
struct LogDumpTimes {
    next: f64,
}

impl LogDumpTimes {
    fn new(response_time: f64, seconds_since_latest: f64) -> Self {
        Self {
            next: response_time - seconds_since_latest.max(0.0),
        }
    }

    fn take(&mut self) -> f64 {
        let timestamp = self.next;
        self.next -= LOG_DUMP_STEP_SECS;
        timestamp
    }
}

enum SerialEvent {
    Line(String),
    Error(String),
}

#[derive(Default)]
struct SerialFramer {
    pending: Vec<u8>,
    discarding: bool,
}

impl SerialFramer {
    fn push(&mut self, bytes: &[u8]) -> Vec<String> {
        let mut lines = Vec::new();
        for &byte in bytes {
            match byte {
                b'\r' | b'\n' => {
                    if !self.discarding && !self.pending.is_empty() {
                        lines.push(String::from_utf8_lossy(&self.pending).into_owned());
                    }
                    self.pending.clear();
                    self.discarding = false;
                }
                _ if self.discarding => {}
                _ if self.pending.len() == 16384 => {
                    self.pending.clear();
                    self.discarding = true;
                }
                _ => self.pending.push(byte),
            }
        }
        lines
    }
}

fn run_serial(
    mut port: Box<dyn serialport::SerialPort>,
    stop: &AtomicBool,
    tx: &mpsc::SyncSender<SerialEvent>,
    command_rx: &mpsc::Receiver<String>,
) {
    let mut framer = SerialFramer::default();
    let mut buf = [0; 4096];
    while !stop.load(Ordering::Relaxed) {
        for command in command_rx.try_iter() {
            if let Err(error) = port.write_all(format!("{command}\n").as_bytes()) {
                let _ = tx.send(SerialEvent::Error(error.to_string()));
                return;
            }
        }
        match port.read(&mut buf) {
            Ok(0) => thread::sleep(Duration::from_millis(20)),
            Ok(n) => {
                for line in framer.push(&buf[..n]) {
                    if tx.send(SerialEvent::Line(line)).is_err() {
                        return;
                    }
                }
            }
            Err(error)
                if matches!(
                    error.kind(),
                    std::io::ErrorKind::TimedOut
                        | std::io::ErrorKind::WouldBlock
                        | std::io::ErrorKind::Interrupted
                ) => {}
            Err(error) => {
                let _ = tx.send(SerialEvent::Error(error.to_string()));
                return;
            }
        }
    }
}

impl Drop for Co2StatsView {
    fn drop(&mut self) {
        self.serial_stop.store(true, Ordering::Relaxed);
    }
}

// ---------- app ----------

struct Co2StatsView {
    store: Arc<ReadingStore>,
    headers: Vec<String>,
    prefixes: Vec<String>,
    suffixes: Vec<String>,
    raw_values: Vec<String>,
    active_header: Option<String>,
    active_range: String,
    // serial
    serial_tx: Option<mpsc::Sender<String>>,
    serial_stop: Arc<AtomicBool>,
    serial_rx: Option<mpsc::Receiver<SerialEvent>>,
    available_ports: Vec<(String, String)>, // label, device
    selected_port_idx: usize,
    connected: bool,
    serial_schema_ready: bool,
    // device identity check (ATI)
    identity_pending: bool,
    identity_deadline: Option<f64>,
    // Readings that arrived before identity and/or HEADER were ready.
    // Replayed once both are available so they still update the top row and graph.
    pending_readings: Vec<(f64, String)>,
    saved_serial_autoconnect_paused: bool,
    last_autoconnect_attempt: f64,
    // input
    input_state: Option<Entity<InputState>>,
    pending_submit: bool,
    // pending
    pending_command: Option<String>,
    expecting_log_dump: bool,
    log_dump_active: bool,
    log_dump_times: Option<LogDumpTimes>,
    recovery_pending: bool,
    /// Set on connect; cleared once `AT+LOG=` for the full card buffer is sent
    /// after identity and HEADER are ready (so dump rows are not dropped).
    pending_full_card_log: bool,
    last_heartbeat: f64,
    last_refresh_check: f64,
    log_request_deadline: Option<f64>,
    // debug
    debug_lines: Vec<String>,
    debug_visible: bool,
    log_state: Option<Entity<TextareaState>>,
    log_snapshot: String,
    // commands
    commands_visible: bool,
    // export
    export_status: Option<String>,
    exporting: bool,
    // misc
    status_message: Option<String>,
}

impl Co2StatsView {
    fn new(_cx: &mut Context<Self>) -> Self {
        let app_dir = app_data_dir();
        std::fs::create_dir_all(&app_dir).ok();
        let store = Arc::new(ReadingStore::new(
            &app_dir.join("co2stats_readings.sqlite3"),
        ));
        let last_port = store.get_setting("last_serial_port").unwrap_or_default();
        let mut headers = store.saved_headers().unwrap_or_default();
        headers.reverse();
        let active_header = headers.first().cloned();
        let mut v = Self {
            store,
            raw_values: vec![String::new(); headers.len()],
            headers,
            prefixes: vec![],
            suffixes: vec![],
            active_header,
            active_range: "10m".to_string(),
            serial_tx: None,
            serial_stop: Arc::new(AtomicBool::new(false)),
            serial_rx: None,
            available_ports: vec![],
            selected_port_idx: 0,
            connected: false,
            serial_schema_ready: false,
            identity_pending: false,
            identity_deadline: None,
            pending_readings: vec![],
            saved_serial_autoconnect_paused: false,
            last_autoconnect_attempt: 0.0,
            input_state: None,
            pending_submit: false,
            pending_command: None,
            expecting_log_dump: false,
            log_dump_active: false,
            log_dump_times: None,
            recovery_pending: false,
            pending_full_card_log: false,
            last_heartbeat: now_secs(),
            last_refresh_check: 0.0,
            log_request_deadline: None,
            debug_lines: vec![],
            debug_visible: false,
            log_state: None,
            log_snapshot: String::new(),
            commands_visible: false,
            export_status: None,
            exporting: false,
            status_message: None,
        };
        v.load_latest_values();
        v.refresh_ports();
        if !last_port.is_empty() {
            for (i, (_, dev)) in v.available_ports.iter().enumerate() {
                if dev == &last_port {
                    v.selected_port_idx = i;
                }
            }
        }
        v
    }

    fn load_latest_values(&mut self) {
        for (i, header) in self.headers.iter().enumerate() {
            if let Some(value) = self.store.latest_value(header)
                && let Some(slot) = self.raw_values.get_mut(i)
            {
                *slot = value;
            }
        }
    }

    fn log(&mut self, line: &str) {
        let entry = format!("{} {}", timestamp_now(), line);
        self.debug_lines.push(entry);
        if self.debug_lines.len() > 1000 {
            self.debug_lines.drain(0..500);
        }
    }

    fn refresh_ports(&mut self) {
        let selected = self.selected_port_device();
        self.available_ports.clear();
        if let Ok(ports) = serialport::available_ports() {
            for p in ports {
                let label = format_serial_port(&p);
                self.available_ports.push((label, p.port_name));
            }
        }
        if self.available_ports.is_empty() {
            self.available_ports
                .push(("No serial ports found".to_string(), String::new()));
        }
        self.selected_port_idx = selected
            .and_then(|device| {
                self.available_ports
                    .iter()
                    .position(|(_, dev)| *dev == device)
            })
            .unwrap_or(0);
    }

    fn selected_port_device(&self) -> Option<String> {
        let (_, dev) = self.available_ports.get(self.selected_port_idx)?;
        if dev.is_empty() {
            None
        } else {
            Some(dev.clone())
        }
    }

    fn connect_serial(&mut self, cx: &mut Context<Self>) {
        if self.connected {
            return;
        }
        let device = match self.selected_port_device() {
            Some(d) => d,
            None => return,
        };
        let port = match serialport::new(&device, 9600)
            .timeout(Duration::from_millis(200))
            .open()
        {
            Ok(p) => p,
            Err(e) => {
                let message = format!("Could not open {device}: {e}");
                self.log(&message);
                self.status_message = Some(message);
                cx.notify();
                return;
            }
        };
        self.serial_stop.store(false, Ordering::SeqCst);
        self.connected = true;
        self.serial_schema_ready = false;
        self.status_message = None;
        self.pending_command = None;
        self.saved_serial_autoconnect_paused = false;
        self.store.set_setting("last_serial_port", &device);

        let stop = self.serial_stop.clone();
        let (tx, rx) = mpsc::sync_channel(256);
        let (command_tx, command_rx) = mpsc::channel::<String>();
        self.serial_rx = Some(rx);
        self.serial_tx = Some(command_tx);
        thread::spawn(move || run_serial(port, &stop, &tx, &command_rx));

        // Identify, then schema (`?`), then dump the full onboard log once both
        // are ready so every stored sample can be attributed to a HEADER column.
        self.identity_pending = true;
        self.identity_deadline = Some(now_secs() + 5.0);
        self.pending_readings.clear();
        self.pending_full_card_log = true;
        self.send_serial("ATI");
        self.send_serial("?");
        cx.notify();
    }

    /// Request every sample still retained on the card (~3 days at 10 minutes).
    fn request_full_card_log(&mut self) {
        if !self.connected {
            return;
        }
        self.pending_full_card_log = false;
        self.status_message = Some("Reading all stored card data…".into());
        self.start_log_recovery(CARD_LOG_WINDOW_SECS);
    }

    /// After connect: wait for identity + HEADER, then pull the full card log.
    fn maybe_request_full_card_log(&mut self) {
        if !self.pending_full_card_log
            || !self.connected
            || self.identity_pending
            || !self.serial_schema_ready
        {
            return;
        }
        self.request_full_card_log();
    }

    fn disconnect_serial(&mut self, cx: &mut Context<Self>) {
        self.serial_stop.store(true, Ordering::SeqCst);
        self.serial_rx = None;
        self.serial_tx = None;
        // Each worker owns its stop flag and port, so closing never blocks the UI.
        self.serial_stop = Arc::new(AtomicBool::new(false));
        self.pending_command = None;
        self.connected = false;
        self.identity_pending = false;
        self.identity_deadline = None;
        self.pending_readings.clear();
        self.expecting_log_dump = false;
        self.log_dump_active = false;
        self.log_dump_times = None;
        self.recovery_pending = false;
        self.pending_full_card_log = false;
        self.log_request_deadline = None;
        cx.notify();
    }

    fn send_serial(&mut self, cmd: &str) {
        if self
            .serial_tx
            .as_ref()
            .is_some_and(|tx| tx.send(cmd.to_owned()).is_ok())
        {
            self.log(&format!("> {cmd}"));
        } else {
            self.status_message = Some("Serial connection is unavailable.".into());
        }
    }

    /// Ask the card for a fresh reading. On this hardware `ATI` returns the
    /// identity line and a current reading sample.
    fn request_refresh(&mut self) {
        if self.connected {
            self.last_refresh_check = now_secs();
            self.send_serial("ATI");
        }
    }

    // Ask the card for a reading when the picked range has no data, for example
    // because time passed. Limit the request rate so the card is not flooded.
    fn maybe_request_missing_readings(&mut self, now: f64) {
        if !self.connected
            || self.identity_pending
            || self.recovery_pending
            || self.expecting_log_dump
            || self.log_dump_active
        {
            return;
        }
        if self.active_header.is_none() {
            return;
        }
        // Check the store at most once every 5 seconds, also when data exists.
        if now - self.last_refresh_check < 5.0 {
            return;
        }
        self.last_refresh_check = now;
        if !self.range_has_readings(now) {
            self.log("No readings in range; asking card with ATI");
            self.send_serial("ATI");
        }
    }

    fn range_has_readings(&self, now: f64) -> bool {
        let Some(header) = self.active_header.clone() else {
            return false;
        };
        let start = now - range_seconds(&self.active_range) as f64;
        !self.store.read_points(&header, start, now).is_empty()
    }

    fn select_range(&mut self, range: &str) {
        self.active_range = range.to_owned();
        // Ask the card for a fresh reading only when the picked range is empty.
        if !self.range_has_readings(now_secs()) {
            self.request_refresh();
        }
    }

    fn start_log_recovery(&mut self, secs: i64) {
        if !self.connected {
            return;
        }
        self.expecting_log_dump = true;
        self.recovery_pending = true;
        self.log_dump_active = false;
        self.log_dump_times = None;
        self.log_request_deadline = Some(now_secs() + 20.0);
        self.send_serial(&format!("AT+LOG={}", secs));
    }

    fn process_line(&mut self, raw: &str) {
        self.process_line_at(raw, now_secs());
    }

    fn process_line_at(&mut self, raw: &str, received_at: f64) {
        let cmd = raw.trim().to_uppercase();
        if is_card_identity(raw) {
            if self.identity_pending {
                self.identity_pending = false;
                self.identity_deadline = None;
                self.log("Verified device: CO2 Card Prototype 1.0");
                self.flush_pending_readings();
                self.maybe_request_full_card_log();
            }
            return;
        }
        if cmd == "OK" {
            return;
        }
        if cmd == "LOGEND" || cmd == "ENDLOG" {
            self.expecting_log_dump = false;
            self.log_dump_active = false;
            self.log_dump_times = None;
            self.recovery_pending = false;
            self.log_request_deadline = None;
            if self
                .status_message
                .as_deref()
                .is_some_and(|msg| msg.starts_with("Reading all stored card data"))
            {
                self.status_message = None;
            }
            return;
        }
        if cmd.starts_with("LOG:") {
            let secs: i64 = cmd
                .split(':')
                .nth(1)
                .and_then(|s| s.parse().ok())
                .unwrap_or(0);
            self.expecting_log_dump = false;
            self.log_dump_active = true;
            // Match Chartty: LOG:<secs> is seconds since the newest stored
            // sample, and the card sends rows newest first. Anchor to host time
            // because the card does not provide absolute timestamps.
            self.log_dump_times = Some(LogDumpTimes::new(received_at, secs as f64));
            self.log_request_deadline = Some(now_secs() + 20.0);
            return;
        }
        if cmd == "HEADER:" || cmd == "PREFIX:" || cmd == "SUFFIX:" {
            self.pending_command = Some(cmd.trim_end_matches(':').to_string());
            return;
        }
        let preserve = self.pending_command.as_deref() == Some("PREFIX")
            || self.pending_command.as_deref() == Some("SUFFIX");
        let values: Vec<String> = if preserve {
            raw.split(',').map(|s| s.to_string()).collect()
        } else {
            raw.split(',').map(|s| s.trim().to_string()).collect()
        };

        match self.pending_command.as_deref() {
            Some("HEADER") => {
                self.serial_schema_ready = values.iter().any(|header| !header.is_empty());
                self.headers = values.clone();
                self.prefixes.clear();
                self.suffixes.clear();
                self.raw_values = vec![String::new(); values.len()];
                if self
                    .active_header
                    .as_ref()
                    .is_none_or(|header| !values.contains(header))
                {
                    self.active_header = values.iter().find(|header| !header.is_empty()).cloned();
                }
                self.pending_command = None;
                self.flush_pending_readings();
                self.maybe_request_full_card_log();
            }
            Some("PREFIX") => {
                self.prefixes = values.clone();
                self.pending_command = None;
            }
            Some("SUFFIX") => {
                self.suffixes = values.clone();
                self.pending_command = None;
            }
            _ => {
                if self.log_dump_active {
                    self.store_log_dump_line(&values);
                } else if self.recovery_pending || self.expecting_log_dump {
                    self.log(&format!(
                        "! Suppressed live reading during log recovery: {}",
                        raw
                    ));
                } else if !self.can_accept_live_readings() {
                    self.pending_readings.push((received_at, raw.to_string()));
                    if self.identity_pending {
                        self.log(&format!(
                            "! Saved reading before device verification: {}",
                            raw
                        ));
                    } else {
                        self.log(&format!("! Saved reading before HEADER: {}", raw));
                    }
                } else if values.len() == self.headers.len()
                    && values.iter().any(|value| !value.is_empty())
                {
                    let mut values = self.clean_values(&values);
                    for (i, v) in values.iter_mut().enumerate() {
                        let header = self.headers.get(i).cloned().unwrap_or_default();
                        if !v.is_empty() && !is_valid_value(&header, v) {
                            self.log(&format!("! Ignored invalid {header} reading: {v}"));
                            *v = String::new();
                        }
                    }
                    for (i, v) in values.iter().enumerate() {
                        if i < self.raw_values.len() && !v.is_empty() {
                            self.raw_values[i] = v.clone();
                        }
                    }
                    self.record_reading(received_at, &values);
                }
            }
        }
    }

    /// Live CSV readings need a verified device (when connecting) and HEADER columns.
    fn can_accept_live_readings(&self) -> bool {
        !self.identity_pending
            && self.serial_schema_ready
            && !self.headers.is_empty()
    }

    /// Apply buffered early readings once identity and HEADER are both ready.
    fn flush_pending_readings(&mut self) {
        if !self.can_accept_live_readings() || self.pending_readings.is_empty() {
            return;
        }
        let pending = std::mem::take(&mut self.pending_readings);
        for (ts, line) in pending {
            self.process_line_at(&line, ts);
        }
    }

    fn record_reading(&mut self, timestamp: f64, values: &[String]) {
        if let Err(error) = self.store.add_reading_at(timestamp, &self.headers, values) {
            self.status_message = Some(format!("Could not save reading: {error}"));
        }
    }

    // Remove the card's configured prefix and suffix from each field so the
    // saved value is just the number (for example "<636" becomes "636").
    fn clean_values(&self, values: &[String]) -> Vec<String> {
        values
            .iter()
            .enumerate()
            .map(|(i, value)| {
                let prefix = self.prefixes.get(i).map(String::as_str).unwrap_or("");
                let suffix = self.suffixes.get(i).map(String::as_str).unwrap_or("");
                strip_affixes(value, prefix, suffix).to_string()
            })
            .collect()
    }

    fn store_log_dump_line(&mut self, values: &[String]) {
        if !self.serial_schema_ready || values.len() != self.headers.len() {
            self.log("! Ignored log reading before HEADER was ready");
            return;
        }
        let Some(times) = self.log_dump_times.as_mut() else {
            return;
        };
        let timestamp = times.take();
        self.log_request_deadline = Some(now_secs() + 20.0);
        let values = self.clean_values(values);
        if let Err(error) = self.store.add_dumped_readings(
            timestamp,
            &self.headers,
            &values,
            LOG_DUMP_STEP_SECS,
        ) {
            self.status_message = Some(format!("Could not save reading: {error}"));
        }
    }

    fn poll_serial(&mut self, cx: &mut Context<Self>) {
        // autoconnect retry
        if !self.connected && !self.saved_serial_autoconnect_paused {
            let last_port = self
                .store
                .get_setting("last_serial_port")
                .unwrap_or_default();
            if !last_port.is_empty() {
                let now = now_secs();
                if now - self.last_autoconnect_attempt > 5.0 {
                    self.last_autoconnect_attempt = now;
                    self.refresh_ports();
                    if let Some(index) = self
                        .available_ports
                        .iter()
                        .position(|(_, dev)| *dev == last_port)
                    {
                        self.selected_port_idx = index;
                        self.connect_serial(cx);
                    }
                    cx.notify();
                }
            }
        }

        for _ in 0..256 {
            let Some(event) = self.serial_rx.as_ref().and_then(|rx| rx.try_recv().ok()) else {
                break;
            };
            match event {
                SerialEvent::Line(line) => {
                    self.log(&format!("< {line}"));
                    self.process_line(&line);
                }
                SerialEvent::Error(error) => {
                    let message = format!("Serial connection lost: {error}");
                    self.log(&message);
                    self.status_message = Some(message);
                    self.disconnect_serial(cx);
                    break;
                }
            }
            cx.notify();
        }
        // heartbeat
        let now = now_secs();
        self.maybe_request_missing_readings(now);
        let gap = now - self.last_heartbeat;
        if self.active_header.is_some() && now as u64 / 5 != self.last_heartbeat as u64 / 5 {
            cx.notify();
        }
        self.last_heartbeat = now;
        if self.connected && gap > 60.0 {
            self.log(&format!("! Wake gap {}s", gap as i64));
            self.start_log_recovery(gap as i64);
        }
        if self.identity_pending
            && self.identity_deadline.map(|d| now > d).unwrap_or(false)
        {
            self.identity_pending = false;
            self.identity_deadline = None;
            self.pending_readings.clear();
            let message =
                "Device did not identify as CO2 Card Prototype 1.0; disconnected.".to_string();
            self.log(&message);
            self.status_message = Some(message);
            self.disconnect_serial(cx);
        }
        if (self.expecting_log_dump || self.log_dump_active || self.recovery_pending)
            && self.log_request_deadline.map(|d| now > d).unwrap_or(false)
        {
            self.expecting_log_dump = false;
            self.log_dump_active = false;
            self.log_dump_times = None;
            self.recovery_pending = false;
            self.log_request_deadline = None;
        }
    }

    fn handle_input_submit(&mut self, window: &mut Window, cx: &mut Context<Self>) {
        let text = self
            .input_state
            .as_ref()
            .map(|is| is.read(cx).value().to_string())
            .unwrap_or_default();
        let t = text.trim().to_string();
        if t.is_empty() {
            return;
        }
        if t.to_lowercase() == "debug" {
            self.debug_visible = !self.debug_visible;
            if let Some(is) = &self.input_state {
                is.update(cx, |s, cx| {
                    s.set_value("", window, cx);
                });
            }
            cx.notify();
            return;
        }
        if t.to_uppercase().starts_with("AT+") && !self.connected {
            self.status_message = Some(
                "Connect your CO2 card first; card commands cannot be sent in keyboard mode."
                    .to_string(),
            );
            if let Some(is) = &self.input_state {
                is.update(cx, |s, cx| {
                    s.set_value("", window, cx);
                });
            }
            cx.notify();
            return;
        }
        self.status_message = None;
        if self.connected {
            self.send_serial(&t);
        } else {
            self.process_line(&t);
        }
        if let Some(is) = &self.input_state {
            is.update(cx, |s, cx| {
                s.set_value("", window, cx);
            });
        }
        cx.notify();
    }

    fn do_export(&mut self, cx: &mut Context<Self>) {
        if self.exporting {
            return;
        }
        let rows = match self.store.export_rows() {
            Ok(rows) => rows,
            Err(error) => {
                self.export_status = Some(format!("Could not read saved data: {error}"));
                return;
            }
        };
        if rows.is_empty() {
            self.export_status = Some("No readings found to export.".into());
            return;
        }
        self.exporting = true;
        self.export_status = None;
        cx.spawn(async move |view, cx| {
            let path = rfd::AsyncFileDialog::new()
                .set_file_name(format!("co2stats_export_{}.csv", time_format_now()))
                .add_filter("CSV files", &["csv"])
                .save_file()
                .await;
            let status = match path {
                None => "Export cancelled.".into(),
                Some(path) => {
                    cx.background_executor()
                        .spawn(async move {
                            let path = path.path();
                            match std::fs::write(path, readings_csv(rows)) {
                                Ok(()) => format!("CSV saved: {}", path.display()),
                                Err(error) => format!("Export failed: {error}"),
                            }
                        })
                        .await
                }
            };
            let _ = view.update(cx, |this, cx| {
                this.exporting = false;
                this.export_status = Some(status);
                cx.notify();
            });
        })
        .detach();
    }
}

fn readings_csv(rows: Vec<(f64, String, String)>) -> String {
    let mut headers = Vec::new();
    let mut columns = HashMap::new();
    let mut grouped: Vec<(f64, HashMap<usize, String>)> = Vec::new();
    for (timestamp, header, value) in rows {
        let column = *columns.entry(header.clone()).or_insert_with(|| {
            headers.push(header);
            headers.len() - 1
        });
        if grouped.last().is_none_or(|(time, _)| *time != timestamp) {
            grouped.push((timestamp, HashMap::new()));
        }
        grouped.last_mut().unwrap().1.insert(column, value);
    }
    let mut output = String::from("local_time");
    for header in &headers {
        output.push(',');
        csv_field(&mut output, header);
    }
    output.push('\n');
    for (timestamp, row) in grouped {
        csv_field(&mut output, &format_local_time(timestamp));
        for column in 0..headers.len() {
            output.push(',');
            if let Some(value) = row.get(&column) {
                csv_field(&mut output, value);
            }
        }
        output.push('\n');
    }
    output
}

fn csv_field(output: &mut String, value: &str) {
    if value.contains([',', '"', '\r', '\n']) {
        output.push('"');
        output.push_str(&value.replace('"', "\"\""));
        output.push('"');
    } else {
        output.push_str(value);
    }
}

/// Identity text included in the card's `ATI` reply. `ATI` also returns a
/// live reading; we only accept readings after this model string is seen.
const DEVICE_IDENTITY: &str = "CO2 CARD PROTOTYPE 1.0";

fn is_card_identity(raw: &str) -> bool {
    raw.trim().to_uppercase().contains(DEVICE_IDENTITY)
}

fn strip_affixes<'a>(value: &'a str, prefix: &str, suffix: &str) -> &'a str {
    let mut value = value.trim();
    if !prefix.is_empty() && value.starts_with(prefix) {
        value = &value[prefix.len()..];
    }
    if !suffix.is_empty() && value.ends_with(suffix) {
        value = &value[..value.len() - suffix.len()];
    }
    value.trim()
}

fn timestamp_now() -> String {
    Local::now().format("%H:%M:%S").to_string()
}

fn time_format_now() -> String {
    Local::now().format("%Y%m%d_%H%M%S").to_string()
}

fn format_local_time(ts: f64) -> String {
    use chrono::TimeZone;
    if let Some(dt) = chrono::Local.timestamp_opt(ts as i64, 0).single() {
        dt.format("%Y-%m-%d %H:%M:%S").to_string()
    } else {
        format!("{}", ts as i64)
    }
}

fn format_serial_port(p: &serialport::SerialPortInfo) -> String {
    let mut parts = vec![p.port_name.clone()];
    if let serialport::SerialPortType::UsbPort(info) = &p.port_type {
        if let Some(m) = &info.manufacturer
            && !m.is_empty()
        {
            parts.push(m.clone());
        }
        if let Some(prod) = &info.product
            && !prod.is_empty()
            && !parts.contains(prod)
        {
            parts.push(prod.clone());
        }
    }
    parts.join(" - ")
}

const PAGE: u32 = 0xf1f5f9;
const SURFACE: u32 = 0xffffff;
const INK: u32 = 0x142538;
const MUTED: u32 = 0x50647a;
const BORDER: u32 = 0xd4dee8;
const ACCENT: u32 = 0x087e74;
const SELECTED: u32 = 0xe3f5f1;

fn panel() -> Div {
    div()
        .w_full()
        .bg(rgb(SURFACE))
        .border_1()
        .border_color(rgb(BORDER))
        .rounded_lg()
        .p_3()
}

impl Render for Co2StatsView {
    fn render(&mut self, window: &mut Window, cx: &mut Context<Self>) -> impl IntoElement {
        if self.input_state.is_none() {
            let input = cx.new(|cx| InputState::new(window, cx));
            cx.subscribe(&input, |this, _, event: &InputEvent, cx| {
                if matches!(event, InputEvent::PressEnter { .. }) {
                    this.pending_submit = true;
                    cx.notify();
                }
            })
            .detach();
            self.input_state = Some(input);
        }
        if std::mem::take(&mut self.pending_submit) {
            self.handle_input_submit(window, cx);
        }

        let connected = self.connected;
        let port_label = self
            .available_ports
            .get(self.selected_port_idx)
            .map(|(label, _)| label.as_str())
            .unwrap_or("No serial ports found");
        let mut connection = panel()
            .flex()
            .flex_row()
            .items_center()
            .flex_wrap()
            .gap_2()
            .child(
                div()
                    .text_size(px(22.))
                    .font_weight(FontWeight::SEMIBOLD)
                    .child("CO2Stats"),
            )
            .child(
                div()
                    .rounded_full()
                    .px_3()
                    .py_1()
                    .bg(rgb(if connected { SELECTED } else { PAGE }))
                    .text_color(rgb(if connected { ACCENT } else { MUTED }))
                    .child(if connected {
                        "Serial connected"
                    } else {
                        "Keyboard mode"
                    }),
            )
            .child(div().text_color(rgb(MUTED)).child(port_label.to_owned()))
            .child(
                Button::new("scan")
                    .label("Refresh ports")
                    .outline()
                    .disabled(connected)
                    .on_click(cx.listener(|this, _, _, cx| {
                        this.refresh_ports();
                        cx.notify();
                    })),
            )
            .child(
                Button::new("next-port")
                    .label("Next port")
                    .outline()
                    .disabled(connected || self.available_ports.len() < 2)
                    .on_click(cx.listener(|this, _, _, cx| {
                        this.selected_port_idx =
                            (this.selected_port_idx + 1) % this.available_ports.len();
                        cx.notify();
                    })),
            )
            .child(
                Button::new("refresh-card")
                    .label("Refresh card")
                    .outline()
                    .disabled(!connected)
                    .on_click(cx.listener(|this, _, _, cx| {
                        this.request_refresh();
                        cx.notify();
                    })),
            )
            .child(
                Button::new("connection")
                    .label(if connected { "Disconnect" } else { "Connect" })
                    .primary()
                    .disabled(!connected && self.selected_port_device().is_none())
                    .on_click(cx.listener(|this, _, _, cx| {
                        if this.connected {
                            this.saved_serial_autoconnect_paused = true;
                            this.status_message = None;
                            this.disconnect_serial(cx);
                        } else {
                            this.connect_serial(cx);
                        }
                    })),
            );

        let mut readings = div().flex().flex_wrap().gap_2().flex_1().min_w(px(420.));
        for (i, header) in self
            .headers
            .iter()
            .enumerate()
            .filter(|(_, header)| !header.is_empty())
        {
            let header = header.clone();
            let active = self.active_header.as_ref() == Some(&header);
            let value = self.raw_values.get(i).map(String::as_str).unwrap_or("");
            let label = if value.is_empty() {
                "—".into()
            } else {
                let prefix = self.prefixes.get(i).map(String::as_str).unwrap_or("");
                let suffix = self.suffixes.get(i).map(String::as_str).unwrap_or("");
                format!("{prefix}{value}{suffix}")
            };
            readings = readings.child(
                div()
                    .id(("reading", i))
                    .flex_1()
                    .min_w(px(130.))
                    .rounded_lg()
                    .p_3()
                    .border_1()
                    .border_color(rgb(if active { ACCENT } else { BORDER }))
                    .bg(rgb(if active { SELECTED } else { SURFACE }))
                    .hover(|style| style.bg(rgb(SELECTED)))
                    .cursor_pointer()
                    .child(div().text_color(rgb(MUTED)).child(header.clone()))
                    .child(
                        div()
                            .text_size(px(24.))
                            .font_weight(FontWeight::SEMIBOLD)
                            .child(label),
                    )
                    .on_click(cx.listener(move |this, _, _, cx| {
                        this.active_header = Some(header.clone());
                        cx.notify();
                    })),
            );
        }
        connection = connection.child(readings);

        let mut history = panel()
            .flex()
            .flex_col()
            .gap_2()
            .flex_1()
            .min_h(px(220.))
            .child(
            div()
                .flex()
                .justify_between()
                .items_center()
                .flex_wrap()
                .gap_2()
                .child(
                    div()
                        .text_size(px(18.))
                        .font_weight(FontWeight::SEMIBOLD)
                        .child(self.active_header.as_ref().map_or_else(
                            || "Readings".into(),
                            |header| format!("{header} history"),
                        )),
                )
                .child(
                    Button::new("export")
                        .label("Export CSV")
                        .outline()
                        .disabled(self.exporting)
                        .on_click(cx.listener(|this, _, _, cx| {
                            this.do_export(cx);
                            cx.notify();
                        })),
                ),
        );
        if let Some(status) = &self.export_status {
            history = history.child(div().text_color(rgb(MUTED)).child(status.clone()));
        }
        if let Some(header) = &self.active_header {
            let mut ranges = div().flex().flex_wrap().gap_1().flex_none();
            for range in RANGES {
                let button = Button::new(range).label(range);
                let button = if self.active_range == range {
                    button.primary()
                } else {
                    button.ghost()
                };
                ranges = ranges.child(button.on_click(cx.listener(move |this, _, _, cx| {
                    this.select_range(range);
                    cx.notify();
                })));
            }
            let end = now_secs();
            let start = end - range_seconds(&self.active_range) as f64;
            let points = self.store.read_points(header, start, end);
            let previous =
                self.store
                    .read_previous_point(header, start, LOG_DUMP_STEP_SECS);
            history = history.child(ranges);
            if points.is_empty() {
                history = history.child(empty_chart("No readings in this time range"));
            } else {
                history = history.child(reading_chart(
                    header,
                    &self.active_range,
                    start,
                    end,
                    points,
                    previous,
                ));
            }
        } else {
            history = history.child(empty_chart(
                "Connect your CO2 card to see readings, or enter sensor data in keyboard mode.",
            ));
        }

        let input = self.input_state.as_ref().unwrap();
        let mut console = panel().flex().flex_col().gap_2().flex_none()
            .child(div().text_size(px(18.)).font_weight(FontWeight::SEMIBOLD)
                .child(if connected { "Serial console" } else { "Keyboard input" }))
            .when(!connected, |console| console.child(div().text_color(rgb(MUTED))
                .child("Enter HEADER:, then comma-separated sensor names and readings on separate lines.")))
            .child(div().flex().items_center().gap_2()
                .child(div().flex_1().min_w_0().child(Input::new(input).w_full()))
                .child(Button::new("send").label("Send").primary()
                    .on_click(cx.listener(|this, _, window, cx| this.handle_input_submit(window, cx)))))
            .child(div().flex().flex_wrap().gap_2()
                .child(Button::new("commands").label(if self.commands_visible { "Hide commands" } else { "Card commands" }).outline()
                    .on_click(cx.listener(|this, _, _, cx| {
                        this.commands_visible = !this.commands_visible;
                        cx.notify();
                    })))
                .child(Button::new("debug").label(if self.debug_visible { "Hide activity" } else { "Serial activity" }).outline()
                    .on_click(cx.listener(|this, _, _, cx| {
                        this.debug_visible = !this.debug_visible;
                        cx.notify();
                    }))));
        if let Some(message) = &self.status_message {
            console = console.child(div().text_color(rgb(0x9b3527)).child(message.clone()));
        }
        let show_details = self.commands_visible || self.debug_visible;
        let mut details = div()
            .id("console-details")
            .flex()
            .flex_col()
            .gap_2()
            .max_h(px(180.))
            .overflow_y_scroll()
            .pr_1();
        if self.commands_visible {
            let mut commands = div().flex().flex_col().gap_2();
            for (command, description) in CARD_COMMANDS {
                commands =
                    commands.child(
                        div()
                            .flex()
                            .items_center()
                            .flex_wrap()
                            .gap_2()
                            .child(Button::new(command).label(command).outline().on_click(
                                cx.listener(move |this, _, window, cx| {
                                    if let Some(input) = &this.input_state {
                                        input.update(cx, |state, cx| {
                                            state.set_value(command, window, cx);
                                            state.focus_handle(cx).focus(window, cx);
                                        });
                                    }
                                    this.commands_visible = false;
                                    cx.notify();
                                }),
                            ))
                            .child(div().text_color(rgb(MUTED)).child(description)),
                    );
            }
            details = details.child(commands);
        }
        if self.debug_visible {
            if self.log_state.is_none() {
                let state = cx.new(|cx| TextareaState::new(window, cx));
                self.log_state = Some(state);
            }
            let shown: Vec<&str> = self
                .debug_lines
                .iter()
                .rev()
                .take(80)
                .map(String::as_str)
                .collect();
            let log_text = if shown.is_empty() {
                "No serial activity yet".to_string()
            } else {
                shown.join("\n")
            };
            if log_text != self.log_snapshot {
                let state = self.log_state.as_ref().unwrap();
                state.update(cx, |state, cx| {
                    state.set_value(log_text.clone(), window, cx);
                });
                self.log_snapshot = log_text;
            }
            let log_state = self.log_state.as_ref().unwrap();
            let height = (shown.len().max(1) as f32 * 16. + 16.).clamp(40., 140.);
            let log = div()
                .bg(rgb(PAGE))
                .rounded_md()
                .p_2()
                .text_size(px(12.))
                .child(
                    Textarea::new(log_state)
                        .readonly(true)
                        .appearance(false)
                        .bordered(false)
                        .w_full()
                        .h(px(height)),
                );
            details = details.child(log);
        }
        if show_details {
            console = console.child(details);
        }

        div()
            .id("dashboard")
            .size_full()
            .flex()
            .flex_col()
            .overflow_y_scroll()
            .bg(rgb(PAGE))
            .text_color(rgb(INK))
            .text_size(px(14.))
            .child(
                div()
                    .p_3()
                    .flex()
                    .flex_col()
                    .gap_2()
                    .flex_1()
                    .min_h(px(0.))
                    .child(connection)
                    .child(history)
                    .child(console),
            )
    }
}

fn empty_chart(message: &'static str) -> Div {
    div()
        .flex()
        .flex_1()
        .min_h(px(100.))
        .items_center()
        .justify_center()
        .bg(rgb(PAGE))
        .rounded_md()
        .p_4()
        .text_color(rgb(MUTED))
        .child(message)
}

fn reading_chart(
    header: &str,
    range: &str,
    start: f64,
    end: f64,
    readings: Vec<ReadingPoint>,
    previous: Option<ReadingPoint>,
) -> impl IntoElement {
    let mut line_points = Vec::with_capacity(readings.len() + usize::from(previous.is_some()));
    if let Some(point) = previous {
        line_points.push(point);
    }
    line_points.extend(readings.iter().cloned());
    let data_min = line_points
        .iter()
        .map(|point| point.value)
        .fold(f64::INFINITY, f64::min);
    let data_max = line_points
        .iter()
        .map(|point| point.value)
        .fold(f64::NEG_INFINITY, f64::max);
    // Match CharTTY's fixed CO2 / humidity scales so short windows stay readable.
    let (min, max) = if header.eq_ignore_ascii_case("CO2") {
        (400., data_max.max(1200.))
    } else if header.eq_ignore_ascii_case("humidity") {
        (0., 100.)
    } else {
        let pad = ((data_max - data_min) * 0.1).max(0.5);
        (data_min - pad, data_max + pad)
    };
    let ticks = range_seconds(range) / grid_step(range);
    let long_range = range_seconds(range) >= 86400;
    canvas(
        |_, _, _| (),
        move |bounds, (), window, cx| {
            let width = bounds.size.width.as_f32();
            let height = bounds.size.height.as_f32();
            let (left, right, top, bottom) = (58., width - 40., 14., height - 32.);
            if right <= left || bottom <= top {
                return;
            }
            let span = (max - min).max(1e-9);
            let at = |x, y| bounds.origin + point(px(x), px(y));
            let plot = |reading: &ReadingPoint| {
                let x_fraction = ((reading.timestamp - start) / (end - start)).clamp(0., 1.);
                at(
                    left + (right - left) * x_fraction as f32,
                    bottom - (bottom - top) * ((reading.value - min) / span) as f32,
                )
            };
            for index in 0..=4 {
                let fraction = index as f32 / 4.;
                let y = top + (bottom - top) * fraction;
                let mut line = PathBuilder::stroke(px(1.));
                line.move_to(at(left, y));
                line.line_to(at(right, y));
                if let Ok(line) = line.build() {
                    window.paint_path(line, rgb(BORDER));
                }
                let value = max - (max - min) * f64::from(fraction);
                let label = if max - min < 10. {
                    format!("{value:.1}")
                } else {
                    format!("{value:.0}")
                };
                chart_label(label, at(0., y - 6.), window, cx);
            }
            let ticks = ticks.min(((right - left) / 90.) as i64).max(1);
            for index in 0..=ticks {
                use chrono::TimeZone;
                let fraction = index as f64 / ticks as f64;
                let x = left + (right - left) * fraction as f32;
                let ts = start + (end - start) * fraction;
                if let Some(time) = Local.timestamp_opt(ts as i64, 0).single() {
                    let format = if long_range {
                        "%d %b %H:%M"
                    } else if end - start <= 60. {
                        "%H:%M:%S"
                    } else {
                        "%H:%M"
                    };
                    chart_label(
                        time.format(format).to_string(),
                        at(x - if long_range { 33. } else { 21. }, bottom + 8.),
                        window,
                        cx,
                    );
                }
            }
            let mut line = PathBuilder::stroke(px(2.));
            if readings.len() == 1 {
                // A single in-range sample has no segment to neighbors: draw a
                // flat line across the chart at its value so the dot sits on it.
                let y = bottom - (bottom - top) * ((readings[0].value - min) / span) as f32;
                line.move_to(at(left, y));
                line.line_to(at(right, y));
            } else {
                for (index, reading) in line_points.iter().enumerate() {
                    let position = plot(reading);
                    // Join all readings into one line, even across long gaps.
                    if index == 0 {
                        line.move_to(position);
                    } else {
                        line.line_to(position);
                    }
                }
            }
            if let Ok(line) = line.build() {
                window.paint_path(line, rgb(ACCENT));
            }
            // Dots mark in-range samples only; the lead-in point is line continuity.
            for reading in &readings {
                let position = plot(reading);
                window.paint_quad(PaintQuad {
                    bounds: Bounds {
                        origin: position - point(px(2.5), px(2.5)),
                        size: size(px(5.), px(5.)),
                    },
                    background: rgb(ACCENT).into(),
                    border_color: transparent_black(),
                    corner_radii: Corners::all(px(2.5)),
                    border_widths: Edges::all(px(0.)),
                    border_style: BorderStyle::Solid,
                });
            }
            if let Some(last) = readings.last() {
                let position = plot(last);
                window.paint_quad(PaintQuad {
                    bounds: Bounds {
                        origin: position - point(px(4.), px(4.)),
                        size: size(px(8.), px(8.)),
                    },
                    background: rgb(ACCENT).into(),
                    border_color: transparent_black(),
                    corner_radii: Corners::all(px(4.)),
                    border_widths: Edges::all(px(0.)),
                    border_style: BorderStyle::Solid,
                });
            }
        },
    )
    .w_full()
    .flex_1()
    .min_h(px(120.))
}

fn chart_label(label: String, origin: Point<Pixels>, window: &mut Window, cx: &mut App) {
    let len = label.len();
    let shaped = window.text_system().shape_line(
        label.into(),
        px(11.),
        &[TextRun {
            len,
            font: Font::default(),
            color: rgb(MUTED).into(),
            background_color: None,
            underline: None,
            strikethrough: None,
        }],
        None,
    );
    let _ = shaped.paint(origin, px(13.), TextAlign::Left, None, window, cx);
}

fn main() {
    application().run(|cx: &mut App| {
        gpui_component::init(cx);
        let view = cx.new(|cx| Co2StatsView::new(cx));
        let view2 = view.downgrade();
        cx.spawn(async move |cx| {
            loop {
                cx.background_executor()
                    .timer(Duration::from_millis(100))
                    .await;
                if view2
                    .update(cx, |this, cx| {
                        this.poll_serial(cx);
                    })
                    .is_err()
                {
                    break;
                }
            }
        })
        .detach();

        let bounds = Bounds::centered(None, size(px(900.0), px(680.0)), cx);
        cx.open_window(
            WindowOptions {
                window_bounds: Some(WindowBounds::Windowed(bounds)),
                titlebar: Some(TitlebarOptions {
                    title: Some("CO2Stats".into()),
                    ..Default::default()
                }),
                ..Default::default()
            },
            |window, cx| {
                let root_view = view.clone();
                cx.new(|cx| Root::new(root_view, window, cx))
            },
        )
        .unwrap();
        cx.activate(true);
    });
}

#[cfg(test)]
mod tests {
    #[cfg(not(windows))]
    use super::app_data_dir_from;
    use super::{
        CARD_LOG_WINDOW_SECS, Co2StatsView, LOG_DUMP_STEP_SECS, LogDumpTimes, ReadingStore,
        SerialEvent, SerialFramer, format_local_time, is_card_identity, now_secs, readings_csv,
        run_serial, trim_readings,
    };
    use std::sync::atomic::{AtomicBool, Ordering};
    use std::sync::{Arc, mpsc};
    use std::thread;
    use std::time::Duration;

    fn test_view(store: Arc<ReadingStore>) -> Co2StatsView {
        Co2StatsView {
            store,
            headers: vec![],
            prefixes: vec![],
            suffixes: vec![],
            raw_values: vec![],
            active_header: None,
            active_range: "10m".to_string(),
            serial_tx: None,
            serial_stop: Arc::new(AtomicBool::new(false)),
            serial_rx: None,
            available_ports: vec![],
            selected_port_idx: 0,
            connected: true,
            serial_schema_ready: false,
            identity_pending: false,
            identity_deadline: None,
            pending_readings: vec![],
            saved_serial_autoconnect_paused: false,
            last_autoconnect_attempt: 0.0,
            input_state: None,
            pending_submit: false,
            pending_command: None,
            expecting_log_dump: false,
            log_dump_active: false,
            log_dump_times: None,
            recovery_pending: false,
            pending_full_card_log: false,
            last_heartbeat: 0.0,
            last_refresh_check: 0.0,
            log_request_deadline: None,
            debug_lines: vec![],
            debug_visible: false,
            log_state: None,
            log_snapshot: String::new(),
            commands_visible: false,
            export_status: None,
            exporting: false,
            status_message: None,
        }
    }

    fn view_with_schema(store: &Arc<ReadingStore>) -> Co2StatsView {
        let mut view = test_view(store.clone());
        view.process_line("HEADER:");
        view.process_line("CO2,HUMIDITY,TEMPERATURE");
        view.process_line("PREFIX:");
        view.process_line("<");
        view.process_line("SUFFIX:");
        view.process_line(">");
        view
    }

    #[test]
    fn header_prefix_and_suffix_lines_set_the_serial_schema() {
        let store = Arc::new(ReadingStore::in_memory());
        let view = view_with_schema(&store);
        assert_eq!(view.headers, ["CO2", "HUMIDITY", "TEMPERATURE"]);
        assert_eq!(view.prefixes, ["<"]);
        assert_eq!(view.suffixes, [">"]);
        assert_eq!(view.raw_values.len(), 3);
        assert!(view.serial_schema_ready);
        assert_eq!(view.active_header.as_deref(), Some("CO2"));
    }

    #[test]
    fn reading_before_verification_is_saved_after_the_device_identifies() {
        let store = Arc::new(ReadingStore::in_memory());
        let mut view = view_with_schema(&store);
        view.identity_pending = true;
        view.process_line_at("636,28.7,29.4", 100.0);
        assert!(store.read_points("CO2", 0., 10_000.).is_empty());
        assert_eq!(view.pending_readings.len(), 1);

        view.process_line_at("CO2 Card Prototype 1.0", 101.0);
        assert!(!view.identity_pending);
        assert!(view.pending_readings.is_empty());
        let points = store.read_points("CO2", 0., 10_000.);
        assert_eq!(points.len(), 1);
        assert_eq!(points[0].timestamp, 100.0);
        assert_eq!(points[0].value, 636.0);
        assert_eq!(store.read_points("TEMPERATURE", 0., 10_000.)[0].value, 29.4);
        assert_eq!(view.raw_values, ["636", "28.7", "29.4"]);
    }

    #[test]
    fn reading_before_header_and_verification_is_kept_until_both_arrive() {
        let store = Arc::new(ReadingStore::in_memory());
        let mut view = test_view(store.clone());
        view.identity_pending = true;
        view.process_line_at("636,28.7,29.4", 100.0);
        assert_eq!(view.pending_readings.len(), 1);
        view.process_line("HEADER:");
        view.process_line("CO2,HUMIDITY,TEMPERATURE");
        // HEADER alone must not flush while identity is still pending.
        assert!(store.read_points("CO2", 0., 10_000.).is_empty());
        assert_eq!(view.pending_readings.len(), 1);
        view.process_line_at("CO2 Card Prototype 1.0", 101.0);
        assert!(view.pending_readings.is_empty());
        let points = store.read_points("CO2", 0., 10_000.);
        assert_eq!(points.len(), 1);
        assert_eq!(points[0].timestamp, 100.0);
        assert_eq!(points[0].value, 636.0);
        assert_eq!(view.raw_values, ["636", "28.7", "29.4"]);
    }

    #[test]
    fn reading_before_header_is_saved_and_applied_after_header() {
        let store = Arc::new(ReadingStore::in_memory());
        let mut view = test_view(store.clone());
        // Device already verified; reading arrives with the ATI reply before `?`.
        view.process_line_at("636,28.7,29.4", 100.0);
        assert_eq!(view.pending_readings.len(), 1);
        assert!(store.read_points("CO2", 0., 10_000.).is_empty());

        view.process_line("HEADER:");
        view.process_line("CO2,HUMIDITY,TEMPERATURE");
        assert!(view.pending_readings.is_empty());
        let points = store.read_points("CO2", 0., 10_000.);
        assert_eq!(points.len(), 1);
        assert_eq!(points[0].timestamp, 100.0);
        assert_eq!(points[0].value, 636.0);
        assert_eq!(
            store.read_points("TEMPERATURE", 0., 10_000.)[0].value,
            29.4
        );
        assert_eq!(view.raw_values, ["636", "28.7", "29.4"]);
    }

    #[test]
    fn reading_after_identity_before_header_updates_graph_and_top_row() {
        let store = Arc::new(ReadingStore::in_memory());
        let mut view = test_view(store.clone());
        view.identity_pending = true;
        view.process_line_at("CO2 Card Prototype 1.0", 99.0);
        assert!(!view.identity_pending);
        view.process_line_at("700,30.0,22.5", 100.0);
        assert_eq!(view.pending_readings.len(), 1);

        view.process_line("HEADER:");
        view.process_line("CO2,HUMIDITY,TEMPERATURE");
        assert!(view.pending_readings.is_empty());
        assert_eq!(store.read_points("CO2", 0., 10_000.)[0].value, 700.0);
        assert_eq!(view.raw_values, ["700", "30.0", "22.5"]);
    }

    #[test]
    fn log_dump_readings_use_recovered_times_and_stop_at_logend() {
        let store = Arc::new(ReadingStore::in_memory());
        let mut view = view_with_schema(&store);
        view.log_dump_active = true;
        view.log_dump_times = Some(LogDumpTimes::new(1_000.0, 600.0));
        view.process_line_at("500,40,21", 1_000.0);
        view.process_line_at("501,41,21.5", 1_001.0);
        view.process_line("LOGEND");
        assert!(!view.log_dump_active);
        let points = store.read_points("CO2", -1_000., 10_000.);
        assert_eq!(points.len(), 2);
        assert_eq!(points[0].timestamp, -200.0);
        assert_eq!(points[0].value, 501.0);
        assert_eq!(points[1].timestamp, 400.0);
        assert_eq!(points[1].value, 500.0);
    }

    #[test]
    fn live_readings_are_suppressed_while_recovery_is_pending() {
        let store = Arc::new(ReadingStore::in_memory());
        let mut view = view_with_schema(&store);
        view.recovery_pending = true;
        view.process_line_at("636,28.7,29.4", 100.0);
        assert!(store.read_points("CO2", 0., 10_000.).is_empty());
        assert!(view.pending_readings.is_empty());
    }

    #[test]
    fn selecting_a_range_asks_the_card_for_a_fresh_reading() {
        let store = Arc::new(ReadingStore::in_memory());
        let (tx, rx) = mpsc::channel();
        let mut view = view_with_schema(&store);
        view.serial_tx = Some(tx);
        view.select_range("10m");
        assert_eq!(view.active_range, "10m");
        assert_eq!(rx.try_recv().unwrap(), "ATI");
    }

    #[test]
    fn selecting_a_range_with_data_asks_nothing() {
        let store = Arc::new(ReadingStore::in_memory());
        let (tx, rx) = mpsc::channel();
        let mut view = view_with_schema(&store);
        view.serial_tx = Some(tx);
        store
            .add_reading_at(now_secs() - 10.0, &["CO2".to_string()], &["500".to_string()])
            .unwrap();
        view.select_range("10m");
        assert_eq!(view.active_range, "10m");
        assert!(rx.try_recv().is_err());
        // A range with no data in it asks the card.
        let empty_store = Arc::new(ReadingStore::in_memory());
        let (empty_tx, empty_rx) = mpsc::channel();
        let mut empty_view = view_with_schema(&empty_store);
        empty_view.serial_tx = Some(empty_tx);
        empty_view.select_range("10m");
        assert_eq!(empty_rx.try_recv().unwrap(), "ATI");
    }

    #[test]
    fn missing_readings_in_range_ask_the_card_for_a_reading() {
        let store = Arc::new(ReadingStore::in_memory());
        let (tx, rx) = mpsc::channel();
        let mut view = view_with_schema(&store);
        view.serial_tx = Some(tx);
        view.active_range = "10m".to_string();
        store
            .add_reading_at(100.0, &["CO2".to_string()], &["500".to_string()])
            .unwrap();
        view.maybe_request_missing_readings(10_000.0);
        assert_eq!(rx.try_recv().unwrap(), "ATI");
        // Do not flood the card with requests.
        view.maybe_request_missing_readings(10_001.0);
        assert!(rx.try_recv().is_err());
        // A reading inside the range stops the request.
        store
            .add_reading_at(10_010.0, &["CO2".to_string()], &["500".to_string()])
            .unwrap();
        view.maybe_request_missing_readings(10_010.0);
        assert!(rx.try_recv().is_err());
    }

    #[test]
    fn refresh_sends_ati_only_while_connected() {
        let store = Arc::new(ReadingStore::in_memory());
        let (tx, rx) = mpsc::channel();
        let mut view = view_with_schema(&store);
        view.serial_tx = Some(tx);
        view.request_refresh();
        assert_eq!(rx.try_recv().unwrap(), "ATI");
        assert!(rx.try_recv().is_err());

        view.connected = false;
        view.request_refresh();
        assert!(rx.try_recv().is_err());
    }

    fn add(store: &ReadingStore, ts: f64, header: &str, value: &str) {
        store
            .add_reading_at(ts, &[header.to_string()], &[value.to_string()])
            .unwrap();
    }

    #[cfg(not(windows))]
    #[test]
    fn app_data_dir_prefers_xdg_data_home() {
        assert_eq!(
            app_data_dir_from(Some("/tmp/co2stats-xdg-test".as_ref()), Some("/home/dev".as_ref())),
            std::path::PathBuf::from("/tmp/co2stats-xdg-test/co2stats")
        );
        assert_eq!(
            app_data_dir_from(None, Some("/home/dev".as_ref())),
            std::path::PathBuf::from("/home/dev/.local/share/co2stats")
        );
        assert_eq!(
            app_data_dir_from(Some("".as_ref()), Some("/home/dev".as_ref())),
            std::path::PathBuf::from("/home/dev/.local/share/co2stats")
        );
    }

    #[test]
    fn previous_point_is_the_newest_sample_just_before_the_range() {
        let store = ReadingStore::in_memory();
        add(&store, 100., "CO2", "400");
        add(&store, 500., "CO2", "450");
        add(&store, 900., "CO2", "500");
        let previous = store
            .read_previous_point("CO2", 800., LOG_DUMP_STEP_SECS)
            .unwrap();
        assert_eq!(previous.timestamp, 500.);
        assert_eq!(previous.value, 450.);
        assert!(store
            .read_previous_point("CO2", 800., 100.)
            .is_none());
    }

    #[test]
    fn readings_are_stored_with_their_times_in_order() {
        let store = ReadingStore::in_memory();
        add(&store, 30., "CO2", "500");
        add(&store, 10., "CO2", "400");
        add(&store, 20., "CO2", "450");
        let points = store.read_points("CO2", 0., 100.);
        let times: Vec<f64> = points.iter().map(|p| p.timestamp).collect();
        let values: Vec<f64> = points.iter().map(|p| p.value).collect();
        assert_eq!(times, [10., 20., 30.]);
        assert_eq!(values, [400., 450., 500.]);
        assert_eq!(store.latest_timestamp(), Some(30.));
    }

    #[test]
    fn every_header_of_one_reading_is_stored_under_the_same_time() {
        let store = ReadingStore::in_memory();
        let headers = ["CO2".to_string(), "Temp".to_string()];
        let values = ["420".to_string(), "21.5".to_string()];
        store.add_reading_at(50., &headers, &values).unwrap();
        assert_eq!(store.read_points("CO2", 50., 50.)[0].value, 420.);
        assert_eq!(store.read_points("Temp", 50., 50.)[0].value, 21.5);
    }

    #[test]
    fn card_readings_with_prefix_and_suffix_are_saved_as_numbers() {
        let store = Arc::new(ReadingStore::in_memory());
        let mut view = test_view(store.clone());
        view.identity_pending = true;
        view.process_line("HEADER:");
        view.process_line("CO2,HUMIDITY,TEMPERATURE");
        view.process_line("PREFIX:");
        view.process_line("<,,");
        view.process_line("SUFFIX:");
        view.process_line(",,>");
        view.process_line_at("CO2 Card Prototype 1.0", 101.0);
        view.process_line_at("<636,28.7,29.4>", 100.0);
        let points = store.read_points("CO2", 0., 10_000.);
        assert_eq!(points.len(), 1);
        assert_eq!(points[0].value, 636.0);
        assert_eq!(store.read_points("TEMPERATURE", 0., 10_000.)[0].value, 29.4);
        assert_eq!(view.raw_values, ["636", "28.7", "29.4"]);
    }

    #[test]
    fn read_points_include_both_bounds_and_skip_values_that_are_not_numbers() {
        let store = ReadingStore::in_memory();
        add(&store, 10., "CO2", "400");
        add(&store, 20., "CO2", "oops");
        add(&store, 30., "CO2", "500");
        let points = store.read_points("CO2", 10., 30.);
        let times: Vec<f64> = points.iter().map(|p| p.timestamp).collect();
        assert_eq!(times, [10., 30.]);
        assert!(store.read_points("CO2", 21., 29.).is_empty());
    }

    #[test]
    fn startup_shows_the_latest_saved_value_for_each_header() {
        let store = Arc::new(ReadingStore::in_memory());
        add(&store, 10., "CO2", "400");
        add(&store, 20., "CO2", "520");
        add(&store, 15., "Temp", "21.5");
        let mut view = test_view(store.clone());
        view.headers = vec!["Temp".to_string(), "CO2".to_string(), "Empty".to_string()];
        view.raw_values = vec![String::new(); 3];
        view.load_latest_values();
        assert_eq!(view.raw_values, ["21.5", "520", ""]);
    }

    #[test]
    fn erroneous_readings_are_filtered_out() {
        let store = ReadingStore::in_memory();
        add(&store, 10., "CO2", "0");
        add(&store, 20., "CO2", "520");
        add(&store, 30., "HUMIDITY", "150");
        add(&store, 40., "TEMPERATURE", "-5");
        assert_eq!(store.read_points("CO2", 0., 100.).len(), 1);
        assert_eq!(store.latest_value("CO2").as_deref(), Some("520"));
        assert!(store.read_points("HUMIDITY", 0., 100.).is_empty());
        assert_eq!(store.read_points("TEMPERATURE", 0., 100.)[0].value, -5.);

        // A live CO2 reading of 0 does not replace the top row value.
        let store = Arc::new(ReadingStore::in_memory());
        let mut view = view_with_schema(&store);
        view.process_line_at("500,40,21", 100.0);
        assert_eq!(view.raw_values[0], "500");
        view.process_line_at("0,40,21", 200.0);
        assert_eq!(view.raw_values[0], "500");
        assert_eq!(store.read_points("CO2", 0., 1_000.).len(), 1);
    }

    #[test]
    fn saved_headers_list_the_most_recently_used_first() {
        let store = ReadingStore::in_memory();
        add(&store, 10., "Temp", "21");
        add(&store, 20., "CO2", "400");
        add(&store, 30., "Temp", "22");
        assert_eq!(store.saved_headers().unwrap(), ["Temp", "CO2"]);
    }

    #[test]
    fn settings_round_trip_and_overwrite() {
        let store = ReadingStore::in_memory();
        assert_eq!(store.get_setting("last_serial_port"), None);
        store.set_setting("last_serial_port", "/dev/ttyACM0");
        store.set_setting("last_serial_port", "/dev/ttyACM1");
        assert_eq!(
            store.get_setting("last_serial_port").as_deref(),
            Some("/dev/ttyACM1")
        );
    }

    #[test]
    fn trim_keeps_only_the_newest_rows() {
        let store = ReadingStore::in_memory();
        for second in [5., 1., 3., 2., 4.] {
            add(&store, second, "CO2", "400");
        }
        trim_readings(&store.conn, 2).unwrap();
        let times: Vec<f64> = store
            .read_points("CO2", 0., 10.)
            .iter()
            .map(|p| p.timestamp)
            .collect();
        assert_eq!(times, [4., 5.]);
    }

    #[test]
    fn export_lists_every_value_in_time_order() {
        let store = ReadingStore::in_memory();
        add(&store, 20., "CO2", "450");
        add(&store, 10., "CO2", "400");
        add(&store, 20., "Temp", "21");
        assert_eq!(
            store.export_rows().unwrap(),
            [
                (10., "CO2".to_string(), "400".to_string()),
                (20., "CO2".to_string(), "450".to_string()),
                (20., "Temp".to_string(), "21".to_string()),
            ]
        );
    }

    #[test]
    fn stored_times_are_absolute_utc_seconds() {
        // Times are Unix seconds, not local wall-clock text. A timezone or DST
        // change only changes labels; it never moves or merges saved readings.
        let store = ReadingStore::in_memory();
        let first = 1_766_000_000.;
        let second = first + 3600.;
        add(&store, first, "CO2", "420");
        add(&store, second, "CO2", "430");
        let points = store.read_points("CO2", first, second);
        assert_eq!(points[0].timestamp, first);
        assert_eq!(points[1].timestamp, second);
        // The range query compares absolute time, never local wall-clock text.
        assert_eq!(store.read_points("CO2", first, first).len(), 1);
        assert_eq!(format_local_time(second).len(), 19);
    }

    #[test]
    fn connect_requests_full_card_log_only_after_identity_and_header() {
        let store = Arc::new(ReadingStore::in_memory());
        let (tx, rx) = mpsc::channel();
        let mut view = test_view(store.clone());
        view.serial_tx = Some(tx);
        view.pending_full_card_log = true;
        add(&store, now_secs(), "CO2", "500");

        // Schema alone is not enough while identity is still pending.
        view.identity_pending = true;
        view.process_line("HEADER:");
        view.process_line("CO2,HUMIDITY,TEMPERATURE");
        assert!(rx.try_recv().is_err());
        assert!(view.pending_full_card_log);

        view.process_line("CO2 Card Prototype 1.0");
        assert!(!view.identity_pending);
        assert!(!view.pending_full_card_log);
        assert_eq!(
            rx.try_recv().unwrap(),
            format!("AT+LOG={CARD_LOG_WINDOW_SECS}")
        );
        assert!(view.expecting_log_dump);
        assert!(view.recovery_pending);
    }

    #[test]
    fn request_full_card_log_dumps_everything_even_with_recent_local_data() {
        let store = Arc::new(ReadingStore::in_memory());
        let (tx, rx) = mpsc::channel();
        let mut view = view_with_schema(&store);
        view.serial_tx = Some(tx);
        add(&store, now_secs(), "CO2", "500");
        view.request_full_card_log();
        assert_eq!(
            rx.try_recv().unwrap(),
            format!("AT+LOG={CARD_LOG_WINDOW_SECS}")
        );
        assert!(view.expecting_log_dump);
        assert!(view.recovery_pending);
    }

    #[test]
    fn repeated_log_dumps_do_not_store_the_same_points_twice() {
        let store = Arc::new(ReadingStore::in_memory());
        let mut view = view_with_schema(&store);
        let start = 1_200_000.0;
        let dump =
            |view: &mut Co2StatsView, at: f64, seconds_since_latest: i64, values: [&str; 4]| {
                view.process_line_at(&format!("LOG:{seconds_since_latest}"), at);
                for value in values {
                    view.process_line_at(&format!("{value},40,20"), at + 1.0);
                }
                view.process_line("LOGEND");
            };
        dump(&mut view, start, 0, ["430", "420", "410", "400"]);
        assert_eq!(store.read_points("CO2", 0., 2_000_000.).len(), 4);
        // A second startup 70 s later reports the same newest sample as 70 s old.
        dump(&mut view, start + 70.0, 70, ["430", "420", "410", "400"]);
        assert_eq!(store.read_points("CO2", 0., 2_000_000.).len(), 4);
        // A later dump overlaps three samples and adds the newest one.
        dump(&mut view, start + 600.0, 0, ["440", "430", "420", "410"]);
        let points = store.read_points("CO2", 0., 2_000_000.);
        assert_eq!(points.len(), 5);
        assert_eq!(points.last().unwrap().timestamp, start + 600.0);
        assert_eq!(points.last().unwrap().value, 440.0);
    }

    #[test]
    fn duplicate_readings_at_the_same_time_are_ignored() {
        let store = ReadingStore::in_memory();
        add(&store, 50., "CO2", "500");
        add(&store, 50., "CO2", "500");
        assert_eq!(store.read_points("CO2", 0., 100.).len(), 1);
    }

    #[test]
    fn dumped_reading_with_same_value_within_ten_minutes_is_skipped() {
        let store = ReadingStore::in_memory();
        add(&store, 1_000., "CO2", "500");
        let headers = ["CO2".to_string()];
        // 9 minutes later: same value is a duplicate of the nearby row.
        store
            .add_dumped_readings(1_540., &headers, &["500".to_string()], 600.)
            .unwrap();
        assert_eq!(store.read_points("CO2", 0., 2_000.).len(), 1);
        // A different value is kept.
        store
            .add_dumped_readings(1_540., &headers, &["520".to_string()], 600.)
            .unwrap();
        // The same value exactly 10 minutes later is a new sample and is kept.
        store
            .add_dumped_readings(1_600., &headers, &["500".to_string()], 600.)
            .unwrap();
        let points = store.read_points("CO2", 0., 2_000.);
        assert_eq!(points.len(), 3);
        assert_eq!(points[0].timestamp, 1_000.);
        assert_eq!(points[1].timestamp, 1_540.);
        assert_eq!(points[2].timestamp, 1_600.);
    }

    #[test]
    fn full_card_log_dedupes_against_numeric_matches_already_in_the_database() {
        let store = ReadingStore::in_memory();
        // Already loaded from a previous session / live ATI reading.
        add(&store, 1_200_000., "CO2", "500");
        add(&store, 1_200_000., "HUMIDITY", "40.0");
        let headers = ["CO2".to_string(), "HUMIDITY".to_string()];
        // Same numbers, different text form, 3 minutes off the stored time.
        store
            .add_dumped_readings(
                1_200_180.,
                &headers,
                &["500.0".to_string(), "40".to_string()],
                LOG_DUMP_STEP_SECS,
            )
            .unwrap();
        assert_eq!(store.read_points("CO2", 0., 2_000_000.).len(), 1);
        assert_eq!(store.read_points("HUMIDITY", 0., 2_000_000.).len(), 1);
        // A real new sample past the 10-minute window is kept.
        store
            .add_dumped_readings(
                1_200_600.,
                &headers,
                &["500".to_string(), "41".to_string()],
                LOG_DUMP_STEP_SECS,
            )
            .unwrap();
        assert_eq!(store.read_points("CO2", 0., 2_000_000.).len(), 2);
        assert_eq!(store.read_points("HUMIDITY", 0., 2_000_000.).len(), 2);
    }

    #[test]
    fn log_dump_times_step_backward_from_newest_to_oldest() {
        let now = 1_000_000.;
        let mut times = LogDumpTimes::new(now, 1800.);
        assert_eq!(times.take(), now - 1800.);
        assert_eq!(times.take(), now - 2400.);
        assert_eq!(times.take(), now - 3000.);
        assert_eq!(times.take(), now - 3600.);
    }

    #[test]
    fn card_identity_is_only_this_model() {
        assert!(is_card_identity("CO2 Card Prototype 1.0"));
        assert!(is_card_identity("  co2 card prototype 1.0\r"));
        assert!(!is_card_identity("CO2 Card Prototype 2.0"));
        assert!(!is_card_identity("CO2 Card Prototype"));
        assert!(!is_card_identity("OK"));
        assert!(!is_card_identity("420,22"));
    }

    #[test]
    fn serial_frames_survive_partial_reads_and_split_delimiters() {
        let mut framer = SerialFramer::default();
        assert!(framer.push(b"HEA").is_empty());
        assert_eq!(framer.push(b"DER:\r"), ["HEADER:"]);
        assert_eq!(framer.push(b"\nCO2,Temp\r\n42"), ["CO2,Temp"]);
        assert_eq!(framer.push(b"0,22\n"), ["420,22"]);
    }

    #[cfg(unix)]
    #[test]
    fn serial_worker_survives_idle_periods_and_delivers_complete_lines() {
        use serialport::SerialPort;
        use std::io::{Read, Write};

        let (mut device, port) = serialport::TTYPort::pair().unwrap();
        device.set_timeout(Duration::from_secs(1)).unwrap();
        let mut port = port;
        port.set_timeout(Duration::from_millis(20)).unwrap();
        let (tx, rx) = mpsc::sync_channel(16);
        let (commands, command_rx) = mpsc::channel();
        let stop = Arc::new(AtomicBool::new(false));
        let worker_stop = stop.clone();
        let worker =
            thread::spawn(move || run_serial(Box::new(port), &worker_stop, &tx, &command_rx));

        assert!(matches!(
            rx.recv_timeout(Duration::from_millis(100)),
            Err(mpsc::RecvTimeoutError::Timeout)
        ));
        commands.send("?".into()).unwrap();
        let mut query = [0; 2];
        device.read_exact(&mut query).unwrap();
        assert_eq!(&query, b"?\n");
        device.write_all(b"42").unwrap();
        assert!(matches!(
            rx.recv_timeout(Duration::from_millis(100)),
            Err(mpsc::RecvTimeoutError::Timeout)
        ));
        device.write_all(b"0,22\r\n").unwrap();
        assert!(
            matches!(rx.recv_timeout(Duration::from_secs(1)), Ok(SerialEvent::Line(line)) if line == "420,22")
        );
        stop.store(true, Ordering::Relaxed);
        worker.join().unwrap();
    }

    #[test]
    fn oversized_serial_frame_does_not_corrupt_next_reading() {
        let mut framer = SerialFramer::default();
        assert!(framer.push(&[b'x'; 16385]).is_empty());
        assert_eq!(framer.push(b"x\n420\n"), ["420"]);
    }

    #[test]
    fn csv_export_preserves_sparse_columns_and_quotes_fields() {
        let output = readings_csv(vec![
            (10., "CO2".into(), "420".into()),
            (10., "Name, unit".into(), "a\"b".into()),
            (20., "Name, unit".into(), "second\nline".into()),
        ]);
        assert_eq!(
            output,
            format!(
                "local_time,CO2,\"Name, unit\"\n{},420,\"a\"\"b\"\n{},,\"second\nline\"\n",
                format_local_time(10.),
                format_local_time(20.)
            )
        );
    }
}
