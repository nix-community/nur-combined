use std::io::{BufRead, BufReader};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, mpsc};
use std::thread;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use gpui::prelude::*;
use gpui::*;
use gpui_component::input::{Input, InputEvent, InputState};
use gpui_component::{ActiveTheme, Root};
use gpui_platform::application;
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

    fn close(&self) {
        // connection closes on drop
    }
}

fn now_secs() -> f64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs_f64()
}

// ---------- app ----------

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
    // input
    input_state: Option<Entity<InputState>>,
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
    // chart canvas data cache
}

impl CharttyView {
    fn new(cx: &mut Context<Self>) -> Self {
        let app_dir = std::env::var("HOME")
            .map(|h| std::path::PathBuf::from(h).join(".local/share/co2stats"))
            .unwrap_or_else(|_| std::path::PathBuf::from("."));
        std::fs::create_dir_all(&app_dir).ok();
        let store = Arc::new(ReadingStore::new(&app_dir.join("co2stats_readings.sqlite3")));
        let last_port = store.get_setting("last_serial_port").unwrap_or_default();
        let input_state = None;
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
            input_state,
            pending_command: None,
            expecting_log_dump: false,
            log_dump_active: false,
            log_dump_next_ts: None,
            recovery_pending: false,
            last_heartbeat: now_secs(),
            log_request_deadline: None,
            debug_lines: vec![],
        };
        v.refresh_ports();
        if !last_port.is_empty() {
            // try select
            for (i, (_, dev)) in v.available_ports.iter().enumerate() {
                if dev == &last_port {
                    v.selected_port_idx = i;
                }
            }
        }
        // poll serial
        // handled via cx.set_interval in render? We'll set up in main after creation.
        v
    }

    fn refresh_ports(&mut self) {
        self.available_ports.clear();
        if let Ok(ports) = serialport::available_ports() {
            for p in ports {
                let label = p.port_name.clone();
                self.available_ports.push((label.clone(), p.port_name));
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
            Err(_) => return,
        };
        self.serial_stop.store(false, Ordering::SeqCst);
        *self.serial_port.lock().unwrap() = Some(port);
        self.connected = true;
        self.store.set_setting("last_serial_port", &device);

        // spawn thread
        let serial_port = self.serial_port.clone();
        let stop = self.serial_stop.clone();
        let (tx, rx) = mpsc::channel::<String>();
        self.serial_rx = Some(rx);
        let _gen = 0u64;
        let handle = thread::spawn(move || {
            // get port clone? We share Arc<Mutex<Option<port>>>. Read via lock.
            loop {
                if stop.load(Ordering::SeqCst) {
                    break;
                }
                // read
                let mut buf = [0u8; 4096];
                let n = {
                    let mut guard = serial_port.lock().unwrap();
                    if let Some(p) = guard.as_mut() {
                        p.read(&mut buf).unwrap_or(0)
                    } else {
                        0
                    }
                };
                if n == 0 {
                    thread::sleep(Duration::from_millis(50));
                    continue;
                }
                let text = String::from_utf8_lossy(&buf[..n]).to_string();
                for line in text.lines() {
                    let l = line.trim_end_matches('\r').to_string();
                    if !l.trim().is_empty() {
                        let _ = tx.send(l);
                    }
                }
            }
            let _ = _gen;
        });
        self.serial_thread = Some(handle);

        // send ? and request log
        self.send_serial("?");
        let latest = self.store.latest_timestamp();
        let secs = if latest.is_none() {
            3 * 24 * 3600
        } else {
            let s = now_secs() - latest.unwrap();
            if s <= 600.0 {
                // skip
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
        let mut guard = self.serial_port.lock().unwrap();
        if let Some(p) = guard.as_mut() {
            let _ = p.write_all(format!("{}\n", cmd).as_bytes());
            let _ = p.flush();
        }
        self.debug_lines.push(format!("> {}", cmd));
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
                .filter(|s| {
                    if self.pending_command.as_deref() == Some("HEADER") {
                        !s.is_empty() || true
                    } else {
                        true
                    }
                })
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
                // create tiles handled by render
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
                    // suppressed
                } else if self.headers.is_empty() {
                    // ignored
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
            self.log_dump_next_ts = Some(self.log_dump_next_ts.unwrap() - 600.0);
            return;
        }
        let values: Vec<String> = raw.split(',').map(|s| s.to_string()).collect();
        self.store
            .add_reading_at(self.log_dump_next_ts.unwrap(), &self.headers, &values);
        self.log_dump_next_ts = Some(self.log_dump_next_ts.unwrap() - 600.0);
        self.log_request_deadline = Some(now_secs() + 20.0);
    }

    fn poll_serial(&mut self) {
        let mut lines = Vec::new();
        if let Some(rx) = &self.serial_rx {
            while let Ok(line) = rx.try_recv() {
                lines.push(line);
            }
        }
        for line in lines {
            self.debug_lines.push(format!("< {}", line));
            if self.debug_lines.len() > 1000 {
                self.debug_lines.drain(0..500);
            }
            self.process_line(&line);
        }
        // heartbeat
        let now = now_secs();
        let gap = now - self.last_heartbeat;
        self.last_heartbeat = now;
        if self.connected && gap > 60.0 {
            self.debug_lines.push(format!("! Wake gap {}s", gap as i64));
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
        let text = self.input_state.as_ref().map(|is| is.read(cx).value().to_string()).unwrap_or_default();
        let t = text.trim().to_string();
        if t.is_empty() {
            return;
        }
        if t.to_lowercase() == "debug" {
            // ignore
            if let Some(is) = &self.input_state {
                is.update(cx, |s, cx| { s.set_value("", window, cx); });
            }
            return;
        }
        if t.to_uppercase().starts_with("AT+") && !self.connected {
            // messagebox not available; just notify
            return;
        }
        if self.connected {
            self.send_serial(&t);
        } else {
            self.process_line(&t);
        }
        if let Some(is) = &self.input_state {
            is.update(cx, |s, cx| { s.set_value("", window, cx); });
        }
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
}

// placeholder helper since disconnect called outside? We'll inline notify in render via cx? 
fn cx_notify_placeholder() {}

// Implement Render
impl Render for CharttyView {
    fn render(&mut self, window: &mut Window, cx: &mut Context<Self>) -> impl IntoElement {
        self.poll_serial();
        let entity = cx.entity().clone();

        // top-level container
        let mut root = div()
            .size_full()
            .flex()
            .flex_col()
            .bg(rgb(0xd4d0c8))
            .text_color(rgb(0x000000));

        // tile grid
        let mut tile_grid = div().flex().flex_wrap().gap_2().p_2();
        for (i, h) in self.headers.iter().take(4).enumerate() {
            let val = self.raw_values.get(i).cloned().unwrap_or_default();
            let pref = self.prefixes.get(i).cloned().unwrap_or_default();
            let suff = self.suffixes.get(i).cloned().unwrap_or_default();
            let label = format!("{}{}{}", pref, val, suff);
            let header = h.clone();
            let entity2 = entity.clone();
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
                    .child(div().text_size(px(20.0)).child(h.clone()))
                    .child(div().text_size(px(40.0)).text_color(rgb(0x0a246a)).child(label)),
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
                    ),
            );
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

            // chart canvas
            let store = self.store.clone();
            let active_header = active.clone();
            let range = self.active_range.clone();
            let canvas_el = canvas(
                |_bounds, _window, _cx| (),
                move |bounds, _state, window, _cx| {
                    // background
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
                        return;
                    }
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
                    // grid horizontal
                    for i in 0..=4 {
                        let y = pad_t + (ph / 4.0) * i as f32;
                        let mut pb = PathBuilder::stroke(px(1.0));
                        pb.move_to(point(px(pad_l), px(y)));
                        pb.line_to(point(px(w - pad_r), px(y)));
                        if let Ok(path) = pb.build() {
                            window.paint_path(path, rgb(0x008000));
                        }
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
                            pb.move_to(point(px(x as f32), px(y as f32)));
                            first = false;
                        } else {
                            pb.line_to(point(px(x as f32), px(y as f32)));
                        }
                    }
                    if let Ok(path) = pb.build() {
                        window.paint_path(path, rgb(0x00ff00));
                    }
                },
            )
            .w_full()
            .h(px(300.0));

            detail = detail.child(canvas_el);
            root = root.child(detail);
        }

        // ensure input state
        if self.input_state.is_none() {
            self.input_state = Some(cx.new(|cx| InputState::new(window, cx)));
        }
        // bottom bar
        let entity_input = entity.clone();
        let mut bottom = div()
            .flex()
            .items_center()
            .gap_2()
            .p_2()
            .border_t_1()
            .border_color(rgb(0x808080));
        // input
        if let Some(is) = &self.input_state {
            bottom = bottom.child(
                div().flex_1().child(Input::new(is).w_full()),
            );
        }
        // send button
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
        // port selector display
        let port_label = if self.available_ports.is_empty() {
            "No ports".to_string()
        } else {
            self.available_ports[self.selected_port_idx].0.clone()
        };
        bottom = bottom.child(div().text_size(px(12.0)).child(port_label));
        // refresh ports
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
        // connect/disconnect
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
                            this.disconnect_serial(cx);
                        } else {
                            this.connect_serial(cx);
                        }
                    });
                })
                .child(if connected { "Disconnect" } else { "Connect" }),
        );
        // cycle port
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

        root = root.child(bottom);

        // subscribe to input enter
        // done via cx.subscribe in new? We'll add below not here.

        root
    }
}

// Need helper to notify from methods; we used cx param. disconnect_serial takes no cx in above; fix signature.
// We'll adjust: make disconnect_serial accept cx.

fn main() {
    application().run(|cx: &mut App| {
        gpui_component::init(cx);
        let view = cx.new(|cx| CharttyView::new(cx));
        // poll timer
        let view2 = view.clone();
        cx.spawn(async move |cx| {
            loop {
                cx.background_executor().timer(Duration::from_millis(100)).await;
                let _ = view2.update(cx, |this, cx| {
                    this.poll_serial();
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
