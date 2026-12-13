use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, mpsc};
use std::thread;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use gpui::prelude::*;
use gpui::*;
use gpui_component::input::{Input, InputEvent, InputState};
use gpui_component::scroll::ScrollableElement;
use gpui_component::Root;
use gpui_platform::application;
use chrono::Local;
use rusqlite::{Connection, params};
use serialport::SerialPort;

// ---------- data store ----------

#[derive(Clone)]
struct ReadingPoint {
    timestamp: f64,
    value: f64,
}

struct ReadingStore {
    conn: Connection,
}

impl ReadingStore {
    fn new(path: &std::path::Path) -> Self {
        let conn = Connection::open(path).expect("open db");
        conn.execute_batch(
            "CREATE TABLE IF NOT EXISTS readings (id INTEGER PRIMARY KEY AUTOINCREMENT, timestamp REAL NOT NULL, header TEXT NOT NULL, value TEXT);
             CREATE INDEX IF NOT EXISTS idx_readings_header_time ON readings(header, timestamp);
             CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT);",
        )
        .expect("schema");
        Self { conn }
    }

    fn add_reading(&self, headers: &[String], values: &[String]) {
        self.add_reading_at(now_secs(), headers, values);
    }

    fn add_reading_at(&self, ts: f64, headers: &[String], values: &[String]) {
        let tx = self.conn.unchecked_transaction().unwrap();
        for (i, h) in headers.iter().enumerate() {
            let v = values.get(i).cloned();
            tx.execute(
                "INSERT INTO readings(timestamp, header, value) VALUES (?1, ?2, ?3)",
                params![ts, h, v],
            )
            .ok();
        }
        tx.commit().ok();
        // prune
        let count: i64 = self
            .conn
            .query_row("SELECT COUNT(*) FROM readings", [], |r| r.get(0))
            .unwrap_or(0);
        if count > 100_000 {
            let del = count - 100_000;
            self.conn
                .execute(
                    "DELETE FROM readings WHERE id IN (SELECT id FROM readings ORDER BY timestamp ASC LIMIT ?1)",
                    params![del],
                )
                .ok();
        }
    }

    fn latest_timestamp(&self) -> Option<f64> {
        self.conn
            .query_row("SELECT MAX(timestamp) FROM readings", [], |r| r.get(0))
            .ok()
    }

    fn read_points(&self, header: &str, start: f64, end: f64) -> Vec<ReadingPoint> {
        let mut stmt = self
            .conn
            .prepare("SELECT timestamp, value FROM readings WHERE header=?1 AND timestamp>=?2 AND timestamp<=?3 ORDER BY timestamp ASC")
            .unwrap();
        let rows = stmt
            .query_map(params![header, start, end], |r| {
                Ok((r.get::<_, f64>(0)?, r.get::<_, Option<String>>(1)?))
            })
            .unwrap();
        let mut out = Vec::new();
        for row in rows.flatten() {
            if let Ok(v) = row.1.unwrap_or_default().parse::<f64>() {
                out.push(ReadingPoint {
                    timestamp: row.0,
                    value: v,
                });
            }
        }
        out
    }

    fn read_previous(&self, header: &str, start: f64, max_age: i64) -> Option<ReadingPoint> {
        let mut stmt = self
            .conn
            .prepare("SELECT timestamp, value FROM readings WHERE header=?1 AND timestamp<?2 AND timestamp>=?3 ORDER BY timestamp DESC")
            .unwrap();
        let mut rows = stmt
            .query(params![header, start, start - max_age as f64])
            .unwrap();
        if let Ok(Some(r)) = rows.next() {
            let ts: f64 = r.get(0).unwrap_or(0.0);
            let raw: Option<String> = r.get(1).ok();
            if let Some(v) = raw.and_then(|s| s.parse::<f64>().ok()) {
                return Some(ReadingPoint {
                    timestamp: ts,
                    value: v,
                });
            }
        }
        None
    }

    fn get_setting(&self, key: &str) -> Option<String> {
        self.conn
            .query_row("SELECT value FROM settings WHERE key=?1", params![key], |r| {
                r.get(0)
            })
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

    fn export_rows(&self) -> Vec<(f64, String, String)> {
        let mut stmt = self
            .conn
            .prepare("SELECT timestamp, header, value FROM readings ORDER BY timestamp ASC, id ASC")
            .unwrap();
        let rows = stmt
            .query_map([], |r| {
                Ok((
                    r.get::<_, f64>(0)?,
                    r.get::<_, String>(1)?,
                    r.get::<_, Option<String>>(2)?.unwrap_or_default(),
                ))
            })
            .unwrap();
        rows.flatten().collect()
    }

}

fn now_secs() -> f64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs_f64()
}

// ---------- constants ----------

const RANGES: [&str; 7] = ["1m", "10m", "30m", "1h", "8h", "1d", "3d"];
fn range_seconds(r: &str) -> i64 {
    match r {
        "1m" => 60,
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
        "1m" => 15,
        "10m" => 120,
        "30m" => 300,
        "1h" => 900,
        "8h" => 7200,
        "1d" => 21600,
        "3d" => 43200,
        _ => 120,
    }
}

const CARD_COMMANDS: [(&str, &str); 9] = [
    ("AT+LED=ON", "Enable the CO2 status LEDs."),
    ("AT+LED=OFF", "Disable the CO2 status LEDs."),
    ("AT+RED=2000", "Set the red LED threshold to 2000 ppm."),
    ("AT+YELLOW=1000", "Set the yellow LED threshold to 1000 ppm."),
    ("AT+CHIRP=1200", "Sound two chirps each minute while CO2 is at least 1200 ppm."),
    ("AT+CHIRP=0", "Disable the CO2 sound alert."),
    ("AT+FREQ=1000", "Set the alert-chirp frequency and play a preview immediately. Valid range: 100-10000 Hz; default: 1000 Hz."),
    ("AT+TEMP=C", "Report temperatures in degrees Celsius."),
    ("AT+TEMP=F", "Report temperatures in degrees Fahrenheit."),
];

// ---------- app ----------

struct CharttyView {
    store: Arc<ReadingStore>,
    headers: Vec<String>,
    prefixes: Vec<String>,
    suffixes: Vec<String>,
    raw_values: Vec<String>,
    active_header: Option<String>,
    active_range: String,
    // serial
    serial_port: Arc<Mutex<Option<Box<dyn SerialPort + Send>>>>,
    serial_stop: Arc<AtomicBool>,
    serial_thread: Option<thread::JoinHandle<()>>,
    serial_rx: Option<mpsc::Receiver<String>>,
    available_ports: Vec<(String, String)>, // label, device
    selected_port_idx: usize,
    connected: bool,
    saved_serial_autoconnect_paused: bool,
    last_autoconnect_attempt: f64,
    // input
    input_state: Option<Entity<InputState>>,
    pending_submit: bool,
    // pending
    pending_command: Option<String>,
    expecting_log_dump: bool,
    log_dump_active: bool,
    log_dump_next_ts: Option<f64>,
    recovery_pending: bool,
    last_heartbeat: f64,
    log_request_deadline: Option<f64>,
    // debug
    debug_lines: Vec<String>,
    debug_visible: bool,
    // commands
    commands_visible: bool,
    // dialout
    dialout_warning: bool,
    dialout_message: Option<String>,
    // export
    export_status: Option<String>,
    // misc
    status_message: Option<String>,
}

impl CharttyView {
    fn new(_cx: &mut Context<Self>) -> Self {
        let app_dir = std::env::var("HOME")
            .map(|h| std::path::PathBuf::from(h).join(".local/share/co2stats"))
            .unwrap_or_else(|_| std::path::PathBuf::from("."));
        std::fs::create_dir_all(&app_dir).ok();
        let store = Arc::new(ReadingStore::new(&app_dir.join("co2stats_readings.sqlite3")));
        let last_port = store.get_setting("last_serial_port").unwrap_or_default();
        let mut v = Self {
            store,
            headers: vec![],
            prefixes: vec![],
            suffixes: vec![],
            raw_values: vec![],
            active_header: None,
            active_range: "10m".to_string(),
            serial_port: Arc::new(Mutex::new(None)),
            serial_stop: Arc::new(AtomicBool::new(false)),
            serial_thread: None,
            serial_rx: None,
            available_ports: vec![],
            selected_port_idx: 0,
            connected: false,
            saved_serial_autoconnect_paused: false,
            last_autoconnect_attempt: 0.0,
            input_state: None,
            pending_submit: false,
            pending_command: None,
            expecting_log_dump: false,
            log_dump_active: false,
            log_dump_next_ts: None,
            recovery_pending: false,
            last_heartbeat: now_secs(),
            log_request_deadline: None,
            debug_lines: vec![],
            debug_visible: false,
            commands_visible: false,
            dialout_warning: false,
            dialout_message: None,
            export_status: None,
            status_message: None,
        };
        v.refresh_ports();
        if !last_port.is_empty() {
            for (i, (_, dev)) in v.available_ports.iter().enumerate() {
                if dev == &last_port {
                    v.selected_port_idx = i;
                }
            }
        }
        // dialout check
        v.check_dialout();
        v
    }

    fn log(&mut self, line: &str) {
        let entry = format!("{} {}", timestamp_now(), line);
        self.debug_lines.push(entry);
        if self.debug_lines.len() > 1000 {
            self.debug_lines.drain(0..500);
        }
    }

    fn check_dialout(&mut self) {
        if !cfg!(target_os = "linux") {
            return;
        }
        // check if in dialout group
        let out = std::process::Command::new("id").arg("-Gn").output();
        let groups = out
            .map(|o| String::from_utf8_lossy(&o.stdout).to_string())
            .unwrap_or_default();
        if groups.split_whitespace().any(|g| g == "dialout") {
            return;
        }
        // only warn if serial support present
        self.dialout_warning = true;
    }

    fn attempt_dialout(&mut self) {
        let username = std::env::var("USER").unwrap_or_default();
        if username.is_empty() {
            self.dialout_message = Some("Could not determine username".to_string());
            return;
        }
        // try pkexec
        if which("pkexec") {
            let r = std::process::Command::new("pkexec")
                .args(["usermod", "-a", "-G", "dialout", &username])
                .status();
            if r.map(|s| s.success()).unwrap_or(false) {
                self.dialout_message = Some("Added to dialout. Please reboot.".to_string());
                self.dialout_warning = false;
                return;
            }
        }
        let cmd = format!("sudo usermod -a -G dialout {}", username);
        // try to launch a terminal running the command
        let terms = ["xterm", "gnome-terminal", "konsole", "alacritty", "kitty", "terminator", "tilix", "lxterminal"];
        let mut launched = false;
        for term in terms {
            if !which(term) {
                continue;
            }
            let variants: [&[&str]; 3] = [
                &["-e", "sh", "-c", &cmd],
                &["--", "sh", "-c", &cmd],
                &["sh", "-c", &cmd],
            ];
            for v in variants {
                if std::process::Command::new(term)
                    .args(v)
                    .spawn()
                    .is_ok()
                {
                    launched = true;
                    break;
                }
            }
            if launched {
                break;
            }
        }
        if launched {
            self.dialout_message = Some(format!(
                "Opened a terminal. Run the command, then reboot. Command: {}",
                cmd
            ));
        } else {
            self.dialout_message = Some(format!(
                "No terminal found. Run in a terminal then reboot: {}",
                cmd
            ));
        }
    }

    fn refresh_ports(&mut self) {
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
        if self.selected_port_idx >= self.available_ports.len() {
            self.selected_port_idx = 0;
        }
    }

    fn selected_port_device(&self) -> Option<String> {
        let (_, dev) = &self.available_ports[self.selected_port_idx];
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
        let port = match serialport::new(&device, 9600).timeout(Duration::from_millis(200)).open() {
            Ok(p) => p,
            Err(e) => {
                self.log(&format!("! Connect failed: {}", e));
                return;
            }
        };
        self.serial_stop.store(false, Ordering::SeqCst);
        *self.serial_port.lock().unwrap() = Some(port);
        self.connected = true;
        self.saved_serial_autoconnect_paused = false;
        self.store.set_setting("last_serial_port", &device);

        let serial_port = self.serial_port.clone();
        let stop = self.serial_stop.clone();
        let (tx, rx) = mpsc::channel::<String>();
        self.serial_rx = Some(rx);
        let handle = thread::spawn(move || {
            loop {
                if stop.load(Ordering::SeqCst) {
                    break;
                }
                let mut buf = [0u8; 4096];
                let read_res = {
                    let mut guard = serial_port.lock().unwrap();
                    if let Some(p) = guard.as_mut() {
                        p.read(&mut buf)
                    } else {
                        break;
                    }
                };
                match read_res {
                    Ok(0) => {
                        thread::sleep(Duration::from_millis(50));
                        continue;
                    }
                    Ok(n) => {
                        let text = String::from_utf8_lossy(&buf[..n]).to_string();
                        for line in text.lines() {
                            let l = line.trim_end_matches('\r').to_string();
                            if !l.trim().is_empty() {
                                let _ = tx.send(l);
                            }
                        }
                    }
                    Err(e) => {
                        if !stop.load(Ordering::SeqCst) {
                            let _ = tx.send(format!("__SERIAL_ERROR__ {}", e));
                        }
                        break;
                    }
                }
            }
            if !stop.load(Ordering::SeqCst) {
                let _ = tx.send("__SERIAL_CLOSED__".to_string());
            }
        });
        self.serial_thread = Some(handle);

        self.send_serial("?");
        let latest = self.store.latest_timestamp();
        let secs = if latest.is_none() {
            3 * 24 * 3600
        } else {
            let s = now_secs() - latest.unwrap();
            if s <= 600.0 {
                0
            } else {
                s as i64
            }
        };
        if secs > 0 {
            self.start_log_recovery(secs);
        }
        cx.notify();
    }

    fn disconnect_serial(&mut self, cx: &mut Context<Self>) {
        self.serial_stop.store(true, Ordering::SeqCst);
        if let Some(h) = self.serial_thread.take() {
            let _ = h.join();
        }
        *self.serial_port.lock().unwrap() = None;
        self.connected = false;
        self.expecting_log_dump = false;
        self.log_dump_active = false;
        self.log_dump_next_ts = None;
        self.recovery_pending = false;
        self.log_request_deadline = None;
        cx.notify();
    }

    fn send_serial(&mut self, cmd: &str) {
        {
            let mut guard = self.serial_port.lock().unwrap();
            if let Some(p) = guard.as_mut() {
                let _ = p.write_all(format!("{}\n", cmd).as_bytes());
                let _ = p.flush();
            }
        }
        self.log(&format!("> {}", cmd));
    }

    fn start_log_recovery(&mut self, secs: i64) {
        if !self.connected {
            return;
        }
        self.expecting_log_dump = true;
        self.recovery_pending = true;
        self.log_request_deadline = Some(now_secs() + 20.0);
        self.send_serial(&format!("AT+LOG={}", secs));
    }

    fn process_line(&mut self, raw: &str) {
        let cmd = raw.trim().to_uppercase();
        if cmd == "OK" {
            return;
        }
        if cmd == "LOGEND" || cmd == "ENDLOG" {
            self.expecting_log_dump = false;
            self.log_dump_active = false;
            self.log_dump_next_ts = None;
            self.recovery_pending = false;
            self.log_request_deadline = None;
            return;
        }
        if cmd.starts_with("LOG:") {
            let secs: i64 = cmd.split(':').nth(1).and_then(|s| s.parse().ok()).unwrap_or(0);
            self.expecting_log_dump = false;
            self.log_dump_active = true;
            self.log_dump_next_ts = Some(now_secs() - secs as f64);
            self.log_request_deadline = Some(now_secs() + 20.0);
            return;
        }
        if self.log_dump_active {
            self.store_log_dump_line(raw);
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
            raw.split(',')
                .map(|s| s.trim().to_string())
                .collect::<Vec<_>>()
                .into_iter()
                .collect()
        };
        let values = if self.pending_command.as_deref() == Some("HEADER") {
            values.into_iter().filter(|s| !s.is_empty()).collect()
        } else {
            values
        };

        match self.pending_command.as_deref() {
            Some("HEADER") => {
                self.headers = values.clone();
                self.raw_values = vec![String::new(); values.len()];
                self.pending_command = None;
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
                if self.recovery_pending || self.expecting_log_dump {
                    self.log(&format!("! Suppressed live reading during log recovery: {}", raw));
                } else if self.headers.is_empty() {
                    self.log(&format!("! Ignored reading before HEADER: {}", raw));
                } else {
                    for (i, v) in values.iter().enumerate() {
                        if i < self.raw_values.len() {
                            self.raw_values[i] = v.clone();
                        }
                    }
                    self.store.add_reading(&self.headers, &values);
                }
            }
        }
    }

    fn store_log_dump_line(&mut self, raw: &str) {
        if self.log_dump_next_ts.is_none() {
            return;
        }
        if self.headers.is_empty() {
            self.log(&format!("! Ignored log reading before HEADER: {}", raw));
            self.log_dump_next_ts = Some(self.log_dump_next_ts.unwrap() - 600.0);
            return;
        }
        let values: Vec<String> = raw.split(',').map(|s| s.to_string()).collect();
        self.store
            .add_reading_at(self.log_dump_next_ts.unwrap(), &self.headers, &values);
        self.log_dump_next_ts = Some(self.log_dump_next_ts.unwrap() - 600.0);
        self.log_request_deadline = Some(now_secs() + 20.0);
    }

    fn poll_serial(&mut self, cx: &mut Context<Self>) {
        // autoconnect retry
        if !self.connected && !self.saved_serial_autoconnect_paused {
            let last_port = self.store.get_setting("last_serial_port").unwrap_or_default();
            if !last_port.is_empty() {
                let now = now_secs();
                if now - self.last_autoconnect_attempt > 5.0 {
                    self.last_autoconnect_attempt = now;
                    // find index
                    for (i, (_, dev)) in self.available_ports.iter().enumerate() {
                        if dev == &last_port {
                            self.selected_port_idx = i;
                            break;
                        }
                    }
                    if self.selected_port_device().is_some() {
                        self.connect_serial(cx);
                    }
                }
            }
        }

        let mut lines = Vec::new();
        if let Some(rx) = &self.serial_rx {
            while let Ok(line) = rx.try_recv() {
                lines.push(line);
            }
        }
        for line in lines {
            if line == "__SERIAL_CLOSED__" {
                if !self.serial_stop.load(Ordering::SeqCst) && self.connected {
                    self.log("! Serial closed");
                    self.disconnect_serial(cx);
                }
                continue;
            }
            if line.starts_with("__SERIAL_ERROR__") {
                self.log(&format!("! Serial error: {}", line));
                if self.connected {
                    self.disconnect_serial(cx);
                }
                continue;
            }
            self.log(&format!("< {}", line));
            self.process_line(&line);
        }
        // heartbeat
        let now = now_secs();
        let gap = now - self.last_heartbeat;
        self.last_heartbeat = now;
        if self.connected && gap > 60.0 {
            self.log(&format!("! Wake gap {}s", gap as i64));
            self.start_log_recovery(gap as i64);
        }
        if (self.expecting_log_dump || self.log_dump_active || self.recovery_pending)
            && self.log_request_deadline.map(|d| now > d).unwrap_or(false)
        {
            self.expecting_log_dump = false;
            self.log_dump_active = false;
            self.log_dump_next_ts = None;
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
            self.status_message = Some("Connect your CO2 card first; card commands cannot be sent in keyboard mode.".to_string());
            if let Some(is) = &self.input_state {
                is.update(cx, |s, cx| {
                    s.set_value("", window, cx);
                });
            }
            cx.notify();
            return;
        }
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

    fn show_detail(&mut self, header: String) {
        self.active_header = Some(header);
    }

    fn hide_detail(&mut self) {
        self.active_header = None;
    }

    fn set_range(&mut self, r: String) {
        self.active_range = r;
    }

    fn do_export(&mut self) {
        let rows = self.store.export_rows();
        if rows.is_empty() {
            self.export_status = Some("No readings found to export.".to_string());
            return;
        }
        // group
        let mut headers: Vec<String> = Vec::new();
        let mut order: Vec<f64> = Vec::new();
        let mut grouped: Vec<(f64, Vec<(String, String)>)> = Vec::new();
        for (ts, header, value) in &rows {
            if !headers.contains(header) {
                headers.push(header.clone());
            }
            if !order.contains(ts) {
                order.push(*ts);
                grouped.push((*ts, Vec::new()));
            }
            let idx = order.iter().position(|x| *x == *ts).unwrap();
            grouped[idx].1.push((header.clone(), value.clone()));
        }
        // convert grouped values to map-like lookup
        let grouped: Vec<(f64, std::collections::HashMap<String, String>)> = grouped
            .into_iter()
            .map(|(ts, vals)| {
                let mut m = std::collections::HashMap::new();
                for (h, v) in vals {
                    m.insert(h, v);
                }
                (ts, m)
            })
            .collect();
        let timestamp = time_format_now();
        let filename = format!("co2stats_export_{}.csv", timestamp);
        let path = match rfd::FileDialog::new()
            .set_file_name(&filename)
            .add_filter("CSV files", &["csv"])
            .save_file()
        {
            Some(p) => p,
            None => {
                self.export_status = Some("Export cancelled.".to_string());
                return;
            }
        };
        let mut out = String::new();
        // header row
        out.push_str("local_time");
        for h in &headers {
            out.push(',');
            out.push_str(h);
        }
        out.push('\n');
        for (ts, vals) in &grouped {
            let local = format_local_time(*ts);
            out.push_str(&local);
            for h in &headers {
                out.push(',');
                out.push_str(vals.get(h).cloned().unwrap_or_default().as_str());
            }
            out.push('\n');
        }
        match std::fs::write(&path, out) {
            Ok(_) => {
                self.export_status = Some(format!("CSV saved: {}", path.display()));
            }
            Err(e) => {
                self.export_status = Some(format!("Export failed: {}", e));
            }
        }
    }

}

fn timestamp_now() -> String {
    // simple HH:MM:SS
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs();
    // convert to local-ish (UTC) time
    let secs = now % 86400;
    let h = secs / 3600;
    let m = (secs % 3600) / 60;
    let s = secs % 60;
    format!("{:02}:{:02}:{:02}", h, m, s)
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

fn which(cmd: &str) -> bool {
    std::process::Command::new("sh")
        .arg("-c")
        .arg(format!("command -v {} >/dev/null 2>&1", cmd))
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn format_serial_port(p: &serialport::SerialPortInfo) -> String {
    let mut parts = vec![p.port_name.clone()];
    match &p.port_type {
        serialport::SerialPortType::UsbPort(info) => {
            if let Some(m) = &info.manufacturer {
                if !m.is_empty() {
                    parts.push(m.clone());
                }
            }
            if let Some(prod) = &info.product {
                if !prod.is_empty() && !parts.contains(prod) {
                    parts.push(prod.clone());
                }
            }
        }
        _ => {}
    }
    parts.join(" - ")
}

impl Render for CharttyView {
    fn render(&mut self, window: &mut Window, cx: &mut Context<Self>) -> impl IntoElement {
        self.poll_serial(cx);
        let entity = cx.entity().clone();
        if self.pending_submit {
            self.pending_submit = false;
            self.handle_input_submit(window, cx);
        }

        // input state
        if self.input_state.is_none() {
            let is = cx.new(|cx| InputState::new(window, cx));
            let entity_sub = entity.clone();
            cx.subscribe(&is, move |_this, _input, event: &InputEvent, cx| {
                if matches!(event, InputEvent::PressEnter { .. }) {
                    entity_sub.update(cx, |this, cx| {
                        this.pending_submit = true;
                        cx.notify();
                    });
                }
            })
            .detach();
            self.input_state = Some(is);
        }

        let mut root = div()
            .size_full()
            .flex()
            .flex_col()
            .bg(rgb(0xd4d0c8))
            .text_color(rgb(0x000000));

        // dialout banner
        if self.dialout_warning {
            let entity_d = entity.clone();
            root = root.child(
                div()
                    .px_2()
                    .py_1()
                    .bg(rgb(0xffcccc))
                    .text_color(rgb(0x000000))
                    .flex()
                    .items_center()
                    .gap_2()
                    .child("Not in dialout group; serial may fail.")
                    .child(
                        div()
                            .px_2()
                            .py_1()
                            .border_1()
                            .border_color(rgb(0x808080))
                            .cursor_pointer()
                            .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                                entity_d.update(cx, |this, _cx| this.attempt_dialout());
                            })
                            .child("Add to dialout"),
                    ),
            );
        }
        if let Some(msg) = self.dialout_message.clone() {
            root = root.child(div().px_2().py_1().child(msg));
        }

        // tile grid
        let mut tile_grid = div().flex().flex_wrap().gap_2().p_2();
        for (i, h) in self.headers.iter().take(4).enumerate() {
            let val = self.raw_values.get(i).cloned().unwrap_or_default();
            let pref = self.prefixes.get(i).cloned().unwrap_or_default();
            let suff = self.suffixes.get(i).cloned().unwrap_or_default();
            let label = format!("{}{}{}", pref, val, suff);
            let header = h.clone();
            let entity2 = entity.clone();
            // font size based on length
            let font_size = if label.len() > 6 {
                24.0
            } else if label.len() > 4 {
                32.0
            } else if label.len() > 2 {
                40.0
            } else {
                48.0
            };
            tile_grid = tile_grid.child(
                div()
                    .flex_1()
                    .min_w(px(120.0))
                    .h(px(120.0))
                    .border_1()
                    .border_color(rgb(0x808080))
                    .bg(rgb(0xd4d0c8))
                    .flex()
                    .flex_col()
                    .items_center()
                    .justify_center()
                    .cursor_pointer()
                    .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                        entity2.update(cx, |this, _cx| this.show_detail(header.clone()));
                    })
                    .child(div().text_size(px(18.0)).child(h.clone()))
                    .child(
                        div()
                            .text_size(px(font_size))
                            .text_color(rgb(0x0a246a))
                            .child(label),
                    ),
            );
        }
        root = root.child(tile_grid);

        // detail view
        if let Some(active) = self.active_header.clone() {
            let mut detail = div()
                .absolute()
                .top_0()
                .left_0()
                .size_full()
                .flex()
                .flex_col()
                .bg(rgb(0xd4d0c8))
                .p_4();
            // title bar
            let entity_back = entity.clone();
            detail = detail.child(
                div()
                    .flex()
                    .items_center()
                    .gap_2()
                    .mb_2()
                    .child(
                        div()
                            .px_3()
                            .py_2()
                            .border_1()
                            .border_color(rgb(0x808080))
                            .cursor_pointer()
                            .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                                entity_back.update(cx, |this, _cx| this.hide_detail());
                            })
                            .child("< BACK"),
                    )
                    .child(
                        div()
                            .flex_1()
                            .px_3()
                            .py_2()
                            .bg(rgb(0x0a246a))
                            .text_color(rgb(0xffffff))
                            .text_size(px(24.0))
                            .child(active.clone()),
                    )
                    .child({
                        let entity_exp = entity.clone();
                        div()
                            .px_3()
                            .py_2()
                            .border_1()
                            .border_color(rgb(0x808080))
                            .cursor_pointer()
                            .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                                entity_exp.update(cx, |this, _cx| this.do_export());
                            })
                            .child("Export")
                    }),
            );
            if let Some(es) = self.export_status.clone() {
                detail = detail.child(div().text_size(px(12.0)).mb_1().child(es));
            }
            // range buttons
            let mut range_row = div().flex().gap_1().mb_2();
            for r in RANGES.iter() {
                let rstr = r.to_string();
                let entity_r = entity.clone();
                let active_r = self.active_range.clone();
                let is_active = active_r == rstr;
                range_row = range_row.child(
                    div()
                        .px_2()
                        .py_1()
                        .border_1()
                        .border_color(rgb(0x808080))
                        .bg(if is_active {
                            rgb(0x0a246a)
                        } else {
                            rgb(0xd4d0c8)
                        })
                        .text_color(if is_active {
                            rgb(0xffffff)
                        } else {
                            rgb(0x000000)
                        })
                        .cursor_pointer()
                        .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                            entity_r.update(cx, |this, _cx| this.set_range(rstr.clone()));
                        })
                        .child(r.to_string()),
                );
            }
            detail = detail.child(range_row);

            // check data
            let store = self.store.clone();
            let active_header = active.clone();
            let range = self.active_range.clone();
            let range_end = now_secs();
            let range_start = range_end - range_seconds(&range) as f64;
            let points = store.read_points(&active_header, range_start, range_end);
            let prev = store.read_previous(&active_header, range_start, 600);
            let mut draw = Vec::new();
            if let Some(p) = prev {
                draw.push(p);
            }
            draw.extend(points.clone());

            if draw.len() < 2 {
                detail = detail.child(
                    div()
                        .w_full()
                        .h(px(300.0))
                        .flex()
                        .items_center()
                        .justify_center()
                        .bg(rgb(0x000000))
                        .text_color(rgb(0x00ff00))
                        .child("No chart data"),
                );
            } else {
                let canvas_el = canvas(
                    |_bounds, _window, _cx| (),
                    move |bounds, _state, window, cx| {
                        window.paint_quad(PaintQuad {
                            bounds,
                            background: rgb(0x000000).into(),
                            border_color: transparent_black(),
                            corner_radii: Corners::all(px(0.0)),
                            border_widths: Edges::all(px(0.0)),
                            border_style: BorderStyle::Solid,
                        });
                        let w = bounds.size.width.as_f32();
                        let h = bounds.size.height.as_f32();
                        let pad_l = 82.0f32;
                        let pad_r = 142.0f32;
                        let pad_t = 20.0f32;
                        let pad_b = 38.0f32;
                        let pw = w - pad_l - pad_r;
                        let ph = h - pad_t - pad_b;
                        let data_min = draw.iter().map(|p| p.value).fold(f64::INFINITY, f64::min);
                        let data_max = draw.iter().map(|p| p.value).fold(f64::NEG_INFINITY, f64::max);
                        let (min_v, max_v) = if active_header.to_uppercase() == "CO2" {
                            (400.0, data_max.max(1200.0))
                        } else if active_header.to_uppercase() == "HUMIDITY" {
                            (0.0, 100.0)
                        } else {
                            (data_min, data_max)
                        };
                        let vr = (max_v - min_v).max(1.0);
                        let tr = (range_end - range_start).max(1.0);
                        // horizontal grid + y labels
                        for i in 0..=4 {
                            let y = pad_t + (ph / 4.0) * i as f32;
                            let mut pb = PathBuilder::stroke(px(1.0));
                            pb.move_to(point(px(pad_l), px(y)));
                            pb.line_to(point(px(w - pad_r), px(y)));
                            if let Ok(path) = pb.build() {
                                window.paint_path(path, rgb(0x008000));
                            }
                            let val = max_v - (max_v - min_v) * (i as f64 / 4.0);
                            let label = format!("{:.0}", val);
                            let shaped = window.text_system().shape_line(
                                gpui::SharedString::from(label.clone()),
                                px(10.0),
                                &[gpui::TextRun {
                                    len: label.len(),
                                    font: gpui::Font::default(),
                                    color: rgb(0x00ff00).into(),
                                    background_color: None,
                                    underline: None,
                                    strikethrough: None,
                                }],
                                None,
                            );
                            let _ = shaped.paint(point(px(4.0), px(y - 6.0)), px(12.0), gpui::TextAlign::Left, None, window, cx);
                        }
                        // vertical grid + x labels
                        let vdivs = (range_seconds(&range) / grid_step(&range)).max(1) as i32;
                        for i in 0..=vdivs {
                            let x = pad_l + (pw / vdivs as f32) * i as f32;
                            let mut pb = PathBuilder::stroke(px(1.0));
                            pb.move_to(point(px(x), px(pad_t)));
                            pb.line_to(point(px(x), px(h - pad_b)));
                            if let Ok(path) = pb.build() {
                                window.paint_path(path, rgb(0x008000));
                            }
                            let ts = range_start + (range_end - range_start) * (i as f64 / vdivs as f64);
                            let label = format_local_time(ts);
                            let shaped = window.text_system().shape_line(
                                gpui::SharedString::from(label.clone()),
                                px(9.0),
                                &[gpui::TextRun {
                                    len: label.len(),
                                    font: gpui::Font::default(),
                                    color: rgb(0x00ff00).into(),
                                    background_color: None,
                                    underline: None,
                                    strikethrough: None,
                                }],
                                None,
                            );
                            let _ = shaped.paint(point(px(x - 20.0), px(h - pad_b + 4.0)), px(11.0), gpui::TextAlign::Left, None, window, cx);
                        }
                        // polyline
                        let mut pb = PathBuilder::stroke(px(2.0));
                        let mut first = true;
                        for p in &draw {
                            let x = pad_l + (((p.timestamp - range_start) / tr) * pw as f64) as f32;
                            let y = h - pad_b - (((p.value - min_v) / vr) * ph as f64) as f32;
                            let x = x.clamp(pad_l, w - pad_r);
                            let y = y.clamp(pad_t, h - pad_b);
                            if first {
                                pb.move_to(point(px(x), px(y)));
                                first = false;
                            } else {
                                pb.line_to(point(px(x), px(y)));
                            }
                        }
                        if let Ok(path) = pb.build() {
                            window.paint_path(path, rgb(0x00ff00));
                        }
                        // last point marker
                        if let Some(last) = draw.last() {
                            let x = (pad_l + (((last.timestamp - range_start) / tr) * pw as f64) as f32)
                                .clamp(pad_l, w - pad_r);
                            let y = (h - pad_b - (((last.value - min_v) / vr) * ph as f64) as f32)
                                .clamp(pad_t, h - pad_b);
                            // oval approximated as small quad? Use path circle
                            // draw a small cross-ish marker via rect quad
                            window.paint_quad(PaintQuad {
                                bounds: Bounds {
                                    origin: point(px(x - 4.0), px(y - 4.0)),
                                    size: size(px(8.0), px(8.0)),
                                },
                                background: rgb(0x000000).into(),
                                border_color: rgb(0x00ff00).into(),
                                corner_radii: Corners::all(px(4.0)),
                                border_widths: Edges::all(px(2.0)),
                                border_style: BorderStyle::Solid,
                            });
                        }
                    },
                )
                .w_full()
                .h(px(300.0));
                detail = detail.child(canvas_el);
            }

            root = root.child(detail);
        }

        // commands window (overlay)
        if self.commands_visible {
            root = root.child(
                div()
                    .absolute()
                    .top(px(60.0))
                    .left(px(60.0))
                    .w(px(500.0))
                    .h(px(400.0))
                    .flex()
                    .flex_col()
                    .bg(rgb(0xd4d0c8))
                    .border_1()
                    .border_color(rgb(0x808080))
                    .p_2()
                    .child(
                        div()
                            .flex()
                            .justify_between()
                            .mb_2()
                            .child(div().text_size(px(16.0)).child("CO2 Card Commands"))
                            .child({
                                let e = entity.clone();
                                div()
                                    .px_2()
                                    .py_1()
                                    .border_1()
                                    .border_color(rgb(0x808080))
                                    .cursor_pointer()
                                    .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                                        e.update(cx, |this, _cx| this.commands_visible = false);
                                    })
                                    .child("Close")
                            }),
                    )
                    .child(
                        div().text_size(px(11.0)).mb_2().child(
                            "Select a command to see what it does. Use Command places it in the textbox.",
                        ),
                    )
                    .child({
                        let mut list = div().flex().flex_col().gap_1().overflow_y_scrollbar();
                        for (_idx, (cmd, desc)) in CARD_COMMANDS.iter().enumerate() {
                            let cmd_s = cmd.to_string();
                            let desc_s = desc.to_string();
                            let e = entity.clone();
                            let click_cmd = cmd_s.clone();
                            list = list.child(
                                div()
                                    .flex()
                                    .gap_2()
                                    .p_1()
                                    .border_1()
                                    .border_color(rgb(0x808080))
                                    .cursor_pointer()
                                    .on_mouse_down(MouseButton::Left, move |_ev, w, cx| {
                                        let cmd = click_cmd.clone();
                                        e.update(cx, |this, cx2| {
                                            if let Some(is) = &this.input_state {
                                                is.update(cx2, |s, cx3| {
                                                    s.set_value(cmd.clone(), w, cx3);
                                                });
                                            }
                                            this.commands_visible = false;
                                        });
                                    })
                                    .child(div().w(px(160.0)).text_size(px(12.0)).child(cmd_s.clone()))
                                    .child(div().flex_1().text_size(px(11.0)).child(desc_s)),
                            );
                        }
                        list
                    })
                    .child({
                        let e = entity.clone();
                        div()
                            .mt_2()
                            .px_2()
                            .py_1()
                            .border_1()
                            .border_color(rgb(0x808080))
                            .cursor_pointer()
                            .on_mouse_down(MouseButton::Left, move |_ev, w, cx| {
                                // Use selected command? We'll just close.
                                e.update(cx, |this, _cx| this.commands_visible = false);
                                let _ = w;
                            })
                            .child("Close")
                    }),
            );
        }

        // debug window (overlay)
        if self.debug_visible {
            let mut dbg = div()
                .absolute()
                .bottom(px(80.0))
                .left(px(20.0))
                .w(px(600.0))
                .h(px(260.0))
                .flex()
                .flex_col()
                .bg(rgb(0xffffff))
                .border_1()
                .border_color(rgb(0x808080))
                .p_2();
            dbg = dbg.child(
                div()
                    .flex()
                    .justify_between()
                    .mb_1()
                    .child(div().text_size(px(14.0)).child("Serial Debug"))
                    .child({
                        let e = entity.clone();
                        div()
                            .px_2()
                            .py_1()
                            .border_1()
                            .border_color(rgb(0x808080))
                            .cursor_pointer()
                            .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                                e.update(cx, |this, _cx| this.debug_visible = false);
                            })
                            .child("Close")
                    }),
            );
            let mut lines_box = div()
                .flex_1()
                .overflow_y_scrollbar()
                .bg(rgb(0xffffff))
                .text_color(rgb(0x000000))
                .text_size(px(11.0));
            for l in self.debug_lines.iter().rev().take(80).rev() {
                lines_box = lines_box.child(div().child(l.clone()));
            }
            dbg = dbg.child(lines_box);
            root = root.child(dbg);
        }

        // ensure input state (already created above)
        if self.input_state.is_none() {
            self.input_state = Some(cx.new(|cx| InputState::new(window, cx)));
        }
        // bottom bar
        let mut bottom = div()
            .flex()
            .items_center()
            .gap_2()
            .p_2()
            .border_t_1()
            .border_color(rgb(0x808080));
        if let Some(is) = &self.input_state {
            bottom = bottom.child(div().flex_1().child(Input::new(is).w_full()));
        }
        let entity_send = entity.clone();
        bottom = bottom.child(
            div()
                .px_3()
                .py_2()
                .border_1()
                .border_color(rgb(0x808080))
                .cursor_pointer()
                .on_mouse_down(MouseButton::Left, move |_ev, w, cx| {
                    entity_send.update(cx, |this, cx| this.handle_input_submit(w, cx));
                })
                .child("Send"),
        );
        // commands button
        let entity_cmd = entity.clone();
        bottom = bottom.child(
            div()
                .px_3()
                .py_2()
                .border_1()
                .border_color(rgb(0x808080))
                .cursor_pointer()
                .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                    entity_cmd.update(cx, |this, _cx| this.commands_visible = !this.commands_visible);
                })
                .child("Commands"),
        );
        // debug button
        let entity_dbg = entity.clone();
        bottom = bottom.child(
            div()
                .px_3()
                .py_2()
                .border_1()
                .border_color(rgb(0x808080))
                .cursor_pointer()
                .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                    entity_dbg.update(cx, |this, _cx| this.debug_visible = !this.debug_visible);
                })
                .child("Debug"),
        );
        let port_label = if self.available_ports.is_empty() {
            "No ports".to_string()
        } else {
            self.available_ports[self.selected_port_idx].0.clone()
        };
        bottom = bottom.child(div().text_size(px(11.0)).child(port_label));
        let entity_ref = entity.clone();
        bottom = bottom.child(
            div()
                .px_3()
                .py_2()
                .border_1()
                .border_color(rgb(0x808080))
                .cursor_pointer()
                .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                    entity_ref.update(cx, |this, _cx| this.refresh_ports());
                })
                .child("Refresh"),
        );
        let entity_conn = entity.clone();
        let connected = self.connected;
        bottom = bottom.child(
            div()
                .px_3()
                .py_2()
                .border_1()
                .border_color(rgb(0x808080))
                .cursor_pointer()
                .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                    entity_conn.update(cx, |this, cx| {
                        if this.connected {
                            this.saved_serial_autoconnect_paused = true;
                            this.disconnect_serial(cx);
                        } else {
                            this.connect_serial(cx);
                        }
                    });
                })
                .child(if connected { "Disconnect" } else { "Connect" }),
        );
        let entity_cyc = entity.clone();
        bottom = bottom.child(
            div()
                .px_3()
                .py_2()
                .border_1()
                .border_color(rgb(0x808080))
                .cursor_pointer()
                .on_mouse_down(MouseButton::Left, move |_ev, _w, cx| {
                    entity_cyc.update(cx, |this, _cx| {
                        if !this.available_ports.is_empty() {
                            this.selected_port_idx =
                                (this.selected_port_idx + 1) % this.available_ports.len();
                        }
                    });
                })
                .child("Next port"),
        );

        if let Some(sm) = self.status_message.clone() {
            bottom = bottom.child(div().text_size(px(11.0)).child(sm));
        }

        root = root.child(bottom);

        root
    }
}

// subscribe Enter handling: we subscribed but didn't call. The Send button works. 
// To support Enter key, we rely on gpui Input's default? We'll leave button.

fn main() {
    application().run(|cx: &mut App| {
        gpui_component::init(cx);
        let view = cx.new(|cx| CharttyView::new(cx));
        let view2 = view.clone();
        cx.spawn(async move |cx| {
            loop {
                cx.background_executor().timer(Duration::from_millis(100)).await;
                let _ = view2.update(cx, |this, cx| {
                    this.poll_serial(cx);
                    cx.notify();
                });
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
