mod archive;
mod binwalk;
mod codec;
mod compound;
mod disk;
mod executable;
mod fat;
mod filesystem;
mod fit;
mod hexdump;
mod image;
mod inno;
mod jpeg;
mod macho;
mod media;
mod mime;
mod nrv;
mod pdf;
mod pe_resource;
mod range;
mod report;
mod rpm;
mod sandbox;
mod scan;
mod seven_cli;
mod sparse;
mod squashfs;
mod stego;
mod tar;
mod text_layers;
mod upx;
mod upx_pe;
mod upx_rebuild;
mod visual;
mod wrp;
mod zip;
mod zstd_seekable;

use std::collections::{BTreeMap, HashMap};
use std::fs::{self, File, OpenOptions};
use std::io::{self, BufWriter, Read, Seek, SeekFrom, Write};
use std::path::Path;
use std::time::{Duration, Instant};

use codec::{Codec, Decoded, Output};
use executable::{Kind, PackedPe};
pub use executable::{PeDirectory, PeImage, PeSection};
pub use report::{
    Artifact, DecoderAttempt, Finding, ImageInfo, JpegImage, PeComparison, Repair, Report, Span,
    Status, StegoInfo,
};
use serde::Serialize;
use sha2::{Digest, Sha256};
pub use stego::LsbRecipe;
pub use upx_pe::{UpxHeader, UpxPayload, UpxPeSection};
pub use upx_rebuild::PeFixups;
pub use wrp::{WrpLayer, WrpMetadata};

#[derive(Clone, Copy, Debug, Serialize)]
pub struct Limits {
    pub max_depth: usize,
    pub max_scan_bytes: u64,
    pub max_decoder_input_bytes: u64,
    pub max_output_bytes: u64,
    pub max_outputs: usize,
    pub max_candidates: usize,
    pub max_seconds: u64,
}

impl Default for Limits {
    fn default() -> Self {
        Self {
            max_depth: 8,
            max_scan_bytes: 512 * 1024 * 1024,
            max_decoder_input_bytes: 1024 * 1024 * 1024,
            max_output_bytes: 1024 * 1024 * 1024,
            max_outputs: 1024,
            max_candidates: 4096,
            max_seconds: 60,
        }
    }
}

#[derive(Clone, Copy, Debug, Default, Serialize)]
pub struct Options {
    pub native_only: bool,
}

const OUTPUT_FILE_COUNT_LIMIT: &str = "output file count budget";

struct Budget {
    started: Instant,
    duration: Duration,
    scan_left: u64,
    decoder_left: u64,
    output_left: u64,
    candidates_left: usize,
    entries_left: usize,
}

impl Budget {
    fn check_time(&self) -> Result<(), Problem> {
        if self.started.elapsed() >= self.duration {
            return Err(Problem::Limited("time budget"));
        }
        Ok(())
    }

    fn charge_entry(&mut self) -> Result<(), Problem> {
        self.entries_left = self
            .entries_left
            .checked_sub(1)
            .ok_or(Problem::Limited("archive entry count budget"))?;
        Ok(())
    }

    fn charge_candidate(&mut self) -> Result<(), Problem> {
        self.candidates_left = self
            .candidates_left
            .checked_sub(1)
            .ok_or(Problem::Limited("candidate count budget"))?;
        Ok(())
    }
}

enum Problem {
    Invalid(String),
    Unsupported(String),
    Limited(&'static str),
    Io(io::Error),
}

impl From<io::Error> for Problem {
    fn from(error: io::Error) -> Self {
        Self::Io(error)
    }
}

fn invalid(message: impl Into<String>) -> Problem {
    Problem::Invalid(message.into())
}

impl Finding {
    fn failed(&mut self, error: Problem) -> io::Result<()> {
        let (status, detail) = match error {
            Problem::Invalid(detail) => (Status::Rejected, detail),
            Problem::Unsupported(detail) => (Status::Unsupported, detail),
            Problem::Limited(detail) => (Status::Limited, detail.into()),
            Problem::Io(error) if error.kind() == io::ErrorKind::UnexpectedEof => {
                (Status::Rejected, "unexpected end of input".into())
            }
            Problem::Io(error) => return Err(error),
        };
        self.status = status;
        self.detail = Some(detail);
        Ok(())
    }
}

struct ExtractionJob {
    candidate: scan::Candidate,
    zip: Option<zip::Header>,
    zstd: Option<zstd_seekable::Table>,
}

enum NativeSelection<'a> {
    All,
    Files,
    Listed(&'a mut BTreeMap<String, u64>),
}

impl ExtractionJob {
    fn start(&self) -> u64 {
        self.zip
            .map(|header| header.start)
            .or_else(|| self.zstd.as_ref().map(|table| table.span.offset))
            .unwrap_or(self.candidate.offset)
    }
}

#[derive(Default)]
struct Coverage {
    data: BTreeMap<u64, u64>,
    demux: BTreeMap<u64, u64>,
    mime: BTreeMap<u64, u64>,
    macho: BTreeMap<u64, u64>,
    zip_headers: std::collections::HashSet<u64>,
    tar_headers: std::collections::HashSet<u64>,
    root_jpeg_end: Option<u64>,
}

impl Coverage {
    fn is_root_jpeg_suffix(&self, kind: image::Kind, span: Span) -> bool {
        matches!(kind, image::Kind::Jpeg)
            && span.offset != 0
            && self.root_jpeg_end == Some(span.offset + span.length)
    }

    fn covers(&self, start: u64, last: u64) -> bool {
        self.data
            .range(..=start)
            .next_back()
            .is_some_and(|(_, &end)| last < end)
    }

    fn retain_output(&mut self, finding: &Finding) {
        if finding.output.is_some()
            && let Some(span) = finding.span
            && span.length != 0
        {
            cover(&mut self.data, span);
        }
    }
}

struct Engine<'a> {
    directory: &'a Path,
    budget: Budget,
    report: Report,
    by_hash: HashMap<String, usize>,
    remuxed_media: std::collections::HashSet<usize>,
    visual_calls: usize,
}

pub fn run(input_path: &Path, directory: &Path, limits: Limits) -> io::Result<Report> {
    run_with_options(input_path, directory, limits, Options::default())
}

pub fn run_with_options(
    input_path: &Path,
    directory: &Path,
    limits: Limits,
    options: Options,
) -> io::Result<Report> {
    run_with_stego(input_path, directory, limits, options, false)
}

pub fn run_with_stego(
    input_path: &Path,
    directory: &Path,
    limits: Limits,
    options: Options,
    stego_analysis: bool,
) -> io::Result<Report> {
    run_analysis(
        input_path,
        directory,
        limits,
        options,
        AnalysisOptions {
            stego: stego_analysis,
            ..AnalysisOptions::default()
        },
    )
}

#[derive(Default)]
pub struct AnalysisOptions<'a> {
    pub stego: bool,
    pub lsb_recipe: Option<&'a LsbRecipe>,
    pub binwalk: bool,
}

pub fn run_analysis(
    input_path: &Path,
    directory: &Path,
    limits: Limits,
    options: Options,
    analysis: AnalysisOptions<'_>,
) -> io::Result<Report> {
    if let Some(recipe) = analysis.lsb_recipe {
        recipe.validate()?;
    }
    if options.native_only && analysis.binwalk {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "binwalk requires external tool access",
        ));
    }
    if !fs::metadata(input_path)?.is_file() {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "input must be a regular file",
        ));
    }
    let mut input = File::open(input_path)?;
    let size = input.metadata()?.len();
    let started = Instant::now();
    fs::create_dir(directory)?;

    let mut engine = Engine {
        directory,
        budget: Budget {
            started,
            duration: Duration::from_secs(limits.max_seconds),
            scan_left: limits.max_scan_bytes,
            decoder_left: limits.max_decoder_input_bytes,
            output_left: limits.max_output_bytes,
            candidates_left: limits.max_candidates,
            entries_left: limits.max_candidates,
        },
        report: Report {
            schema_version: 1,
            engine_version: env!("CARGO_PKG_VERSION"),
            limits,
            options,
            stego_analysis: analysis.stego,
            artifacts: vec![Artifact {
                id: 0,
                path: None,
                sha256: None,
                size,
                depth: 0,
                pe: None,
            }],
            findings: Vec::new(),
            scanned_bytes: 0,
            decoder_input_bytes: 0,
            decoded_bytes: 0,
            pe_comparisons: Vec::new(),
        },
        by_hash: HashMap::new(),
        remuxed_media: std::collections::HashSet::new(),
        visual_calls: 0,
    };
    engine.analyze(0, &mut input)?;
    if let Some(recipe) = analysis.lsb_recipe {
        engine.apply_lsb_recipe(&mut input, size, recipe, analysis.binwalk)?;
    }
    if analysis.binwalk {
        engine.binwalk_input(&mut input, size)?;
    }

    let mut id = 1;
    while id < engine.report.artifacts.len() {
        if engine.budget.check_time().is_err() {
            engine.note_limit(id, "time budget");
            break;
        }
        let name = engine.report.artifacts[id].path.as_ref().unwrap();
        let mut artifact = File::open(directory.join(name))?;
        engine.analyze(id, &mut artifact)?;
        id += 1;
    }

    engine.report.scanned_bytes = limits.max_scan_bytes - engine.budget.scan_left;
    engine.report.decoder_input_bytes = limits.max_decoder_input_bytes - engine.budget.decoder_left;
    engine.report.decoded_bytes = limits.max_output_bytes - engine.budget.output_left;
    engine.report.compare_pe_outputs();
    let path = directory.join("report.json");
    let mut file = BufWriter::new(OpenOptions::new().write(true).create_new(true).open(path)?);
    serde_json::to_writer_pretty(&mut file, &engine.report)?;
    writeln!(file)?;
    file.flush()?;
    Ok(engine.report)
}

impl Engine<'_> {
    fn analyze(&mut self, id: usize, input: &mut File) -> io::Result<()> {
        let size = self.report.artifacts[id].size;
        if self.budget.check_time().is_err() {
            self.note_limit(id, "time budget");
            return Ok(());
        }
        let prefix = scan::prefix(input, size)?;
        let executable = match executable::probe(input, size, &prefix, &self.budget) {
            Ok(executable) => executable,
            Err(Problem::Limited(reason)) => {
                self.note_limit(id, reason);
                return Ok(());
            }
            Err(Problem::Io(error)) => return Err(error),
            Err(_) => unreachable!("executable probe only returns I/O or time errors"),
        };
        if let Some(executable) = &executable {
            self.note_executable(id, size, executable);
        }
        if self.report.artifacts[id].depth >= self.report.limits.max_depth {
            self.note_limit(id, "recursion depth budget");
            return Ok(());
        }
        let is_elf = executable
            .as_ref()
            .is_some_and(|exe| matches!(exe.kind, Kind::Elf { .. }));
        let is_executable = executable.is_some();
        let mut candidates = scan::find(input, size, &mut self.budget, id == 0, is_elf)?;
        if let Some(hash) = candidates.sha256.take() {
            self.by_hash.insert(hash.clone(), id);
            self.report.artifacts[id].sha256 = Some(hash);
        }
        if let Some(reason) = candidates.limited {
            self.note_limit(id, reason);
        }
        if let Some(exe) = &executable
            && let Some(marker) = exe.upx_section.or(candidates.elf_upx_marker)
        {
            self.extract_upx(id, input, size, exe.kind, marker, exe.upx_pe)?;
        }
        if let Some(pe) = executable.as_ref().and_then(|exe| exe.pe.as_ref()) {
            self.extract_pe_resources(id, input, pe)?;
        }
        let mut covered = Coverage::default();
        if !is_executable {
            self.describe_partitions(id, input, size)?;
            if prefix[0].is_ascii_alphanumeric()
                && !prefix.contains(&0)
                && mime::plausible_root(input, size)?
                && let Some(span) = self.extract_mime(id, input, size, 0)?
            {
                cover(&mut covered.mime, span);
            }
        }
        self.extract_candidates(id, input, size, candidates.hits, &mut covered)?;
        if !is_executable && !covered.covers(0, size.saturating_sub(1)) {
            self.extract_text_layers(id, input, size)?;
            if self.report.stego_analysis {
                if let Err(error) = self.carve_text(id, input, size) {
                    let mut finding = Finding::new(id, "text-carving", 0);
                    finding.failed(error)?;
                    self.report.findings.push(finding);
                }
            }
        }
        let covered = &mut covered.data;
        if !is_executable
            && !contains(covered, 0)
            && &prefix != wrp::MAGIC
            && wrp::damaged_prefix(input, size)?
        {
            if let Err(Problem::Limited(reason)) = self.budget.charge_candidate() {
                self.note_limit(id, reason);
                return Ok(());
            }
            if let Some(span) = self.extract_wrp(id, input, size, 0, true)? {
                cover(covered, span);
            }
        }
        if !contains(covered, 0) && size >= 6 && zlib_prefix(prefix) {
            if let Err(Problem::Limited(reason)) = self.budget.charge_candidate() {
                self.note_limit(id, reason);
                return Ok(());
            }
            if prefix[1] & 32 != 0 {
                let mut zlib = Finding::new(id, "zlib", 0);
                zlib.status = Status::Unsupported;
                zlib.detail = Some(format!(
                    "preset dictionary 0x{:08x} required",
                    dictionary_id(input)?
                ));
                self.report.findings.push(zlib);
            } else {
                if let Some(span) = self.extract_stream(id, input, size, 0, Codec::Zlib)? {
                    cover(covered, span);
                }
            }
        }
        if prefix.starts_with(archive::COMPRESS) && !contains(covered, 0) {
            if let Err(Problem::Limited(reason)) = self.budget.charge_candidate() {
                self.note_limit(id, reason);
                return Ok(());
            }
            if let Some(span) =
                self.extract_native_archive(id, input, size, 0, archive::Kind::Compress)?
            {
                cover(covered, span);
            }
        }
        if !contains(covered, 0)
            && size >= 20
            && prefix[2] == 8
            && prefix[3] & 0xe0 == 0
            && !prefix.starts_with(scan::GZIP)
        {
            if let Err(Problem::Limited(reason)) = self.budget.charge_candidate() {
                self.note_limit(id, reason);
                return Ok(());
            }
            if let Some(span) = self.extract_stream(
                id,
                input,
                size,
                0,
                Codec::Gzip {
                    damaged_signature: Some([prefix[0], prefix[1]]),
                },
            )? {
                cover(covered, span);
            }
        }
        if !contains(covered, 0) && size >= 18 && prefix[0] == 8 && prefix[1] & 0xe0 == 0 {
            if let Err(Problem::Limited(reason)) = self.budget.charge_candidate() {
                self.note_limit(id, reason);
                return Ok(());
            }
            if let Some(span) =
                self.extract_stream(id, input, size, 0, Codec::GzipMissingSignature)?
            {
                cover(covered, span);
            }
        }
        for (offset, before) in candidates.gzip_recovery {
            if contains(covered, offset) {
                continue;
            }
            let budget = self
                .budget
                .check_time()
                .and_then(|()| self.budget.charge_candidate());
            if let Err(Problem::Limited(reason)) = budget {
                self.note_limit(id, reason);
                return Ok(());
            }
            if let Some(span) = self.extract_stream(
                id,
                input,
                size,
                offset,
                Codec::Gzip {
                    damaged_signature: Some(before),
                },
            )? {
                cover(covered, span);
            }
        }
        if candidates.gzip_recovery_limited {
            self.note_limit(id, "embedded gzip recovery candidate count budget");
        }
        Ok(())
    }

    fn note_executable(&mut self, id: usize, size: u64, executable: &executable::Executable) {
        if let Some(pe_image) = &executable.pe {
            self.report.artifacts[id].pe = Some(pe_image.clone());
            let overlay = pe_image.overlay;
            let mut pe = Finding::new(id, "pe", 0);
            pe.span = Some(Span {
                offset: 0,
                length: overlay.offset,
            });
            pe.evidence.push("valid PE section ranges");
            self.report.findings.push(pe);
            if overlay.length > 0 {
                let mut finding = Finding::new(id, "pe-overlay", overlay.offset);
                finding.span = Some(overlay);
                finding.evidence.push("data beyond the end of PE sections");
                self.report.findings.push(finding);
            }
        } else {
            let mut elf = Finding::new(id, "elf", 0);
            elf.span = Some(Span {
                offset: 0,
                length: size,
            });
            elf.evidence
                .push("valid ELF header and loadable segment ranges");
            self.report.findings.push(elf);
        }
    }

    fn extract_upx(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        kind: Kind,
        marker: u64,
        layout: Option<PackedPe>,
    ) -> io::Result<()> {
        let mut finding = Finding::new(id, "upx", marker);
        finding.span = Some(Span {
            offset: 0,
            length: size,
        });
        finding.evidence.push(match kind {
            Kind::Pe { .. } => "UPX0 and UPX1 PE section names",
            Kind::Elf { .. } => "UPX marker within the first 64 KiB of an ELF executable",
        });
        if let Some(layout) = layout {
            match upx_pe::probe(input, layout.data, kind) {
                Ok(header) => {
                    finding.evidence.push("UPX packed header checksum verified");
                    finding.upx_header = Some(header);
                }
                Err(Problem::Io(error)) => return Err(error),
                Err(_) => {}
            }
            if self.report.options.native_only {
                return self.extract_native_upx(id, input, layout, kind, finding);
            }
        }
        let result = if self.report.options.native_only {
            Err(Problem::Unsupported(
                "external UPX decoder disabled in native-only mode".into(),
            ))
        } else {
            self.budget
                .charge_candidate()
                .and_then(|()| upx::decode(input, size, kind, self.directory, &mut self.budget))
                .and_then(|output| self.store(id, output))
        };
        match result {
            Ok(output) => {
                finding
                    .evidence
                    .push("sandboxed UPX decompressor returned success");
                finding
                    .evidence
                    .push("decoded executable structure and architecture match");
                finding.output = Some(output);
            }
            Err(error @ (Problem::Invalid(_) | Problem::Unsupported(_)))
                if !self.report.options.native_only && layout.is_some() =>
            {
                let (status, detail) = match error {
                    Problem::Invalid(detail) => (Status::Rejected, detail),
                    Problem::Unsupported(detail) => (Status::Unsupported, detail),
                    _ => unreachable!(),
                };
                finding.decoder_attempts.push(DecoderAttempt {
                    decoder: "external-upx",
                    status,
                    detail,
                });
                finding
                    .evidence
                    .push("external UPX did not decode the file. Trying native recovery");
                return self.extract_native_upx(id, input, layout.unwrap(), kind, finding);
            }
            Err(error) => finding.failed(error)?,
        }
        self.report.findings.push(finding);
        Ok(())
    }

    fn extract_native_upx(
        &mut self,
        id: usize,
        input: &mut File,
        layout: PackedPe,
        kind: Kind,
        mut finding: Finding,
    ) -> io::Result<()> {
        let recovered = self
            .budget
            .charge_candidate()
            .and_then(|()| {
                upx_pe::recover(
                    input,
                    layout,
                    kind,
                    finding.upx_header.as_ref(),
                    &mut self.budget,
                )
            })
            .and_then(|recovered| {
                Ok((
                    codec::write_output(&recovered.bytes, self.directory, &self.budget, None)?,
                    recovered,
                ))
            });
        let (raw, mut recovered) = match recovered {
            Ok(pair) => pair,
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(());
            }
        };

        finding.span = Some(recovered.span);
        finding
            .evidence
            .push("decoded PE metadata and executable section validated");
        if let Some(header) = &finding.upx_header {
            finding
                .evidence
                .push("compressed and decoded UPX Adler-32 verified");
            if let Some(before) = header.damaged_signature {
                finding.repair = Some(repair(header.offset, before, "55505821"));
            }
        } else {
            finding
                .evidence
                .push("compressed stream located from AMD64 UPX entry stub");
            finding
                .evidence
                .push("NRV end marker and loader alignment padding verified");
        }
        let mapped = match self.store(id, raw) {
            Ok(mapped) => mapped,
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(());
            }
        };
        finding.output = Some(mapped);
        finding.status = Status::Partial;
        finding.detail = Some("decoded block contains mapped section data and UPX metadata".into());

        let mut rebuild = Finding::new(id, "upx-pe", recovered.span.offset);
        rebuild.span = Some(recovered.span);
        rebuild.intermediate = Some(mapped);
        let entry = recovered.payload.entry_rva;
        let result = {
            let packed = self.report.artifacts[id].pe.as_ref().unwrap();
            upx_rebuild::rebuild(
                input,
                packed,
                layout,
                finding.upx_header.as_ref(),
                &mut recovered,
                self.directory,
                &mut self.budget,
            )
        };
        finding.upx_payload = Some(recovered.payload);
        self.report.findings.push(finding);
        match result {
            Ok(mut restored) => {
                let decoded = restored.output.file.as_file_mut();
                let size = restored.output.size;
                let prefix = scan::prefix(decoded, size)?;
                let verified = executable::probe(decoded, size, &prefix, &self.budget);
                match verified {
                    Ok(Some(exe))
                        if exe.kind == kind
                            && exe.pe.as_ref().is_some_and(|pe| {
                                pe.entry_rva == entry
                                    && (entry == 0 || pe.entry_file_offset.is_some())
                            }) =>
                    {
                        match self.store(id, restored.output) {
                            Ok(output) => {
                                self.report.artifacts[output].pe = exe.pe;
                                rebuild.output = Some(output);
                                rebuild.pe_fixups = Some(restored.fixups);
                                rebuild.evidence.push(
                                    "rebuilt PE headers, raw section ranges and entry point validated",
                                );
                            }
                            Err(error) => rebuild.failed(error)?,
                        }
                    }
                    Ok(_) => rebuild.failed(invalid("rebuilt image is not a compatible PE"))?,
                    Err(error) => rebuild.failed(error)?,
                }
            }
            Err(error) => rebuild.failed(error)?,
        }
        self.report.findings.push(rebuild);
        Ok(())
    }

    fn extract_hexdump(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        marker: u64,
    ) -> io::Result<Option<Span>> {
        let mut finding = Finding::new(id, "hexdump", marker);
        let result = hexdump::decode(input, size, marker, &mut self.budget)
            .and_then(|(span, bytes)| Ok((span, self.store_bytes(id, &bytes)?)));
        let span = match result {
            Ok((span, output)) => {
                finding.offset = span.offset;
                finding.span = Some(span);
                finding.output = Some(output);
                finding
                    .evidence
                    .push("contiguous offsets and hexadecimal bytes verified");
                Some(span)
            }
            Err(error) => {
                finding.failed(error)?;
                None
            }
        };
        self.report.findings.push(finding);
        Ok(span)
    }

    fn extract_wrp(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        infer_signature: bool,
    ) -> io::Result<Option<Span>> {
        let mut finding = Finding::new(id, "wrp1", offset);
        let result = wrp::decode(input, size, offset, infer_signature, &mut self.budget).and_then(
            |decoded| {
                let output = self.store_bytes(id, &decoded.bytes[..decoded.metadata.count])?;
                Ok((decoded, output))
            },
        );
        let span = match result {
            Ok((decoded, output)) => {
                finding.output = Some(output);
                finding.span = Some(decoded.span);
                finding.evidence.push("WRP1 framed body CRC32 verified");
                finding
                    .evidence
                    .push("complete frames, reversed field count and bit padding verified");
                if let Some(before) = decoded.damaged_signature {
                    finding.repair = Some(repair(offset, before, "57525031"));
                }
                finding.wrp = Some(decoded.metadata);
                Some(decoded.span)
            }
            Err(error) => {
                finding.failed(error)?;
                None
            }
        };
        self.report.findings.push(finding);
        Ok(span)
    }

    fn extract_candidates(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        candidates: Vec<scan::Candidate>,
        covered: &mut Coverage,
    ) -> io::Result<()> {
        use scan::Format;
        use std::cmp::Reverse;

        let mut jobs = Vec::with_capacity(candidates.len());
        for candidate in candidates {
            let zip = if matches!(candidate.format, Format::ZipEnd) {
                if self.budget.check_time().is_err() {
                    self.note_limit(id, "time budget");
                    return Ok(());
                }
                match zip::Header::probe(input, size, candidate.offset) {
                    Ok(header) => Some(header),
                    Err(error) => {
                        let mut finding = Finding::new(id, "zip", candidate.offset);
                        finding.failed(error)?;
                        self.report.findings.push(finding);
                        continue;
                    }
                }
            } else {
                None
            };
            let zstd = if matches!(candidate.format, Format::ZstdIndex) {
                match zstd_seekable::probe(input, size, candidate.offset, &mut self.budget) {
                    Ok(table) => table,
                    Err(error) => {
                        let mut finding = Finding::new(id, "zstd-seekable", candidate.offset);
                        finding.failed(error)?;
                        self.report.findings.push(finding);
                        continue;
                    }
                }
            } else {
                None
            };
            jobs.push(ExtractionJob {
                candidate,
                zip,
                zstd,
            });
        }
        jobs.sort_by_key(|job| {
            (
                job.start(),
                if job.zstd.is_some() {
                    0
                } else {
                    job.candidate.format.priority()
                },
                Reverse(job.candidate.offset),
            )
        });
        for job in jobs {
            if self.budget.check_time().is_err() {
                self.note_limit(id, "time budget");
                break;
            }
            let scan::Candidate { offset, format } = job.candidate;
            let last = job
                .zip
                .map(|header| header.archive_end - 1)
                .or_else(|| {
                    job.zstd
                        .as_ref()
                        .map(|table| table.span.offset + table.span.length - 1)
                })
                .unwrap_or(offset);
            let known_header = match format {
                Format::ZipLocal => covered.zip_headers.contains(&offset),
                Format::Tar => covered.tar_headers.contains(&offset),
                Format::MediaContainer(_) => contains(&covered.demux, offset),
                Format::Mime => contains(&covered.mime, offset),
                Format::Macho { universal: false } => contains(&covered.macho, offset),
                _ => false,
            };
            if known_header || covered.covers(job.start(), last) {
                continue;
            }
            if let Err(Problem::Limited(reason)) = self.budget.charge_candidate() {
                self.note_limit(id, reason);
                break;
            }
            let output_range = match format {
                Format::ZipEnd => {
                    self.extract_zip(
                        id,
                        input,
                        offset,
                        job.zip.expect("prepared ZIP header"),
                        covered,
                    )?;
                    None
                }
                Format::ZipLocal => {
                    self.recover_local_zip(id, input, size, offset, covered)?;
                    None
                }
                Format::Tar => {
                    self.extract_tar(id, input, size, offset, covered)?;
                    None
                }
                Format::Archive(kind) => {
                    self.extract_native_archive(id, input, size, offset, kind)?
                }
                Format::Wrp => self.extract_wrp(id, input, size, offset, false)?,
                Format::Stream(codec) => self.extract_stream(id, input, size, offset, codec)?,
                Format::Hexdump => self.extract_hexdump(id, input, size, offset)?,
                Format::Compound => {
                    self.extract_compound(id, input, offset, size)?;
                    None
                }
                Format::Rpm => self.extract_rpm(id, input, size, offset)?,
                Format::Media(format) => {
                    self.extract_media_metadata(id, input, size, offset, format, covered)?;
                    None
                }
                Format::MediaContainer(format) => {
                    self.extract_media_container(id, input, size, offset, format, covered)?;
                    None
                }
                Format::Wave => {
                    self.extract_wave(id, input, size, offset, covered)?;
                    None
                }
                Format::Skippable | Format::ZstdIndex => {
                    if let Some(table) = job.zstd {
                        self.extract_zstd_seekable(id, input, table)?
                    } else {
                        self.note_skippable(id, input, size, offset)?;
                        None
                    }
                }
                Format::AndroidSparse => self.extract_sparse(id, input, size, offset)?,
                Format::Fit => {
                    self.extract_fit(id, input, size, offset)?;
                    None
                }
                Format::ExternalArchive(format) => {
                    self.extract_seven_cli(id, input, size, offset, format)?;
                    None
                }
                Format::Executable { elf } => {
                    self.carve_executable(id, input, size, offset, elf)?;
                    None
                }
                Format::Macho { universal } => {
                    self.extract_macho(
                        id,
                        input,
                        Span {
                            offset,
                            length: size - offset,
                        },
                        universal,
                        &mut covered.macho,
                    )?;
                    None
                }
                Format::Pdf => {
                    self.extract_pdf(id, input, size, offset)?;
                    None
                }
                Format::Mime => {
                    if let Some(span) = self.extract_mime(id, input, size, offset)? {
                        cover(&mut covered.mime, span);
                    }
                    None
                }
                Format::Image(kind) => {
                    self.extract_image(id, input, size, offset, kind, covered)?
                }
            };
            if let Some(span) = output_range {
                cover(&mut covered.data, span);
            }
        }
        Ok(())
    }

    fn extract_zip(
        &mut self,
        id: usize,
        input: &mut File,
        end: u64,
        header: zip::Header,
        covered: &mut Coverage,
    ) -> io::Result<()> {
        let mut finding = Finding::new(id, "zip", end);
        let archive = match zip::Archive::read_directory(input, header, &mut self.budget) {
            Ok(archive) => archive,
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(());
            }
        };
        finding.offset = archive.span.offset;
        finding.span = Some(archive.span);
        finding
            .evidence
            .push("consistent ZIP end record and central directory");
        finding.profile = archive.package_profile();
        if finding.profile.is_some() {
            finding
                .evidence
                .push("ZIP member paths match a known package layout");
        }
        let container = self.report.findings.len();
        self.report.findings.push(finding);
        let comment_start = end + zip::END_HEADER_LEN;
        let archive_end = archive.span.offset + archive.span.length;
        if comment_start < archive_end {
            let mut comment = Finding::new(id, "zip-comment", comment_start);
            comment.container_offset = Some(archive.span.offset);
            comment.span = Some(Span {
                offset: comment_start,
                length: archive_end - comment_start,
            });
            self.report.findings.push(comment);
        }

        let mut complete = true;
        for entry in &archive.entries {
            covered.zip_headers.insert(entry.header_offset);
            if let Some(span) = entry.comment {
                let mut comment = Finding::new(id, "zip-entry-comment", span.offset);
                comment.container_offset = Some(archive.span.offset);
                comment.name = Some(entry.name.clone());
                comment.span = Some(span);
                self.report.findings.push(comment);
            }
            let mut finding = Finding::new(id, "zip-entry", entry.header_offset);
            finding.name = Some(entry.name.clone());
            finding.container_offset = Some(archive.span.offset);
            let outcome = self.extract_entry(id, input, &archive, entry, &mut finding);
            if let Err(error) = outcome {
                finding.failed(error)?;
                complete = false;
            }
            const EPUB_MIMETYPE: &[u8] = b"application/epub+zip";
            if entry.name == "mimetype"
                && entry.header_offset == archive.span.offset
                && matches!(entry.codec(), Ok(Codec::Stored))
                && entry.size == EPUB_MIMETYPE.len() as u64
                && finding.output.is_some()
                && self.report.findings[container].profile.is_none()
                && archive.has_member("META-INF/container.xml")
                && let Some(span) = finding.span
                && let Some(remaining) = self.budget.decoder_left.checked_sub(span.length)
            {
                let mut mime = [0; EPUB_MIMETYPE.len()];
                read_at(input, span.offset, &mut mime)?;
                self.budget.decoder_left = remaining;
                if mime == EPUB_MIMETYPE {
                    let parent = &mut self.report.findings[container];
                    parent.profile = Some("epub");
                    parent
                        .evidence
                        .push("EPUB media type and container manifest path checked");
                }
            }
            covered.retain_output(&finding);
            let time_exhausted = self.budget.check_time().is_err();
            self.report.findings.push(finding);
            if time_exhausted {
                self.note_limit(id, "time budget");
                complete = false;
                break;
            }
        }

        if !complete {
            self.report.findings[container].status = Status::Partial;
        }
        Ok(())
    }

    fn extract_entry(
        &mut self,
        id: usize,
        input: &mut File,
        archive: &zip::Archive,
        entry: &zip::Entry,
        finding: &mut Finding,
    ) -> Result<(), Problem> {
        self.budget.check_time()?;
        let codec = entry.codec()?;
        let member = archive.member(input, entry)?;
        finding.span = Some(member.data);
        if !member.recovered_local_fields {
            finding
                .evidence
                .push("matching local and central ZIP metadata");
        }
        if let Some(before) = member.damaged_signature {
            finding
                .evidence
                .push("local ZIP signature inferred from central directory");
            finding.repair = Some(repair(entry.header_offset, before, "504b0304"));
        }
        self.decode_zip_entry(id, input, member.data, entry, codec, finding)?;
        if member.recovered_local_fields {
            finding
                .evidence
                .push("zeroed local ZIP CRC or sizes recovered from central directory");
        }
        Ok(())
    }

    fn decode_zip_entry(
        &mut self,
        id: usize,
        input: &mut File,
        data: Span,
        entry: &zip::Entry,
        codec: Codec,
        finding: &mut Finding,
    ) -> Result<(), Problem> {
        if entry.directory {
            if entry.crc != 0 {
                return Err(invalid("ZIP directory has a nonzero CRC"));
            }
            finding.evidence.push("empty ZIP directory");
            return Ok(());
        }
        let decoded = self.decode(input, data, codec, Some(entry.size))?;
        if decoded.read != data.length
            || decoded.output.size != entry.size
            || decoded.crc != entry.crc
        {
            return Err(invalid(
                "ZIP compressed range, extracted size, or CRC mismatch",
            ));
        }
        finding
            .evidence
            .push("ZIP compressed length, extracted size and CRC32 verified");
        finding.output = Some(self.store(id, decoded.output)?);
        Ok(())
    }

    fn recover_local_zip(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        covered: &mut Coverage,
    ) -> io::Result<()> {
        let mut finding = Finding::new(id, "zip", offset);
        finding.status = Status::Partial;
        finding.detail =
            Some("central directory unavailable; recovering consecutive local records".into());
        let container = self.report.findings.len();
        self.report.findings.push(finding);
        let mut next = offset;
        while size - next >= 4 {
            let mut signature = [0; 4];
            read_at(input, next, &mut signature)?;
            if &signature != zip::LOCAL || !covered.zip_headers.insert(next) {
                break;
            }
            let mut finding = Finding::new(id, "zip-entry", next);
            finding.container_offset = Some(offset);
            let record = self
                .budget
                .check_time()
                .and_then(|()| self.budget.charge_entry())
                .and_then(|()| zip::Entry::recover_local(input, next, size));
            let (entry, data, descriptor) = match record {
                Ok(record) => record,
                Err(error) => {
                    finding.failed(error)?;
                    if next == offset {
                        self.report.findings[container].status = finding.status;
                    }
                    self.report.findings.push(finding);
                    break;
                }
            };
            finding.name = Some(entry.name.clone());
            finding
                .evidence
                .push("member located using its ZIP local header");
            let outcome = entry.codec().and_then(|codec| {
                if let Some(zip64) = descriptor {
                    let data = if matches!(codec, Codec::Stored) && entry.compressed == 0 {
                        zip::locate_stored_descriptor(input, data, zip64, &mut self.budget)?
                    } else {
                        data
                    };
                    let decoded =
                        self.decode(input, data, codec, (entry.size != 0).then_some(entry.size))?;
                    if entry.crc != 0 && decoded.crc != entry.crc
                        || entry.compressed != 0 && decoded.read != entry.compressed
                        || entry.size != 0 && decoded.output.size != entry.size
                    {
                        return Err(invalid("ZIP stream disagrees with local metadata"));
                    }
                    let end = data.offset + decoded.read;
                    next = zip::verify_descriptor(input, end, size, zip64, &decoded)?;
                    finding.span = Some(Span {
                        offset: data.offset,
                        length: decoded.read,
                    });
                    finding
                        .evidence
                        .push("ZIP data descriptor CRC and sizes verified");
                    finding.output = Some(self.store(id, decoded.output)?);
                    return Ok(());
                }
                finding.span = Some(data);
                self.decode_zip_entry(id, input, data, &entry, codec, &mut finding)
            });
            let stop = matches!(&outcome, Err(Problem::Limited(reason)) if *reason != OUTPUT_FILE_COUNT_LIMIT)
                || (descriptor.is_some() && next == finding.offset);
            if let Err(error) = outcome {
                finding.failed(error)?;
            }
            covered.retain_output(&finding);
            self.report.findings.push(finding);
            if descriptor.is_none() {
                next = data.offset + data.length;
            }
            if stop {
                break;
            }
        }
        let span = (next > offset).then_some(Span {
            offset,
            length: next - offset,
        });
        self.report.findings[container].span = span;
        Ok(())
    }

    fn extract_native_archive(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        kind: archive::Kind,
    ) -> io::Result<Option<Span>> {
        let format = match kind {
            archive::Kind::Rar4 => "rar",
            _ => kind.name(),
        };
        let mut finding = Finding::new(id, format, offset);
        let (kind, span) = match archive::probe(input, offset, size, kind, &mut self.budget) {
            Ok(value) => value,
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(None);
            }
        };
        finding.format = kind.name();
        finding.span = Some(span);
        finding.evidence.push(match kind {
            archive::Kind::Ar | archive::Kind::Deb => "AR member headers and byte ranges verified",
            archive::Kind::Cpio => "CPIO member ranges and available checksums verified",
            archive::Kind::Cab => "Cabinet header and declared byte range checked",
            archive::Kind::Xar => "XAR table of contents and declared heap ranges checked",
            archive::Kind::Compress => "Unix compress header checked; stream has no checksum",
            archive::Kind::Iso => {
                "ISO 9660 duplicated volume fields, root range and terminator checked"
            }
            _ => "archive header checksums and byte range verified",
        });
        self.extract_from_native_reader(id, input, kind, span, finding)
    }

    fn extract_from_native_reader(
        &mut self,
        id: usize,
        input: &mut File,
        kind: archive::Kind,
        span: Span,
        finding: Finding,
    ) -> io::Result<Option<Span>> {
        let container = self.report.findings.len();
        self.report.findings.push(finding);
        let mut source = archive::ArchiveInput::new(input, span, &self.budget);
        let result = source.reader(kind).and_then(|mut reader| {
            self.read_native_entries(
                id,
                kind.entry_name(),
                span.offset,
                &mut reader,
                NativeSelection::All,
            )
        });
        self.budget.decoder_left = source.remaining();
        match result {
            Ok(complete) => {
                if !complete {
                    self.report.findings[container].status = Status::Partial;
                }
                Ok(complete.then_some(span))
            }
            Err(error) => {
                let had_output = self.report.findings[container + 1..]
                    .iter()
                    .any(|item| item.output.is_some());
                self.report.findings[container].failed(error)?;
                if had_output {
                    self.report.findings[container].status = Status::Partial;
                }
                Ok(None)
            }
        }
    }

    fn read_native_entries(
        &mut self,
        id: usize,
        format: &'static str,
        offset: u64,
        reader: &mut archive::Reader<'_, '_>,
        mut selection: NativeSelection<'_>,
    ) -> Result<bool, Problem> {
        let mut complete = true;
        loop {
            self.budget.check_time()?;
            let Some(entry) = reader.next()? else {
                if let NativeSelection::Listed(remaining) = &selection {
                    complete &= remaining.is_empty();
                }
                return Ok(complete);
            };
            self.budget.charge_entry()?;
            let regular_only = !matches!(selection, NativeSelection::All);
            if regular_only && !entry.regular {
                continue;
            }
            let mut finding = Finding::new(id, format, offset);
            finding.container_offset = Some(offset);
            finding.name = entry.name.map(|name| {
                if regular_only && let Some(path) = name.strip_prefix("./") {
                    return path.to_owned();
                }
                name
            });
            finding.link_target = entry.link_target;
            finding.detail = entry.warning;
            let result = if let NativeSelection::Listed(expected) = &mut selection
                && (entry.size.is_none()
                    || finding.name.as_ref().and_then(|name| expected.remove(name)) != entry.size)
            {
                Err(invalid(
                    "decoded file name or size disagrees with the filesystem listing",
                ))
            } else if entry.encrypted {
                Err(Problem::Unsupported("encrypted archive entry".into()))
            } else if entry.regular {
                (|| {
                    let decoded =
                        codec::capture(self.directory, &mut self.budget, entry.size, |buffer| {
                            reader.read(buffer)
                        })?;
                    finding.output = Some(self.store(id, decoded)?);
                    finding.evidence.push("libarchive finished decoding the entry and checked available integrity data");
                    Ok(())
                })()
            } else {
                finding.evidence.push("archive metadata entry");
                Ok(())
            };
            if let Err(error) = result {
                let stop =
                    matches!(error, Problem::Limited(reason) if reason != OUTPUT_FILE_COUNT_LIMIT);
                finding.failed(error)?;
                complete = false;
                if stop {
                    self.report.findings.push(finding);
                    return Ok(false);
                }
            }
            self.report.findings.push(finding);
        }
    }

    fn read_sandboxed_bundle(
        &mut self,
        id: usize,
        mut parent: Finding,
        entry_format: &'static str,
        mut bundle: sandbox::ResultFile,
        selection: NativeSelection<'_>,
    ) -> io::Result<()> {
        if bundle.warned {
            parent.status = Status::Partial;
            parent.detail = Some("sandboxed decoder emitted diagnostics".into());
        }
        let offset = parent.span.expect("verified bundled input range").offset;
        let index = self.report.findings.len();
        self.report.findings.push(parent);
        let span = Span {
            offset: 0,
            length: bundle.length,
        };
        let mut archive = archive::ArchiveInput::new(bundle.file_mut(), span, &self.budget);
        let result = archive.reader(archive::Kind::Tar).and_then(|mut reader| {
            self.read_native_entries(id, entry_format, offset, &mut reader, selection)
        });
        self.budget.decoder_left = archive.remaining();
        match result {
            Ok(true) => (),
            Ok(false) => self.report.findings[index].status = Status::Partial,
            Err(error) => {
                let produced = self.report.findings[index + 1..]
                    .iter()
                    .any(|finding| finding.output.is_some());
                self.report.findings[index].failed(error)?;
                if produced {
                    self.report.findings[index].status = Status::Partial;
                }
            }
        }
        Ok(())
    }

    fn note_skippable(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
    ) -> io::Result<()> {
        let mut finding = Finding::new(id, "skippable-frame", offset);
        let checked = (|| {
            if size - offset < 8 {
                return Err(invalid("truncated skippable frame"));
            }
            let mut header = [0; 8];
            self.budget.decoder_left = self
                .budget
                .decoder_left
                .checked_sub(8)
                .ok_or(Problem::Limited("decoder input byte budget"))?;
            read_at(input, offset, &mut header)?;
            let length = 8 + u64::from(le32(&header, 4));
            if length > size - offset {
                return Err(invalid("skippable frame exceeds input"));
            }
            finding.span = Some(Span { offset, length });
            finding
                .evidence
                .push("LZ4/Zstd skippable metadata frame extent checked");
            Ok(())
        })();
        if let Err(error) = checked {
            finding.failed(error)?;
        }
        self.report.findings.push(finding);
        Ok(())
    }

    fn extract_stream(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        codec: Codec,
    ) -> io::Result<Option<Span>> {
        let mut finding = Finding::new(id, codec.format(), offset);
        let input_span = Span {
            offset,
            length: size - offset,
        };
        let mut span = None;
        match self.decode(input, input_span, codec, None) {
            Ok(decoded) => {
                let consumed = Span {
                    offset,
                    length: decoded.read,
                };
                finding.span = Some(consumed);
                let evidence = match codec {
                    Codec::Gzip { damaged_signature } => {
                        if let Some(before) = damaged_signature {
                            finding
                                .evidence
                                .push("gzip signature inferred from header and verified trailer");
                            finding.repair = Some(repair(offset, before, "1f8b"));
                        }
                        "gzip end marker, CRC32 and ISIZE verified"
                    }
                    Codec::GzipMissingSignature => {
                        finding.repair = Some(repair(offset, [], "1f8b"));
                        "missing gzip signature inferred and confirmed by end marker, CRC32 and ISIZE"
                    }
                    Codec::Zlib => "zlib end marker and Adler-32 verified",
                    Codec::Xz { damaged_signature } => {
                        if let Some(before) = damaged_signature {
                            finding
                                .evidence
                                .push("XZ signature inferred from header CRC and verified stream");
                            finding.repair = Some(repair(offset, before, "fd377a585a00"));
                        }
                        "XZ stream end, structure and any declared integrity check verified"
                    }
                    Codec::Bzip2 => "bzip2 end marker and CRCs verified",
                    Codec::Lzip => "lzip end marker, CRC32 and available member sizes verified",
                    Codec::Lzop => {
                        "lzop block lengths, terminator and available checksums verified"
                    }
                    Codec::Lz4Legacy => "legacy LZ4 block framing and decoded block sizes checked",
                    Codec::Snappy => "Snappy framing and chunk checksums verified to bounded EOF",
                    Codec::Zstd => "Zstd frame end and any declared content checksum verified",
                    Codec::Lz4 => "LZ4 frame end, header and any declared checksums verified",
                    _ => unreachable!("stream probes only use wrapped compression"),
                };
                finding.evidence.push(evidence);
                match self.store(id, decoded.output) {
                    Ok(output) => {
                        finding.output = Some(output);
                        span = Some(consumed);
                    }
                    Err(error) => finding.failed(error)?,
                }
            }
            Err(error) => finding.failed(error)?,
        }
        self.report.findings.push(finding);
        Ok(span)
    }

    fn extract_tar(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        covered: &mut Coverage,
    ) -> io::Result<()> {
        let mut finding = Finding::new(id, "tar", offset);
        let archive = match tar::Archive::probe(input, size, offset, &mut self.budget) {
            Ok(archive) => archive,
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(());
            }
        };
        finding.span = Some(archive.span);
        finding
            .evidence
            .push("TAR header checksums, member ranges and two end records verified");
        if archive.extended {
            covered
                .tar_headers
                .extend(archive.entries.iter().map(|entry| entry.offset));
            if self
                .extract_from_native_reader(id, input, archive::Kind::Tar, archive.span, finding)?
                .is_some()
            {
                for entry in archive.entries {
                    if matches!(entry.kind, 0 | b'0' | b'S') {
                        cover(&mut covered.data, entry.data);
                    }
                }
            }
            return Ok(());
        }
        let container = self.report.findings.len();
        self.report.findings.push(finding);
        for entry in archive.entries {
            covered.tar_headers.insert(entry.offset);
            let mut finding = Finding::new(id, "tar-entry", entry.offset);
            finding.name = Some(entry.name);
            finding.container_offset = Some(offset);
            finding.span = Some(entry.data);
            let outcome = match entry.kind {
                0 | b'0' => self
                    .decode(input, entry.data, Codec::Stored, Some(entry.data.length))
                    .and_then(|decoded| {
                        if decoded.output.size != entry.data.length {
                            return Err(invalid("truncated TAR member data"));
                        }
                        finding.output = Some(self.store(id, decoded.output)?);
                        finding
                            .evidence
                            .push("member length verified against TAR header");
                        Ok(())
                    }),
                b'1'..=b'6' if entry.data.length == 0 => {
                    finding.evidence.push("TAR metadata entry");
                    Ok(())
                }
                kind => Err(Problem::Unsupported(format!(
                    "TAR member type 0x{kind:02x}"
                ))),
            };
            if let Err(error) = outcome {
                finding.failed(error)?;
                self.report.findings[container].status = Status::Partial;
            }
            covered.retain_output(&finding);
            self.report.findings.push(finding);
            if self.budget.check_time().is_err() {
                self.note_limit(id, "time budget");
                self.report.findings[container].status = Status::Partial;
                break;
            }
        }
        Ok(())
    }

    fn extract_image(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        kind: image::Kind,
        covered: &mut Coverage,
    ) -> io::Result<Option<Span>> {
        if kind.damaged() {
            return self.repair_image(id, input, size, offset, kind, covered);
        }
        let mut finding = Finding::new(id, kind.name(), offset);
        let image = match image::probe(input, size, offset, kind, &mut self.budget) {
            Ok(Some(image)) => image,
            Ok(None) => {
                if matches!(kind, image::Kind::Bmff) {
                    self.extract_media_container(
                        id,
                        input,
                        size,
                        offset,
                        media::container::Format::Bmff,
                        covered,
                    )?;
                }
                return Ok(None);
            }
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(None);
            }
        };
        let span = image.span;
        if covered.is_root_jpeg_suffix(image.kind, span) {
            return Ok(None);
        }
        finding.format = image.kind.name();
        finding.span = Some(span);
        finding.image = Some(image.info);
        finding.jpeg = image.jpeg;
        finding.evidence.push(image.evidence);
        if offset == 0 {
            if matches!(kind, image::Kind::Jpeg) {
                covered.root_jpeg_end = Some(span.length);
            }
            self.report.findings.push(finding);
            self.extract_image_metadata(id, input, span, image.kind)?;
            if self.report.stego_analysis
                && matches!(
                    image.kind,
                    image::Kind::Jpeg | image::Kind::Png | image::Kind::Bmp
                )
            {
                self.inspect_stego(id, input, span, image.kind)?;
            }
            return Ok(None);
        }
        let outcome = (|| {
            let decoded = self.decode(input, span, Codec::Stored, Some(span.length))?;
            if decoded.read != span.length {
                return Err(invalid("truncated image during extraction"));
            }
            let output = self.store_with_extension(id, decoded.output, image.kind.extension())?;
            let lookback = offset.min(1024);
            if image.kind == image::Kind::Jpeg && self.budget.scan_left >= lookback {
                let mut header = vec![0; lookback as usize];
                self.budget.scan_left -= lookback;
                read_at(input, offset - lookback, &mut header)?;
                if let Some(boundary) = jpeg::multipart_header(&header, span.length) {
                    finding.profile = Some("multipart-mjpeg");
                    finding.detail = Some(format!("multipart boundary {boundary}"));
                    finding
                        .evidence
                        .push("JPEG extent matches multipart Content-Length");
                }
            }
            finding.output = Some(output);
            Ok(Some(span))
        })();
        let span = match outcome {
            Ok(span) => span,
            Err(error) => {
                finding.failed(error)?;
                None
            }
        };
        self.report.findings.push(finding);
        Ok(span)
    }

    fn inspect_stego(
        &mut self,
        id: usize,
        input: &mut File,
        span: Span,
        kind: image::Kind,
    ) -> io::Result<()> {
        let result = (|| {
            let bytes = archive::archive_bytes(input, span, &mut self.budget)?;
            if kind == image::Kind::Png {
                self.extract_idat_extras(id, span, &bytes)?;
            }
            let carrier = match stego::read(kind, &bytes) {
                Ok(Some(carrier)) => carrier,
                result => {
                    self.visual(id, span, &bytes, None)?;
                    return result.map(|_| ());
                }
            };
            let mut best_text: Option<(usize, String, StegoInfo)> = None;
            let mut tokens = std::collections::HashSet::new();
            let mut emitted = std::collections::HashSet::new();
            stego::views(
                &carrier,
                |stego::View {
                     info: mut transform,
                     bytes: view,
                     text,
                 }| {
                    stego::charge_view(&mut self.budget, view)?;
                    for hit in text_layers::find_text(&view[..view.len().min(1024 * 1024)]) {
                        if tokens.contains(&hit.bytes) {
                            continue;
                        }
                        if tokens.len() >= 16 {
                            continue;
                        }
                        self.budget.charge_candidate()?;
                        let mut finding = Finding::new(id, hit.format, span.offset);
                        finding.span = Some(span);
                        finding.status = Status::Heuristic;
                        finding.detail = Some(
                            String::from_utf8_lossy(&hit.bytes[..hit.bytes.len().min(256)])
                                .into_owned(),
                        );
                        transform.derived_offset = Some(hit.offset);
                        transform.derived_length = Some(hit.length);
                        finding.stego = Some(transform);
                        let Some(output) = self.emit_text_hit(id, &hit)? else {
                            continue;
                        };
                        tokens.insert(hit.bytes);
                        finding.output = Some(output);
                        finding
                            .evidence
                            .push("bounded text format recognized in derived sample bytes");
                        self.report.findings.push(finding);
                    }
                    self.carve_lsb_stream(id, span, view, transform, &mut emitted)?;
                    if let Some((score, text)) = text
                        && best_text.as_ref().is_none_or(|(best, _, _)| score > *best)
                    {
                        transform.derived_offset = Some(0);
                        best_text = Some((score, text, transform));
                    }
                    Ok(())
                },
            )?;
            if let Some((_, text, transform)) = best_text {
                let mut finding = self.stego_hint(id, span, transform);
                finding.detail = Some(text);
                finding
                    .evidence
                    .push("highest ranked readable UTF-8 sample prefix");
                self.report.findings.push(finding);
            }
            self.visual(id, span, &bytes, None)
        })();
        if let Err(error) = result {
            let mut finding = Finding::new(id, "stego", span.offset);
            finding.span = Some(span);
            finding.failed(error)?;
            self.report.findings.push(finding);
        }
        Ok(())
    }

    fn extract_idat_extras(&mut self, id: usize, span: Span, bytes: &[u8]) -> Result<(), Problem> {
        for extra in image::metadata::idat_extras(bytes, &mut self.budget)? {
            let mut finding = Finding::new(id, "png-idat-extra", span.offset);
            finding.span = Some(span);
            finding.name = Some(extra.name.into());
            finding.output = Some(self.emit_bytes(id, &extra.bytes, "bin")?);
            finding
                .evidence
                .push("IDAT chunk CRCs, zlib stream end and scanline lengths verified");
            self.report.findings.push(finding);
        }
        Ok(())
    }

    fn stego_hint(&self, id: usize, span: Span, transform: StegoInfo) -> Finding {
        let mut finding = Finding::new(id, "stego-hint", span.offset);
        finding.span = Some(span);
        finding.status = Status::Heuristic;
        finding.stego = Some(transform);
        finding
    }

    fn carve_lsb_stream(
        &mut self,
        id: usize,
        span: Span,
        view: &[u8],
        mut transform: StegoInfo,
        emitted: &mut std::collections::HashSet<usize>,
    ) -> Result<(), Problem> {
        for (offset, payload) in stego::stream_signatures(view, view.len()) {
            self.budget.charge_candidate()?;
            let candidate = &view[offset..];
            let (length, extension) = match self.validate_stego(candidate, payload) {
                Ok(result) => result,
                Err(Problem::Invalid(_) | Problem::Unsupported(_)) => continue,
                Err(Problem::Io(error)) if error.kind() == io::ErrorKind::UnexpectedEof => continue,
                Err(error) => return Err(error),
            };
            let output = self.emit_bytes(id, &candidate[..length], extension)?;
            if emitted.insert(output) {
                transform.derived_offset = Some(offset);
                transform.derived_length = Some(length);
                let mut finding = Finding::new(id, "stego-payload", span.offset);
                finding.span = Some(span);
                finding.name = Some(payload.name().into());
                finding.output = Some(output);
                finding.stego = Some(transform);
                finding
                    .evidence
                    .push("payload structure validated in derived sample bytes");
                self.report.findings.push(finding);
            }
        }
        Ok(())
    }

    fn validate_stego(
        &mut self,
        bytes: &[u8],
        payload: stego::Payload,
    ) -> Result<(usize, &'static str), Problem> {
        let mut temporary = tempfile::tempfile_in(self.directory)?;
        let length = bytes.len() as u64;
        self.budget.decoder_left = self
            .budget
            .decoder_left
            .checked_sub(length)
            .ok_or(Problem::Limited("steganography payload staging budget"))?;
        for chunk in bytes.chunks(64 * 1024) {
            self.budget.check_time()?;
            temporary.write_all(chunk)?;
        }
        match payload {
            stego::Payload::Image(kind) => {
                let image = image::probe(&mut temporary, length, 0, kind, &mut self.budget)?
                    .ok_or_else(|| invalid("derived bytes do not have an image brand"))?;
                Ok((image.span.length as usize, image.kind.extension()))
            }
            stego::Payload::Archive { seven } => {
                let format = if seven {
                    archive::Kind::Seven
                } else {
                    archive::Kind::Rar4
                };
                let (kind, span) =
                    archive::probe(&mut temporary, 0, length, format, &mut self.budget)?;
                let mut source = archive::ArchiveInput::new(&mut temporary, span, &self.budget);
                let entry = source.reader(kind).and_then(|mut reader| reader.next());
                self.budget.decoder_left = source.remaining();
                entry?.ok_or_else(|| invalid("derived archive has no validated entry header"))?;
                Ok((span.length as usize, if seven { "7z" } else { "rar" }))
            }
            stego::Payload::Zip => {
                let finder = memchr::memmem::FinderRev::new(zip::END);
                for end in finder.rfind_iter(bytes) {
                    self.budget.charge_entry()?;
                    match zip::Archive::probe(&mut temporary, length, end as u64, &mut self.budget)
                    {
                        Ok(archive) if archive.span.offset == 0 && !archive.entries.is_empty() => {
                            for entry in &archive.entries {
                                if archive
                                    .member(&mut temporary, entry)?
                                    .recovered_local_fields
                                {
                                    return Err(invalid(
                                        "derived ZIP has unverified erased local fields",
                                    ));
                                }
                            }
                            return Ok((archive.span.length as usize, "zip"));
                        }
                        Ok(_) | Err(Problem::Invalid(_) | Problem::Unsupported(_)) => continue,
                        Err(Problem::Io(error)) if error.kind() == io::ErrorKind::UnexpectedEof => {
                            continue;
                        }
                        Err(error) => return Err(error),
                    }
                }
                Err(invalid(
                    "no ZIP directory could be validated in derived bytes",
                ))
            }
            stego::Payload::Gzip | stego::Payload::Zlib => {
                let (codec, extension) = if matches!(payload, stego::Payload::Gzip) {
                    (
                        Codec::Gzip {
                            damaged_signature: None,
                        },
                        "gz",
                    )
                } else {
                    (Codec::Zlib, "zlib")
                };
                let decoded =
                    self.decode(&mut temporary, Span { offset: 0, length }, codec, None)?;
                Ok((decoded.read as usize, extension))
            }
        }
    }

    fn extract_image_metadata(
        &mut self,
        id: usize,
        input: &mut File,
        image_span: Span,
        kind: image::Kind,
    ) -> io::Result<()> {
        let parts = match image::metadata::parts(input, image_span, kind, &mut self.budget) {
            Ok(parts) => parts,
            Err(error) => {
                let mut finding = Finding::new(id, "image-metadata", image_span.offset);
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(());
            }
        };
        for part in parts {
            if kind == image::Kind::Jpeg && !part.thumbnail && !self.report.stego_analysis {
                continue;
            }
            let mut finding = Finding::new(
                id,
                if part.thumbnail {
                    "exif-thumbnail"
                } else if kind == image::Kind::Jpeg {
                    "jpeg-comment"
                } else {
                    "png-metadata"
                },
                part.span.offset,
            );
            finding.container_offset = Some(image_span.offset);
            finding.name = Some(part.name.into());
            finding.span = Some(part.span);
            let result = (|| {
                if part.thumbnail {
                    let (span, jpeg) = jpeg::probe(
                        input,
                        part.span.offset + part.span.length,
                        part.span.offset,
                        &mut self.budget,
                    )?;
                    if span != part.span {
                        return Err(invalid("EXIF thumbnail length differs from JPEG span"));
                    }
                    finding.jpeg = Some(jpeg);
                }
                let decoded = self.decode(input, part.span, part.codec, None)?;
                if decoded.read != part.span.length {
                    return Err(invalid(
                        "image metadata stream does not cover the declared range",
                    ));
                }
                finding.output =
                    Some(self.store_with_extension(id, decoded.output, part.extension)?);
                finding
                    .evidence
                    .push("image metadata range and payload structure checked");
                Ok(())
            })();
            if let Err(error) = result {
                finding.failed(error)?;
            }
            self.report.findings.push(finding);
        }
        Ok(())
    }

    fn repair_image(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        kind: image::Kind,
        covered: &Coverage,
    ) -> io::Result<Option<Span>> {
        let mut finding = Finding::new(id, "image-signature-repair", offset);
        let repaired = image::probe_repair(input, size, offset, kind, &mut self.budget);
        let image::SignatureRepair { kind, span, magic } = match repaired {
            Ok(result) => result,
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(None);
            }
        };
        if covered.is_root_jpeg_suffix(kind, span) {
            return Ok(None);
        }
        finding.span = Some(span);
        let result = (|| {
            let mut bytes = archive::archive_bytes(input, span, &mut self.budget)?;
            let repair = match kind {
                image::Kind::Png => {
                    repair::<8>(offset, bytes[..8].try_into().unwrap(), "89504e470d0a1a0a")
                }
                image::Kind::Jpeg => repair::<2>(offset, bytes[..2].try_into().unwrap(), "ffd8"),
                _ => unreachable!(),
            };
            bytes[..magic.len()].copy_from_slice(magic);
            finding.output = Some(self.emit_bytes(id, &bytes, kind.extension())?);
            finding.repair = Some(repair);
            finding
                .evidence
                .push("image header structure and end marker survived signature damage");
            Ok(())
        })();
        if let Err(error) = result {
            finding.failed(error)?;
        }
        let output = finding.output.map(|_| span);
        self.report.findings.push(finding);
        Ok(output)
    }

    fn emit_bytes(&mut self, id: usize, bytes: &[u8], extension: &str) -> Result<usize, Problem> {
        let mut reader = io::Cursor::new(bytes);
        let output = codec::capture(
            self.directory,
            &mut self.budget,
            Some(bytes.len() as u64),
            |buffer| Ok(reader.read(buffer)?),
        )?;
        self.store_with_extension(id, output, extension)
    }

    fn decode(
        &mut self,
        input: &mut File,
        span: Span,
        codec: Codec,
        expected_size: Option<u64>,
    ) -> Result<Decoded, Problem> {
        if self.report.limits.max_outputs == 0 {
            self.check_output_count()?;
        }
        codec::decode(
            input,
            span,
            codec,
            self.directory,
            &mut self.budget,
            expected_size,
        )
    }

    fn check_output_count(&self) -> Result<(), Problem> {
        if self.report.artifacts.len() > self.report.limits.max_outputs {
            return Err(Problem::Limited(OUTPUT_FILE_COUNT_LIMIT));
        }
        Ok(())
    }

    fn store_bytes(&mut self, parent: usize, bytes: &[u8]) -> Result<usize, Problem> {
        let mut hash = Sha256::new();
        for block in bytes.chunks(64 * 1024) {
            self.budget.check_time()?;
            hash.update(block);
        }
        let sha256 = format!("{:x}", hash.finalize());
        if let Some(&id) = self.by_hash.get(&sha256) {
            return Ok(id);
        }
        self.check_output_count()?;
        let output = codec::write_output(bytes, self.directory, &self.budget, Some(sha256))?;
        self.store(parent, output)
    }

    fn store(&mut self, parent: usize, decoded: Output) -> Result<usize, Problem> {
        self.store_with_extension(parent, decoded, "bin")
    }

    fn store_with_extension(
        &mut self,
        parent: usize,
        decoded: Output,
        extension: &str,
    ) -> Result<usize, Problem> {
        if let Some(&id) = self.by_hash.get(&decoded.sha256) {
            return Ok(id);
        }
        self.check_output_count()?;
        let id = self.report.artifacts.len();
        let name = format!("{id:06}.{extension}");
        decoded
            .file
            .persist_noclobber(self.directory.join(&name))
            .map_err(|error| error.error)?;
        self.by_hash.insert(decoded.sha256.clone(), id);
        self.report.artifacts.push(Artifact {
            id,
            path: Some(name),
            sha256: Some(decoded.sha256),
            size: decoded.size,
            depth: self.report.artifacts[parent].depth + 1,
            pe: None,
        });
        Ok(id)
    }

    fn note_limit(&mut self, id: usize, reason: &str) {
        let mut finding = Finding::new(id, "scan", 0);
        finding.status = Status::Limited;
        finding.detail = Some(reason.into());
        self.report.findings.push(finding);
    }
}

fn zlib_prefix(prefix: [u8; 4]) -> bool {
    prefix[0] & 15 == 8
        && prefix[0] >> 4 <= 7
        && u16::from_be_bytes([prefix[0], prefix[1]]).is_multiple_of(31)
}

fn dictionary_id(input: &mut File) -> io::Result<u32> {
    let mut bytes = [0; 4];
    read_at(input, 2, &mut bytes)?;
    Ok(u32::from_be_bytes(bytes))
}

fn repair<const N: usize>(offset: u64, before: [u8; N], after_hex: &'static str) -> Repair {
    Repair {
        offset,
        before_hex: before.iter().map(|byte| format!("{byte:02x}")).collect(),
        after_hex,
    }
}

fn contains(ranges: &BTreeMap<u64, u64>, offset: u64) -> bool {
    ranges
        .range(..=offset)
        .next_back()
        .is_some_and(|(_, &end)| offset < end)
}

fn cover(ranges: &mut BTreeMap<u64, u64>, span: Span) {
    let mut start = span.offset;
    let mut end = span.offset + span.length;
    if let Some((&previous, &previous_end)) = ranges.range(..=start).next_back()
        && previous_end >= start
    {
        start = previous;
        end = end.max(previous_end);
        ranges.remove(&previous);
    }
    while let Some((&next, &next_end)) = ranges.range(start..=end).next() {
        end = end.max(next_end);
        ranges.remove(&next);
    }
    ranges.insert(start, end);
}

fn read_at(input: &mut (impl Read + Seek), offset: u64, buffer: &mut [u8]) -> io::Result<()> {
    input.seek(SeekFrom::Start(offset))?;
    input.read_exact(buffer)
}

fn le16(buffer: &[u8], offset: usize) -> u16 {
    u16::from_le_bytes(buffer[offset..offset + 2].try_into().unwrap())
}

fn le32(buffer: &[u8], offset: usize) -> u32 {
    u32::from_le_bytes(buffer[offset..offset + 4].try_into().unwrap())
}
