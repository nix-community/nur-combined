use std::collections::HashMap;
use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom};

use serde::Deserialize;

use crate::{
    Budget, Coverage, Engine, Finding, Problem, Span, Status, cover, invalid, le32, range, sandbox,
};

pub(crate) const OGG: &[u8] = b"OggS";
pub(crate) const AVI: &[u8] = b"AVI ";
pub(crate) const EBML: &[u8] = b"\x1a\x45\xdf\xa3";

#[derive(Clone, Copy)]
pub(crate) enum Format {
    Avi,
    Ogg,
    Bmff,
    Matroska,
}

impl Format {
    fn name(self) -> &'static str {
        match self {
            Self::Avi => "avi",
            Self::Ogg => "ogg",
            Self::Bmff => "iso-bmff",
            Self::Matroska => "matroska",
        }
    }

    fn demuxer(self) -> &'static str {
        match self {
            Self::Bmff => "mov",
            _ => self.name(),
        }
    }
}

#[derive(Deserialize)]
struct Manifest {
    streams: Vec<Stream>,
}

#[derive(Deserialize)]
struct Stream {
    index: u32,
    codec_type: Option<String>,
    codec_name: Option<String>,
    disposition: Option<Disposition>,
    tags: Option<HashMap<String, String>>,
}

#[derive(Deserialize)]
struct Disposition {
    attached_pic: u32,
}

impl Engine<'_> {
    pub(crate) fn extract_media_container(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        format: Format,
        covered: &mut Coverage,
    ) -> io::Result<()> {
        if self.remuxed_media.contains(&id) {
            return Ok(());
        }
        let available = size - offset;
        let mut finding = Finding::new(id, format.name(), offset);
        let mut reader = range::Reader::new(
            input,
            Span {
                offset,
                length: available,
            },
            &self.budget,
        );
        let extent = match format {
            Format::Avi => avi(&mut reader, available),
            Format::Ogg => ogg(&mut reader, available, &mut self.budget),
            Format::Bmff => bmff(&mut reader, available, &mut self.budget),
            Format::Matroska => ebml(&mut reader, available, offset == 0),
        };
        let limited = reader.finish(&mut self.budget);
        let result = limited
            .map_or(extent, |reason| Err(Problem::Limited(reason)))
            .and_then(|length| {
                let span = Span { offset, length };
                finding.span = Some(span);
                cover(&mut covered.demux, span);
                if self.report.options.native_only {
                    return Err(Problem::Unsupported(
                        "track extraction requires sandboxed FFmpeg".into(),
                    ));
                }
                let source = sandbox::Input::stage(input, span, self.directory, &mut self.budget)?;
                let result = sandbox::run(
                    &source,
                    "ffprobe",
                    &[
                        "-v",
                        "error",
                        "-protocol_whitelist",
                        "file,pipe",
                        "-f",
                        format.demuxer(),
                        "-show_streams",
                        "-of",
                        "json",
                        "/input",
                    ],
                    2 * 1024 * 1024,
                    self.directory,
                    &mut self.budget,
                )?;
                let manifest: Manifest =
                    serde_json::from_slice(&result.bytes()?).map_err(|error| {
                        invalid(format!("invalid ffprobe stream manifest: {error}"))
                    })?;
                if manifest.streams.is_empty() {
                    return Err(invalid("media container contains no streams"));
                }
                Ok((source, manifest.streams))
            });
        let (source, streams) = match result {
            Ok(result) => result,
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(());
            }
        };
        finding
            .evidence
            .push("container extent checked and tracks identified by the selected demuxer");
        let container = self.report.findings.len();
        self.report.findings.push(finding);
        for stream in streams {
            let mut finding = Finding::new(id, "media-track", offset);
            finding.container_offset = Some(offset);
            finding.name = Some(format!(
                "{} {}",
                stream.codec_name.as_deref().unwrap_or("stream"),
                stream.index
            ));
            let result = (|| {
                self.budget.charge_entry()?;
                let (muxer, extension) = stream.output()?;
                let selector = format!("0:{}", stream.index);
                let output = sandbox::run(
                    &source,
                    "ffmpeg",
                    &[
                        "-nostdin",
                        "-v",
                        "error",
                        "-protocol_whitelist",
                        "file,pipe",
                        "-f",
                        format.demuxer(),
                        "-i",
                        "/input",
                        "-map",
                        &selector,
                        "-c",
                        "copy",
                        "-f",
                        muxer,
                        "pipe:1",
                    ],
                    u64::MAX,
                    self.directory,
                    &mut self.budget,
                )?;
                if output.length == 0 {
                    return Err(invalid("FFmpeg returned an empty track"));
                }
                let output =
                    self.store_with_extension(id, output.output(&self.budget)?, extension)?;
                if muxer == "matroska" {
                    self.remuxed_media.insert(output);
                }
                finding.output = Some(output);
                finding
                    .evidence
                    .push("selected media track exported with codec copy");
                Ok(())
            })();
            if let Err(error) = result {
                let stop = matches!(error, Problem::Limited(reason) if reason != crate::OUTPUT_FILE_COUNT_LIMIT);
                finding.failed(error)?;
                self.report.findings[container].status = Status::Partial;
                self.report.findings.push(finding);
                if stop {
                    break;
                }
                continue;
            }
            self.report.findings.push(finding);
        }
        Ok(())
    }
}

impl Stream {
    fn output(&self) -> Result<(&'static str, &'static str), Problem> {
        if self
            .disposition
            .as_ref()
            .is_some_and(|disposition| disposition.attached_pic != 0)
        {
            let extension = match self.codec_name.as_deref() {
                Some("mjpeg") => "jpg",
                Some("png") => "png",
                Some("webp") => "webp",
                _ => return Err(Problem::Unsupported("media cover image codec".into())),
            };
            return Ok(("image2pipe", extension));
        }
        match self.codec_type.as_deref() {
            Some("audio") => Ok(("matroska", "mka")),
            Some("video" | "subtitle") => Ok(("matroska", "mkv")),
            Some("attachment") => {
                let name = self.tags.as_ref().and_then(|tags| tags.get("filename"));
                Err(Problem::Unsupported(format!(
                    "media attachment stream {}",
                    name.map_or("", String::as_str)
                )))
            }
            _ => Err(Problem::Unsupported("unknown media stream type".into())),
        }
    }
}

fn avi(reader: &mut impl Read, available: u64) -> Result<u64, Problem> {
    let mut header = [0; 12];
    reader.read_exact(&mut header)?;
    let length = u64::from(le32(&header, 4)) + 8;
    if &header[..4] != b"RIFF" || &header[8..] != AVI || length < 12 || length > available {
        return Err(invalid("invalid AVI RIFF extent"));
    }
    Ok(length)
}

fn ogg(reader: &mut impl Read, available: u64, budget: &mut Budget) -> Result<u64, Problem> {
    let mut active = HashMap::<u32, u32>::new();
    let mut position = 0;
    let mut page = vec![0; 27];
    while available - position >= 4 {
        budget.check_time()?;
        reader.read_exact(&mut page[..4])?;
        if &page[..4] != OGG {
            break;
        }
        budget.charge_entry()?;
        reader.read_exact(&mut page[4..27])?;
        let count = usize::from(page[26]);
        page.resize(27 + count, 0);
        reader.read_exact(&mut page[27..])?;
        let size: usize = page[27..].iter().map(|&byte| usize::from(byte)).sum();
        let data_start = page.len();
        page.resize(data_start + size, 0);
        reader.read_exact(&mut page[data_start..])?;
        if page[4] != 0 || page[5] & !7 != 0 {
            return Err(invalid("invalid Ogg page version or flags"));
        }
        let expected = le32(&page, 22);
        page[22..26].fill(0);
        let actual = page.iter().fold(0u32, |crc, &byte| {
            (crc << 8) ^ OGG_CRC[((crc >> 24) as u8 ^ byte) as usize]
        });
        if expected != actual {
            return Err(invalid("Ogg page CRC mismatch"));
        }
        let serial = le32(&page, 14);
        let sequence = le32(&page, 18);
        if page[5] & 2 != 0 {
            if sequence != 0 || page[5] & 1 != 0 || active.insert(serial, 1).is_some() {
                return Err(invalid("invalid Ogg beginning-of-stream page"));
            }
        } else {
            let next = active
                .get_mut(&serial)
                .ok_or_else(|| invalid("missing Ogg beginning-of-stream page"))?;
            if sequence != *next {
                return Err(invalid("Ogg page sequence discontinuity"));
            }
            *next = next.wrapping_add(1);
        }
        if page[5] & 4 != 0 {
            active.remove(&serial);
        }
        position += page.len() as u64;
        page.truncate(27);
    }
    if position == 0 || !active.is_empty() {
        return Err(invalid("missing Ogg end-of-stream page"));
    }
    Ok(position)
}

const OGG_CRC: [u32; 256] = {
    let mut table = [0; 256];
    let mut index = 0;
    while index < table.len() {
        let mut crc = (index as u32) << 24;
        let mut bit = 0;
        while bit < 8 {
            crc = (crc << 1) ^ if crc >> 31 != 0 { 0x04c1_1db7 } else { 0 };
            bit += 1;
        }
        table[index] = crc;
        index += 1;
    }
    table
};

fn bmff(
    reader: &mut range::Reader<'_>,
    available: u64,
    budget: &mut Budget,
) -> Result<u64, Problem> {
    let mut position = 0;
    let mut movie = false;
    let mut media = false;
    while available - position >= 8 {
        budget.check_time()?;
        reader.seek(SeekFrom::Start(position))?;
        let mut header = [0; 8];
        reader.read_exact(&mut header)?;
        let kind: [u8; 4] = header[4..].try_into().unwrap();
        if position == 0 && &kind != b"ftyp" {
            return Err(invalid("ISO BMFF file type box required"));
        }
        if !matches!(
            &kind,
            b"ftyp"
                | b"free"
                | b"wide"
                | b"skip"
                | b"moov"
                | b"mdat"
                | b"moof"
                | b"sidx"
                | b"styp"
                | b"mfra"
                | b"uuid"
                | b"meta"
        ) {
            break;
        }
        budget.charge_entry()?;
        let size = u64::from(u32::from_be_bytes(header[..4].try_into().unwrap()));
        let (size, minimum) = match size {
            0 => (available - position, 8),
            1 => {
                reader.read_exact(&mut header)?;
                (u64::from_be_bytes(header), 16)
            }
            _ => (size, 8),
        };
        if size < minimum || size > available - position {
            return Err(invalid("ISO BMFF box outside source bounds"));
        }
        movie |= &kind == b"moov";
        media |= &kind == b"mdat";
        position += size;
    }
    if !movie || !media {
        return Err(invalid("ISO BMFF movie or media data missing"));
    }
    Ok(position)
}

fn ebml(reader: &mut range::Reader<'_>, available: u64, root: bool) -> Result<u64, Problem> {
    let mut id = [0; 4];
    reader.read_exact(&mut id)?;
    if id != EBML {
        return Err(invalid("invalid EBML magic"));
    }
    let length = vint(reader)?.ok_or_else(|| invalid("unknown EBML header length"))?;
    if length > 4096 {
        return Err(Problem::Limited("EBML header size"));
    }
    let mut header = vec![0; length as usize];
    reader.read_exact(&mut header)?;
    if !memchr::memmem::find_iter(&header, b"\x42\x82").any(|offset| {
        header
            .get(offset + 2..)
            .is_some_and(|tail| tail.starts_with(b"\x88matroska") || tail.starts_with(b"\x84webm"))
    }) {
        return Err(invalid("unknown EBML document type"));
    }
    reader.read_exact(&mut id)?;
    if id != *b"\x18\x53\x80\x67" {
        return Err(invalid("missing Matroska segment"));
    }
    let length = vint(reader)?;
    let start = reader.stream_position()?;
    match length {
        Some(length) if length <= available - start => Ok(start + length),
        None if root => Ok(available),
        None => Err(Problem::Unsupported(
            "embedded Matroska segment has unknown extent".into(),
        )),
        _ => Err(invalid("Matroska segment exceeds source bounds")),
    }
}

fn vint(reader: &mut impl Read) -> Result<Option<u64>, Problem> {
    let mut byte = [0; 1];
    reader.read_exact(&mut byte)?;
    let leading = byte[0].leading_zeros();
    if leading >= 8 {
        return Err(invalid("invalid EBML variable integer"));
    }
    let mut value = u64::from(byte[0] & (0x7f >> leading));
    for _ in 0..leading {
        reader.read_exact(&mut byte)?;
        value = value << 8 | u64::from(byte[0]);
    }
    let sentinel = (1u64 << ((leading + 1) * 7)) - 1;
    Ok((value != sentinel).then_some(value))
}
