use std::fs::File;
use std::io;

use base64::{Engine as _, engine::general_purpose};

use crate::{Engine, Finding, Problem, Span, archive, invalid, read_at, stego};

const TEXT_LIMIT: u64 = 1024 * 1024;
const SVG_NS: &str = "http://www.w3.org/2000/svg";

impl Engine<'_> {
    pub(crate) fn extract_text_layers(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
    ) -> io::Result<()> {
        if !(8..=TEXT_LIMIT).contains(&size) {
            return Ok(());
        }
        let mut prefix = [0; 128];
        let sample = &mut prefix[..size.min(128) as usize];
        read_at(input, 0, sample)?;
        let clean = sample.strip_prefix(b"\xef\xbb\xbf").unwrap_or(sample);
        let first = clean
            .iter()
            .copied()
            .find(|byte| !byte.is_ascii_whitespace());
        let format = if first == Some(b'<') {
            "svg-text"
        } else if clean.iter().copied().all(base64_byte) {
            "base64"
        } else {
            return Ok(());
        };

        let span = Span {
            offset: 0,
            length: size,
        };
        let mut finding = Finding::new(id, format, 0);
        finding.span = Some(span);
        let result = (|| {
            let bytes = archive::archive_bytes(input, span, &mut self.budget)?;
            let (data, extension, evidence) = if format == "svg-text" {
                let Some((text, compact)) = svg_text(&bytes)? else {
                    return Ok(false);
                };
                if compact {
                    finding.profile = Some("compact-token");
                }
                (
                    text.into_bytes(),
                    "txt",
                    "SVG text and tspan character data read in document order",
                )
            } else {
                if let Some(decoded) =
                    decode_hex(bytes.trim_ascii()).filter(|data| credible_decoded(data))
                {
                    finding.format = "hex";
                    self.budget.charge_candidate()?;
                    let hit = TextHit {
                        offset: 0,
                        length: bytes.len(),
                        format: "hex",
                        extension: extension(&decoded),
                        bytes: decoded,
                    };
                    let Some(output) = self.emit_text_hit(id, &hit)? else {
                        return Ok(false);
                    };
                    finding.output = Some(output);
                    finding.evidence.push("complete hexadecimal input decoded");
                    return Ok(true);
                }
                let Some(decoded) = decode_base64(&bytes) else {
                    return Ok(false);
                };
                if !decoded.marked && !plausible_payload(&decoded.bytes) {
                    return Ok(false);
                }
                finding.profile = Some(decoded.alphabet);
                let mut extension = extension(&decoded.bytes);
                if let Some((_, kind)) = stego::signatures(&decoded.bytes)
                    .into_iter()
                    .find(|(offset, _)| *offset == 0)
                {
                    extension = match self.validate_stego(&decoded.bytes, kind) {
                        Ok((length, extension)) if length == decoded.bytes.len() => extension,
                        Ok(_) | Err(Problem::Invalid(_) | Problem::Unsupported(_)) => "bin",
                        Err(Problem::Io(error)) if error.kind() == io::ErrorKind::UnexpectedEof => {
                            "bin"
                        }
                        Err(error) => return Err(error),
                    };
                }
                (
                    decoded.bytes,
                    extension,
                    "complete canonical Base64 input decoded",
                )
            };
            self.budget.charge_candidate()?;
            finding.output = Some(self.emit_bytes(id, &data, extension)?);
            finding.evidence.push(evidence);
            Ok(true)
        })();
        match result {
            Ok(false) => return Ok(()),
            Ok(true) => {}
            Err(error) => finding.failed(error)?,
        }
        self.report.findings.push(finding);
        Ok(())
    }
}

fn base64_byte(byte: u8) -> bool {
    byte.is_ascii_alphanumeric()
        || byte.is_ascii_whitespace()
        || matches!(byte, b'+' | b'/' | b'-' | b'_' | b'=')
}

struct DecodedText {
    bytes: Vec<u8>,
    alphabet: &'static str,
    marked: bool,
}

fn decode_base64(bytes: &[u8]) -> Option<DecodedText> {
    let bytes = bytes.strip_prefix(b"\xef\xbb\xbf").unwrap_or(bytes);
    let encoded: Vec<u8> = bytes
        .iter()
        .copied()
        .filter(|b| !b.is_ascii_whitespace())
        .collect();
    if encoded.len() < 8 || !encoded.iter().copied().all(base64_byte) {
        return None;
    }
    let url = encoded.iter().any(|b| matches!(b, b'-' | b'_'));
    let padded = encoded.contains(&b'=');
    let engine = match (url, padded) {
        (true, true) => &general_purpose::URL_SAFE,
        (true, false) => &general_purpose::URL_SAFE_NO_PAD,
        (false, true) => &general_purpose::STANDARD,
        (false, false) => &general_purpose::STANDARD_NO_PAD,
    };
    let decoded = engine.decode(&encoded).ok()?;
    let marked = padded;
    Some(DecodedText {
        bytes: decoded,
        alphabet: if url { "url-safe" } else { "standard" },
        marked,
    })
}

fn plausible_payload(bytes: &[u8]) -> bool {
    std::str::from_utf8(bytes).is_ok_and(|text| {
        text.chars()
            .all(|c| !c.is_control() || c.is_ascii_whitespace())
    }) || !stego::signatures(bytes).is_empty()
}

fn svg_text(bytes: &[u8]) -> Result<Option<(String, bool)>, Problem> {
    let bytes = bytes.strip_prefix(b"\xef\xbb\xbf").unwrap_or(bytes);
    let Ok(xml) = std::str::from_utf8(bytes) else {
        return Ok(None);
    };
    let options = roxmltree::ParsingOptions {
        nodes_limit: 65_536,
        allow_dtd: false,
        ..roxmltree::ParsingOptions::default()
    };
    let document = match roxmltree::Document::parse_with_options(xml, options) {
        Ok(document) => document,
        Err(error) if xml.contains("<svg") => return Err(invalid(error.to_string())),
        Err(_) => return Ok(None),
    };
    let root = document.root_element();
    let namespace = root.tag_name().namespace();
    if root.tag_name().name() != "svg" || !matches!(namespace, None | Some(SVG_NS)) {
        return Ok(None);
    }
    let mut text = String::new();
    let mut previous_element = None;
    for part in root.descendants().filter(|node| node.is_text()) {
        let mut text_element = None;
        let visible_element = part
            .ancestors()
            .filter(|node| node.is_element())
            .all(|node| {
                let tag = node.tag_name();
                if tag.namespace() != namespace {
                    return false;
                }
                match tag.name() {
                    "text" => text_element = Some(node.id()),
                    "script" | "style" | "foreignObject" | "desc" | "title" | "metadata" => {
                        return false;
                    }
                    _ => {}
                }
                true
            });
        if visible_element && let Some(element) = text_element {
            if previous_element.is_some_and(|previous| previous != element) {
                text.push('\n');
            }
            previous_element = Some(element);
            text.push_str(part.text().unwrap_or_default());
        }
    }
    let text = text.trim();
    if text.is_empty() {
        return Ok(None);
    }
    let compact: String = text.chars().filter(|c| !c.is_ascii_whitespace()).collect();
    if compact != text
        && stego::braced_token(compact.as_bytes()).is_some_and(|span| span.len() == compact.len())
    {
        return Ok(Some((compact, true)));
    }
    Ok(Some((text.into(), false)))
}

pub(crate) struct TextHit {
    pub offset: usize,
    pub length: usize,
    pub format: &'static str,
    pub extension: &'static str,
    pub bytes: Vec<u8>,
}

fn xml_document(bytes: &[u8]) -> bool {
    std::str::from_utf8(bytes).is_ok_and(|text| {
        roxmltree::Document::parse_with_options(
            text,
            roxmltree::ParsingOptions {
                nodes_limit: 8192,
                allow_dtd: false,
                ..Default::default()
            },
        )
        .is_ok()
    })
}

fn json_document(bytes: &[u8]) -> bool {
    matches!(bytes.first(), Some(b'{' | b'['))
        && serde_json::from_slice::<serde_json::Value>(bytes).is_ok()
}

fn extension(bytes: &[u8]) -> &'static str {
    if json_document(bytes) {
        return "json";
    }
    if xml_document(bytes) {
        return if bytes.windows(4).any(|s| s == b"<svg") {
            "svg"
        } else {
            "xml"
        };
    }
    if valid_url(bytes) {
        return "url";
    }
    if let Some((_, kind)) = stego::signatures(bytes)
        .into_iter()
        .find(|(offset, _)| *offset == 0)
    {
        return match kind {
            stego::Payload::Image(kind) => kind.extension(),
            stego::Payload::Gzip => "gz",
            stego::Payload::Zlib => "zlib",
            stego::Payload::Zip => "zip",
            stego::Payload::Archive { seven: true } => "7z",
            stego::Payload::Archive { seven: false } => "rar",
        };
    }
    if plausible_payload(bytes) {
        "txt"
    } else {
        "bin"
    }
}

fn valid_url(bytes: &[u8]) -> bool {
    let Some(rest) = bytes
        .strip_prefix(b"https://")
        .or_else(|| bytes.strip_prefix(b"http://"))
    else {
        return false;
    };
    let host = rest
        .split(|b| matches!(b, b'/' | b'?' | b'#'))
        .next()
        .unwrap_or_default();
    host.contains(&b'.')
        && host.first().is_some_and(u8::is_ascii_alphanumeric)
        && host
            .iter()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'-' | b':'))
        && rest.iter().all(|b| b.is_ascii_graphic())
}

fn decode_hex(bytes: &[u8]) -> Option<Vec<u8>> {
    let bytes = bytes.strip_prefix(b"0x").unwrap_or(bytes);
    if bytes.len() < 16 || bytes.len() % 2 != 0 {
        return None;
    }
    bytes
        .chunks_exact(2)
        .map(|pair| {
            let high = (pair[0] as char).to_digit(16)?;
            let low = (pair[1] as char).to_digit(16)?;
            Some((high * 16 + low) as u8)
        })
        .collect()
}

fn credible_decoded(bytes: &[u8]) -> bool {
    extension(bytes) != "bin"
        && (stego::braced_token(bytes).is_some()
            || json_document(bytes)
            || xml_document(bytes)
            || valid_url(bytes)
            || stego::text_hint(bytes).is_some()
            || stego::signatures(bytes)
                .iter()
                .any(|(offset, _)| *offset == 0))
}

fn encoded_byte(b: u8) -> bool {
    b.is_ascii_alphanumeric() || b"+/-_=".contains(&b)
}

pub(crate) fn find_text(bytes: &[u8]) -> Vec<TextHit> {
    let mut hits = Vec::new();
    if bytes.iter().all(|b| *b == 0 || *b == 255) {
        return hits;
    }
    let mut cursor = 0;

    while cursor < bytes.len() && hits.len() < 16 {
        let start = cursor;
        let byte = bytes[start];
        cursor += 1;
        if !byte.is_ascii_graphic() {
            continue;
        }
        let tail = &bytes[start..];
        let direct = if tail.starts_with(b"http://") || tail.starts_with(b"https://") {
            let length = tail
                .iter()
                .take(4096)
                .take_while(|b| b.is_ascii_graphic() && !b"\"'<>\\`".contains(b))
                .count();
            valid_url(&tail[..length]).then_some((length, "url", "url"))
        } else if matches!(byte, b'{' | b'[') {
            let mut parser = serde_json::Deserializer::from_slice(&tail[..tail.len().min(65536)])
                .into_iter::<serde_json::Value>();
            match parser.next() {
                Some(Ok(serde_json::Value::Object(_) | serde_json::Value::Array(_)))
                    if parser.byte_offset() >= 10 =>
                {
                    Some((parser.byte_offset(), "json", "json"))
                }
                _ => None,
            }
        } else if byte == b'<'
            && tail
                .get(1)
                .is_some_and(|b| b.is_ascii_alphabetic() || *b == b'?')
        {
            let window = &tail[..tail.len().min(65536)];
            let window = &window[..window
                .iter()
                .position(|b| b.is_ascii_control() && !b.is_ascii_whitespace())
                .unwrap_or(window.len())];
            memchr::memchr_iter(b'>', window).take(128).find_map(|end| {
                let part = &window[..=end];
                if part.len() >= 10
                    && (part.ends_with(b"/>") || part.windows(2).any(|s| s == b"</"))
                    && xml_document(part)
                {
                    Some((end + 1, "xml", extension(part)))
                } else {
                    None
                }
            })
        } else {
            None
        };
        if let Some((length, format, extension)) = direct {
            hits.push(TextHit {
                offset: start,
                length,
                format,
                extension,
                bytes: tail[..length].to_vec(),
            });
            cursor = start + length;
            continue;
        }
        if encoded_byte(byte) && (start == 0 || !encoded_byte(bytes[start - 1])) {
            let length = tail.iter().take_while(|&&b| encoded_byte(b)).count();
            if (8..=65536).contains(&length) {
                let encoded = &tail[..length];
                let decoded = decode_hex(encoded)
                    .filter(|v| credible_decoded(v))
                    .map(|v| ("hex", v))
                    .or_else(|| {
                        decode_base64(encoded)
                            .filter(|v| credible_decoded(&v.bytes))
                            .map(|v| ("base64", v.bytes))
                    });
                if let Some((format, data)) = decoded {
                    hits.push(TextHit {
                        offset: start,
                        length,
                        format,
                        extension: extension(&data),
                        bytes: data,
                    });
                }
            }
            cursor = start + length.max(1);
        }
        if byte == b'{' {
            let begin = bytes[..start]
                .iter()
                .rposition(|b| !b.is_ascii_alphanumeric() && !b"_-".contains(b))
                .map_or(0, |p| p + 1);
            let window = &bytes[begin..bytes.len().min(start + 130)];
            if let Some(range) = stego::braced_token(window)
                && range.start == 0
                && range.len() >= if begin < 64 { 10 } else { 16 }
                && window[range.clone()]
                    .iter()
                    .all(|b| b.is_ascii_alphanumeric() || b"{}_-.!".contains(b))
            {
                let length = range.len();
                hits.push(TextHit {
                    offset: begin,
                    length,
                    format: "stego-token",
                    extension: "txt",
                    bytes: window[range].to_vec(),
                });
                cursor = begin + length;
            }
        }
    }
    hits
}

impl Engine<'_> {
    pub(crate) fn carve_text(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
    ) -> Result<(), Problem> {
        let mut offset = 0;
        while offset < size {
            self.budget.check_time()?;
            let span = Span {
                offset,
                length: (size - offset).min(TEXT_LIMIT + 65536),
            };
            let bytes = archive::archive_bytes(input, span, &mut self.budget)?;
            stego::charge_view(&mut self.budget, &bytes)?;
            let trimmed = bytes.trim_ascii();
            if offset == 0 && span.length == size {
                let kind = if json_document(trimmed) {
                    Some("json")
                } else if xml_document(trimmed) {
                    Some("xml")
                } else if valid_url(trimmed) {
                    Some("url")
                } else {
                    None
                };
                if let Some(format) = kind {
                    let mut finding = Finding::new(id, format, 0);
                    finding.span = Some(span);
                    finding.evidence.push("complete text document recognized");
                    self.report.findings.push(finding);
                    return Ok(());
                }
            }
            let hits = find_text(&bytes);
            if hits.len() == 16 {
                self.note_limit(id, "text carving candidate count per scan window");
            }
            for hit in hits {
                let position = offset + hit.offset as u64;
                if hit.offset as u64 >= TEXT_LIMIT && offset + span.length < size {
                    continue;
                }
                if position == 0
                    && hit.length as u64 == size
                    && matches!(hit.format, "hex" | "base64")
                    || offset == 0 && span.length == size && hit.bytes == trimmed
                {
                    continue;
                }
                if position + hit.length as u64 == offset + span.length
                    && offset + span.length < size
                {
                    continue;
                }
                self.budget.charge_candidate()?;
                let mut finding = Finding::new(id, hit.format, position);
                finding.span = Some(Span {
                    offset: position,
                    length: hit.length as u64,
                });
                finding.status = crate::Status::Heuristic;
                let Some(output) = self.emit_text_hit(id, &hit)? else {
                    continue;
                };
                finding.output = Some(output);
                finding
                    .evidence
                    .push("bounded text format recognized at byte offset");
                self.report.findings.push(finding);
            }
            if offset + span.length == size {
                break;
            }
            offset += TEXT_LIMIT;
        }
        Ok(())
    }
}

impl Engine<'_> {
    pub(crate) fn emit_text_hit(
        &mut self,
        id: usize,
        hit: &TextHit,
    ) -> Result<Option<usize>, Problem> {
        if matches!(hit.format, "hex" | "base64")
            && !matches!(hit.extension, "txt" | "url" | "json" | "xml" | "svg")
        {
            let Some((_, kind)) = stego::signatures(&hit.bytes)
                .into_iter()
                .find(|(offset, _)| *offset == 0)
            else {
                return Ok(None);
            };
            match self.validate_stego(&hit.bytes, kind) {
                Ok((length, extension)) if length == hit.bytes.len() => {
                    return self.emit_bytes(id, &hit.bytes, extension).map(Some);
                }
                Ok(_) | Err(Problem::Invalid(_) | Problem::Unsupported(_)) => return Ok(None),
                Err(Problem::Io(error)) if error.kind() == io::ErrorKind::UnexpectedEof => {
                    return Ok(None);
                }
                Err(error) => return Err(error),
            }
        }
        self.emit_bytes(id, &hit.bytes, hit.extension).map(Some)
    }
}
