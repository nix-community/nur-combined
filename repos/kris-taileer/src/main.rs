use std::collections::BTreeSet;
use std::fs;
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::process::ExitCode;

use clap::Parser;
use unpaxer::{AnalysisOptions, Limits, Options, Report, Status, run_analysis};

const MIB: u64 = 1024 * 1024;

#[derive(Parser)]
#[command(version, about)]
struct Args {
    #[arg(help = "Local binary, archive, or compression stream")]
    input: PathBuf,

    #[arg(
        short,
        long,
        help = "New directory for extracted artifacts and report.json"
    )]
    output: PathBuf,

    #[arg(long, help = "Also print the complete JSON report to standard output")]
    json: bool,

    #[arg(
        short,
        long,
        conflicts_with = "json",
        help = "Print every finding and its details"
    )]
    verbose: bool,

    #[arg(long, help = "Use built-in parsers and decoders exclusively")]
    native_only: bool,

    #[arg(
        long,
        help = "Search bit planes, image text, spectrograms and Morse signals"
    )]
    stego: bool,

    #[arg(
        long,
        conflicts_with = "stego",
        help = "Apply a JSON pixel LSB recipe to a PNG or BMP"
    )]
    lsb_recipe: Option<PathBuf>,

    #[arg(
        long,
        conflicts_with = "native_only",
        help = "Include Binwalk 3 signature observations"
    )]
    binwalk: bool,

    #[arg(long, default_value_t = Limits::default().max_depth, help = "Maximum number of transformations from the original input")]
    max_depth: usize,

    #[arg(
        long,
        help = "Combined scan budget in bytes (default scales with input size)"
    )]
    max_scan_bytes: Option<u64>,

    #[arg(
        long,
        help = "Combined decoder input budget in bytes (default scales with input size)"
    )]
    max_decoder_input_bytes: Option<u64>,

    #[arg(
        long,
        help = "Combined decompressed byte budget (default scales with input size)"
    )]
    max_output_bytes: Option<u64>,

    #[arg(long, default_value_t = Limits::default().max_outputs, help = "Maximum number of stored output files")]
    max_outputs: usize,

    #[arg(long, default_value_t = Limits::default().max_candidates, help = "Combined extraction candidate and archive entry limits, each bounded by this value")]
    max_candidates: usize,

    #[arg(long, help = "Time budget in seconds (default scales with input size)")]
    max_seconds: Option<u64>,
}

fn main() -> ExitCode {
    match execute(Args::parse()) {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("unpaxer: {error}");
            ExitCode::FAILURE
        }
    }
}

fn execute(args: Args) -> io::Result<()> {
    let input = fs::metadata(&args.input)?;
    if !input.is_file() {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "input must be a regular file",
        ));
    }
    let size = input.len();
    let defaults = Limits::default();
    if size >= 64 * MIB {
        eprintln!(
            "unpaxer: large input ({:.1} MiB). Extraction may take a while.",
            size as f64 / MIB as f64
        );
    }
    let limits = Limits {
        max_depth: args.max_depth,
        max_scan_bytes: args
            .max_scan_bytes
            .unwrap_or_else(|| defaults.max_scan_bytes.max(size.saturating_mul(3))),
        max_decoder_input_bytes: args
            .max_decoder_input_bytes
            .unwrap_or_else(|| defaults.max_decoder_input_bytes.max(size.saturating_mul(4))),
        max_output_bytes: args
            .max_output_bytes
            .unwrap_or_else(|| defaults.max_output_bytes.max(size.saturating_mul(4))),
        max_outputs: args.max_outputs,
        max_candidates: args.max_candidates,
        max_seconds: args.max_seconds.unwrap_or_else(|| {
            defaults
                .max_seconds
                .max(size.div_ceil(16 * MIB).saturating_mul(2))
        }),
    };
    let recipe = args
        .lsb_recipe
        .map(|path| {
            use std::io::Read;
            let mut bytes = Vec::new();
            fs::File::open(path)?.take(8193).read_to_end(&mut bytes)?;
            if bytes.len() > 8192 {
                return Err(io::Error::new(
                    io::ErrorKind::InvalidInput,
                    "LSB recipe exceeds 8 KiB",
                ));
            }
            serde_json::from_slice(&bytes).map_err(io::Error::other)
        })
        .transpose()?;
    let report = run_analysis(
        &args.input,
        &args.output,
        limits,
        Options {
            native_only: args.native_only,
        },
        AnalysisOptions {
            stego: args.stego,
            lsb_recipe: recipe.as_ref(),
            binwalk: args.binwalk,
        },
    )?;
    let mut stdout = io::BufWriter::new(io::stdout().lock());
    if args.json {
        serde_json::to_writer_pretty(&mut stdout, &report)?;
        writeln!(stdout)?;
    } else {
        if args.verbose {
            print_findings(&mut stdout, &report)?;
        }
        print_summary(&mut stdout, &report, &args.output)?;
    }
    stdout.flush()
}

fn print_summary(stdout: &mut impl Write, report: &Report, directory: &Path) -> io::Result<()> {
    let files = report.artifacts.len().saturating_sub(1);
    let depth = report
        .artifacts
        .iter()
        .map(|artifact| artifact.depth)
        .max()
        .unwrap_or(0);
    let mut warnings = BTreeSet::new();
    for finding in &report.findings {
        let label = match finding.status {
            Status::Limited => "Limit reached",
            Status::Unsupported => "Unsupported",
            Status::Rejected => "Rejected",
            Status::Partial => "Partial",
            Status::Complete | Status::Heuristic => continue,
        };
        warnings.insert((
            finding.detail.is_none(),
            label,
            finding.format,
            finding.detail.as_deref(),
        ));
    }
    if files != 0 {
        let noun = if files == 1 { "file" } else { "files" };
        writeln!(stdout, "Extracted {files} {noun} · depth {depth}.")?;
    } else if report.findings.is_empty() {
        writeln!(stdout, "No supported wrapper found.")?;
    } else {
        writeln!(stdout, "No files extracted.")?;
    }
    for item in report
        .findings
        .iter()
        .filter(|f| f.status == Status::Heuristic && f.output.is_some())
        .take(12)
    {
        if let Some(detail) = &item.detail {
            writeln!(
                stdout,
                "Candidate · #{} · {} · {}",
                item.source,
                item.format,
                detail.escape_default()
            )?;
        }
    }
    for (_, label, format, detail) in warnings.iter().take(3) {
        write!(stdout, "{label} · {format}")?;
        if let Some(detail) = detail {
            write!(stdout, " · {detail}")?;
        }
        writeln!(stdout)?;
    }
    if warnings.len() > 3 {
        writeln!(
            stdout,
            "{} more issue(s) in the report.",
            warnings.len() - 3
        )?;
    }
    writeln!(
        stdout,
        "Report: {}",
        directory.join("report.json").display()
    )
}

fn print_findings(mut stdout: impl Write, report: &Report) -> io::Result<()> {
    for finding in &report.findings {
        write!(
            stdout,
            "#{} +0x{:x} {} {:?}",
            finding.source, finding.offset, finding.format, finding.status
        )?;
        if let Some(name) = &finding.name {
            write!(stdout, " {name:?}")?;
        }
        if let Some(output) = finding.output {
            if let Some(path) = &report.artifacts[output].path {
                write!(stdout, " -> #{output} {path}")?;
            } else {
                write!(stdout, " -> #{output} (input)")?;
            }
        }
        if let Some(repair) = &finding.repair {
            write!(
                stdout,
                " [inferred {} -> {}]",
                repair.before_hex, repair.after_hex
            )?;
        }
        if let Some(detail) = &finding.detail {
            write!(stdout, " ({detail})")?;
        }
        writeln!(stdout)?;
        if let Some(wrp) = &finding.wrp {
            writeln!(
                stdout,
                "  WRP1 v{}  {} frames  payload {} bytes  version {}  flags 0x{:x}  type 0x{:x}  counter 0x{:x}",
                wrp.container_version,
                wrp.frames,
                wrp.count,
                wrp.version,
                wrp.flags,
                wrp.kind,
                wrp.counter
            )?;
        }
        if let Some(fixups) = &finding.pe_fixups {
            writeln!(
                stdout,
                "  Rebuilt {} branch targets, {} imports across {} modules, {} relocations",
                fixups.branch_targets,
                fixups.import_thunks,
                fixups.import_modules,
                fixups.relocations
            )?;
        }
    }
    for comparison in &report.pe_comparisons {
        writeln!(
            stdout,
            "PE #{} -> #{}  {} -> {} bytes ({:+})  entry RVA 0x{:x} -> 0x{:x}",
            comparison.source,
            comparison.output,
            comparison.source_size,
            comparison.output_size,
            comparison.size_delta,
            comparison.packed_entry_rva,
            comparison.unpacked_entry_rva
        )?;
        writeln!(
            stdout,
            "  Sections {:?} -> {:?}",
            comparison.packed_sections, comparison.unpacked_sections
        )?;
    }
    Ok(())
}
