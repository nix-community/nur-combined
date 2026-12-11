use std::{
    env, fs,
    hint::black_box,
    io::{self, Write},
    path::Path,
    time::Instant,
};

fn main() {
    let mut args = env::args().skip(1);
    let mode = args.next().expect("expected --loop, --batch, or --stdout");
    let options = grass::Options::default();
    match mode.as_str() {
        "--loop" => {
            let iterations: usize = args.next().unwrap().parse().unwrap();
            let source = fs::read_to_string(args.next().unwrap()).unwrap();
            // The generated file only loads built-ins. Read once, compile once
            // before timing and retain the last CSS just as sasso --loop does.
            black_box(grass::from_string(source.as_str(), &options).unwrap());
            let mut last = String::new();
            let start = Instant::now();
            for _ in 0..iterations {
                last = grass::from_string(source.as_str(), &options).unwrap();
            }
            let ms = start.elapsed().as_secs_f64() * 1000.0 / iterations as f64;
            eprintln!("{ms:.3} ms/compile");
            black_box(last);
        }
        "--batch" => {
            let destination = args.next().unwrap();
            for path in args {
                let css = grass::from_path(&path, &options).unwrap();
                let outfile = Path::new(&destination)
                    .join(Path::new(&path).file_name().unwrap())
                    .with_extension("css");
                fs::write(outfile, css).unwrap();
            }
        }
        "--stdout" => {
            let path = args.next().unwrap();
            let css = grass::from_path(path, &options).unwrap();
            io::stdout().lock().write_all(css.as_bytes()).unwrap();
        }
        _ => panic!("unknown mode"),
    }
}
