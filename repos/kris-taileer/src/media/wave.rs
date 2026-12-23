use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom};

use crate::{
    Budget, Codec, Coverage, Engine, Finding, Problem, Span, Status, StegoInfo, archive, invalid,
    le16, le32, range, stego,
};

pub(crate) const MARKER: &[u8] = b"WAVE";

struct Layout {
    length: u64,
    samples: Span,
    format: Audio,
}

struct Audio {
    kind: &'static str,
    channels: u16,
    bits: u16,
    rate: u32,
    align: u16,
}

impl Engine<'_> {
    pub(crate) fn extract_wave(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        covered: &mut Coverage,
    ) -> io::Result<()> {
        let available = size - offset;
        let mut parent = Finding::new(id, "wave", offset);
        let mut input_range = range::Reader::new(
            input,
            Span {
                offset,
                length: available,
            },
            &self.budget,
        );
        let layout = probe(&mut input_range, available, &mut self.budget);
        let limited = input_range.finish(&mut self.budget);
        let layout = match limited.map_or(layout, |reason| Err(Problem::Limited(reason))) {
            Ok(layout) => layout,
            Err(error) => {
                parent.failed(error)?;
                self.report.findings.push(parent);
                return Ok(());
            }
        };
        parent.span = Some(Span {
            offset,
            length: layout.length,
        });
        parent.profile = Some(layout.format.kind);
        parent
            .evidence
            .push("WAVE container extent, format and sample alignment checked");
        let span = Span {
            offset: offset + layout.samples.offset,
            length: layout.samples.length,
        };
        let mut entry = Finding::new(id, "wave-data", span.offset);
        entry.span = Some(span);
        entry.container_offset = Some(offset);
        entry.detail = Some(format!(
            "{} channels, {} Hz, {} bits per sample",
            layout.format.channels, layout.format.rate, layout.format.bits,
        ));
        match self
            .decode(input, span, Codec::Stored, Some(span.length))
            .and_then(|decoded| {
                if decoded.read != span.length {
                    return Err(invalid("truncated WAVE samples"));
                }
                self.store_with_extension(id, decoded.output, "pcm")
            }) {
            Ok(output) => entry.output = Some(output),
            Err(error) => {
                entry.failed(error)?;
                parent.status = Status::Partial;
            }
        }
        covered.retain_output(&entry);
        self.report.findings.extend([parent, entry]);
        if self.report.stego_analysis && layout.format.kind == "pcm" {
            self.extract_wave_lsb(id, input, span, &layout.format)?;
        }
        Ok(())
    }

    fn extract_wave_lsb(
        &mut self,
        id: usize,
        input: &mut File,
        span: Span,
        format: &Audio,
    ) -> io::Result<()> {
        const INPUT_LIMIT: u64 = 8 * 1024 * 1024;
        const CHANNELS: [&str; 8] = [
            "channel-1",
            "channel-2",
            "channel-3",
            "channel-4",
            "channel-5",
            "channel-6",
            "channel-7",
            "channel-8",
        ];
        let align = u64::from(format.align);
        let length = span.length.min(INPUT_LIMIT);
        let sampled = Span {
            offset: span.offset,
            length: length - length % align,
        };
        let width = usize::from(format.bits.div_ceil(8));
        let mut emitted = std::collections::HashSet::new();
        let result = (|| {
            let audio = archive::archive_bytes(input, sampled, &mut self.budget)?;
            self.visual(
                id,
                sampled,
                &audio,
                Some((format.rate, format.channels, format.bits)),
            )?;
            let channels = usize::from(format.channels);
            let views = std::iter::once(("interleaved", 0, width)).chain(
                CHANNELS[..channels.min(CHANNELS.len())]
                    .iter()
                    .enumerate()
                    .filter(|_| channels > 1)
                    .map(|(channel, &name)| (name, channel * width, usize::from(format.align))),
            );
            for (selection, start, stride) in views {
                let Some(samples) = audio.get(start..) else {
                    continue;
                };
                let count = samples.len().div_ceil(stride) / 8;
                if count == 0 {
                    continue;
                }
                for lsb_first in [true, false] {
                    self.budget.check_time()?;
                    self.budget.scan_left = self
                        .budget
                        .scan_left
                        .checked_sub(count as u64)
                        .ok_or(Problem::Limited("WAVE LSB scan byte budget"))?;
                    let mut packed = Vec::with_capacity(count);
                    let mut bits = samples.iter().step_by(stride);
                    for index in 0..count {
                        if index % 16384 == 0 {
                            self.budget.check_time()?;
                        }
                        let mut byte = 0;
                        for bit in 0..8 {
                            let shift = if lsb_first { bit } else { 7 - bit };
                            byte |= (bits.next().unwrap() & 1) << shift;
                        }
                        packed.push(byte);
                    }

                    for hit in crate::text_layers::find_text(&packed) {
                        self.budget.charge_candidate()?;
                        let Some(output) = self.emit_text_hit(id, &hit)? else {
                            continue;
                        };
                        if emitted.insert(output) {
                            let mut finding = Finding::new(id, "wave-lsb", sampled.offset);
                            finding.span = Some(sampled);
                            finding.output = Some(output);
                            finding.profile = Some(hit.format);
                            finding.status = Status::Heuristic;
                            let mut transform = StegoInfo::new(
                                "pcm-sample-lsb",
                                selection,
                                "frame-order",
                                0,
                                1,
                                lsb_first,
                            );
                            transform.derived_offset = Some(hit.offset);
                            transform.derived_length = Some(hit.length);
                            finding.stego = Some(transform);
                            finding
                                .evidence
                                .push("recognized text format in PCM sample bits");
                            self.report.findings.push(finding);
                        }
                    }
                    for (offset, kind) in stego::stream_signatures(&packed, packed.len()) {
                        self.budget.charge_candidate()?;
                        match self.validate_stego(&packed[offset..], kind) {
                            Ok((length, extension)) => self.publish_wave_lsb(
                                id,
                                sampled,
                                selection,
                                lsb_first,
                                &packed[offset..offset + length],
                                offset,
                                extension,
                                "payload structure validated in PCM sample bits",
                                &mut emitted,
                            )?,
                            Err(Problem::Invalid(_) | Problem::Unsupported(_)) => {}
                            Err(Problem::Io(error))
                                if error.kind() == io::ErrorKind::UnexpectedEof => {}
                            Err(error) => return Err(error),
                        }
                    }
                }
            }
            if sampled.length < span.length {
                return Err(Problem::Limited(
                    "WAVE LSB analysis examines the first 8 MiB",
                ));
            }
            Ok(())
        })();
        if let Err(error) = result {
            let mut finding = Finding::new(id, "wave-lsb", sampled.offset);
            finding.span = Some(sampled);
            finding.failed(error)?;
            self.report.findings.push(finding);
        }
        Ok(())
    }

    #[allow(clippy::too_many_arguments)]
    fn publish_wave_lsb(
        &mut self,
        id: usize,
        span: Span,
        selection: &'static str,
        lsb_first: bool,
        bytes: &[u8],
        offset: usize,
        extension: &str,
        evidence: &'static str,
        emitted: &mut std::collections::HashSet<usize>,
    ) -> Result<(), Problem> {
        let output = self.emit_bytes(id, bytes, extension)?;
        if emitted.insert(output) {
            let mut finding = Finding::new(id, "wave-lsb", span.offset);
            finding.span = Some(span);
            finding.output = Some(output);
            let mut transform =
                StegoInfo::new("pcm-sample-lsb", selection, "frame-order", 0, 1, lsb_first);
            transform.derived_offset = Some(offset);
            transform.derived_length = Some(bytes.len());
            finding.stego = Some(transform);
            finding.evidence.push(evidence);
            self.report.findings.push(finding);
        }
        Ok(())
    }
}

fn probe(
    reader: &mut range::Reader<'_>,
    available: u64,
    budget: &mut Budget,
) -> Result<Layout, Problem> {
    let mut header = [0; 12];
    reader.read_exact(&mut header)?;
    if &header[8..] != MARKER {
        return Err(invalid("invalid WAVE form marker"));
    }
    let mut position = 12;
    let mut rf_samples = None;
    let mut rf_size = None;
    let size = match &header[..4] {
        b"RIFF" => u64::from(le32(&header, 4)),
        b"RF64" => {
            let mut ds64 = [0; 36];
            reader.read_exact(&mut ds64)?;
            let length = u64::from(le32(&ds64, 4));
            if &ds64[..4] != b"ds64" || le32(&header, 4) != u32::MAX || length < 28 {
                return Err(invalid("missing or invalid RF64 ds64 chunk"));
            }
            if le32(&ds64, 32) != 0 {
                return Err(Problem::Unsupported(
                    "RF64 additional size table entries".into(),
                ));
            }
            position += 8 + length.next_multiple_of(2);
            rf_size = Some(u64::from_le_bytes(ds64[16..24].try_into().unwrap()));
            rf_samples = Some(u64::from_le_bytes(ds64[24..32].try_into().unwrap()));
            u64::from_le_bytes(ds64[8..16].try_into().unwrap())
        }
        _ => return Err(invalid("invalid RIFF header")),
    };
    let end = size
        .checked_add(8)
        .filter(|&end| end <= available && end >= position)
        .ok_or_else(|| invalid("WAVE extent exceeds bounded input"))?;
    let mut audio = None;
    let mut samples = None;
    while position < end {
        budget.check_time()?;
        budget.charge_entry()?;
        if end - position < 8 {
            return Err(invalid("truncated WAVE chunk"));
        }
        reader.seek(SeekFrom::Start(position))?;
        let mut chunk = [0; 8];
        reader.read_exact(&mut chunk)?;
        let start = position + 8;
        let mut length = u64::from(le32(&chunk, 4));
        if &chunk[..4] == b"data" && length == u64::from(u32::MAX) {
            length = rf_size
                .take()
                .ok_or_else(|| invalid("missing RF64 data size"))?;
        }
        position = length
            .checked_next_multiple_of(2)
            .and_then(|length| start.checked_add(length))
            .filter(|&end_of_chunk| end_of_chunk <= end)
            .ok_or_else(|| invalid("WAVE chunk exceeds its container"))?;
        match &chunk[..4] {
            b"fmt " if audio.is_none() => audio = Some(audio_format(reader, length)?),
            b"data" if samples.is_none() => {
                samples = Some(Span {
                    offset: start,
                    length,
                })
            }
            b"fmt " | b"data" => return Err(invalid("duplicate WAVE format or data chunk")),
            _ => (),
        }
    }
    let format = audio.ok_or_else(|| invalid("missing WAVE format chunk"))?;
    let samples = samples.ok_or_else(|| invalid("missing WAVE sample data chunk"))?;
    let align = u64::from(format.align);
    if !samples.length.is_multiple_of(align)
        || rf_samples.is_some_and(|count| count != 0 && count != samples.length / align)
    {
        return Err(invalid("WAVE sample length or count mismatch"));
    }
    Ok(Layout {
        length: end,
        samples,
        format,
    })
}

fn audio_format(reader: &mut impl Read, length: u64) -> Result<Audio, Problem> {
    let mut header = [0; 40];
    if length < 16 {
        return Err(invalid("truncated WAVE format"));
    }
    let read = length.min(header.len() as u64) as usize;
    reader.read_exact(&mut header[..read])?;
    let mut code = le16(&header, 0);
    if code == 0xfffe {
        if read != 40
            || le16(&header, 16) < 22
            || &header[26..] != b"\0\0\0\0\x10\0\x80\0\0\xaa\0\x38\x9b\x71"
        {
            return Err(Problem::Unsupported("WAVE extended sample subtype".into()));
        }
        code = le16(&header, 24);
    }
    let kind = match code {
        1 => "pcm",
        3 => "ieee-float",
        _ => return Err(Problem::Unsupported(format!("WAVE sample encoding {code}"))),
    };
    let channels = le16(&header, 2);
    let rate = le32(&header, 4);
    let align = le16(&header, 12);
    let bits = le16(&header, 14);
    if channels == 0
        || rate == 0
        || bits == 0
        || bits > 64
        || u32::from(channels) * u32::from(bits.div_ceil(8)) != u32::from(align)
        || u64::from(rate) * u64::from(align) != u64::from(le32(&header, 8))
        || code == 3 && !matches!(bits, 32 | 64)
    {
        return Err(invalid("inconsistent WAVE audio parameters"));
    }
    Ok(Audio {
        kind,
        channels,
        bits,
        rate,
        align,
    })
}
