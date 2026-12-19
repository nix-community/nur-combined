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
                let Some(decoded) = decode_base64(&bytes) else {
                    return Ok(false);
                };
                if !decoded.marked && !plausible_payload(&decoded.bytes) {
                    return Ok(false);
                }
                finding.profile = Some(decoded.alphabet);
                (
                    decoded.bytes,
                    "bin",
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
