use std::fs::File;
use std::io;

use mail_parser::MessageParser;

use crate::{Engine, Finding, Problem, Span, Status, invalid, read_at};

pub(crate) const MAGIC: &[u8] = b"MIME-Version:";
const MESSAGE_LIMIT: u64 = 32 * 1024 * 1024;
const HEADER_PROBE: usize = 8192;

pub(crate) fn plausible_root(file: &mut File, size: u64) -> io::Result<bool> {
    let mut bytes = [0; HEADER_PROBE];
    let data = &mut bytes[..size.min(HEADER_PROBE as u64) as usize];
    read_at(file, 0, data)?;
    let mut mime = false;
    for line in data.split(|&byte| byte == b'\n') {
        let line = line.strip_suffix(b"\r").unwrap_or(line);
        if line.is_empty() {
            break;
        }
        if matches!(line[0], b' ' | b'\t') {
            continue;
        }
        let Some(separator) = memchr::memchr(b':', line) else {
            return Ok(false);
        };
        let name = &line[..separator];
        if name.is_empty() || !name.iter().all(|byte| byte.is_ascii_graphic()) {
            return Ok(false);
        }
        mime |= name.eq_ignore_ascii_case(b"MIME-Version")
            || name.eq_ignore_ascii_case(b"Content-Type")
                && line[separator + 1..]
                    .trim_ascii_start()
                    .get(..10)
                    .is_some_and(|kind| kind.eq_ignore_ascii_case(b"multipart/"));
    }
    Ok(mime)
}

impl Engine<'_> {
    pub(crate) fn extract_mime(
        &mut self,
        id: usize,
        file: &mut File,
        size: u64,
        offset: u64,
    ) -> io::Result<Option<Span>> {
        let mut parent = Finding::new(id, "mime", offset);
        let available = size - offset;
        let parsed = (|| {
            self.budget.check_time()?;
            let count = available.min(MESSAGE_LIMIT).min(self.budget.decoder_left);
            if count == 0 {
                return Err(Problem::Limited("MIME input byte budget"));
            }
            let mut bytes = vec![0; count as usize];
            read_at(file, offset, &mut bytes)?;
            self.budget.decoder_left -= count;
            let parser = MessageParser::new()
                .max_parts(self.budget.entries_left.clamp(1, 4096))
                .max_depth(16)
                .max_encoded_nesting(1);
            let parsed = parser
                .parse_owned(bytes)
                .ok_or_else(|| invalid("invalid MIME message headers"))?;
            let root = parsed.root_part();
            if !root.is_multipart()
                && !parsed
                    .mime_version()
                    .is_some_and(|version| version.trim() == "1.0")
            {
                return Ok(None);
            }
            let length = match root.boundary() {
                Some(boundary) => close(parsed.raw(), root.offset_body() as usize, boundary)
                    .ok_or_else(|| {
                        if count < available {
                            Problem::Limited("MIME message byte budget")
                        } else {
                            invalid("closing MIME multipart boundary missing")
                        }
                    })?,
                None if root.is_multipart() => {
                    return Err(invalid("MIME multipart boundary missing"));
                }
                None if offset != 0 => return Ok(None),
                None if count < available => {
                    return Err(Problem::Limited("MIME message byte budget"));
                }
                None if root.content_type().is_none() && root.content_disposition().is_none() => {
                    return Ok(None);
                }
                None => count as usize,
            };
            parent.span = Some(Span {
                offset,
                length: length as u64,
            });
            if root.has_problems() {
                parent.status = Status::Partial;
                parent.detail = Some("MIME parser reported an incomplete message structure".into());
            }
            parent
                .evidence
                .push("MIME headers and any multipart closing delimiter checked");
            Ok(Some(parsed))
        })();
        let message = match parsed {
            Ok(Some(message)) => message,
            Ok(None) => return Ok(None),
            Err(error) => {
                parent.failed(error)?;
                self.report.findings.push(parent);
                return Ok(None);
            }
        };
        let span = parent.span.unwrap();
        let index = self.report.findings.len();
        self.report.findings.push(parent);
        for part in message.root().parts() {
            if part.is_multipart()
                || !(part.is_attachment()
                    || part.is_message()
                    || part.attachment_name().is_some()
                    || part.content_location().is_some()
                    || part.content_id().is_some())
            {
                continue;
            }
            let start = u64::from(part.offset_body());
            let end = u64::from(part.offset_end());
            let mut finding = Finding::new(id, "mime-part", offset + start);
            finding.container_offset = Some(offset);
            finding.name = part
                .attachment_name()
                .or_else(|| part.content_location())
                .or_else(|| part.content_id())
                .map(str::to_owned);
            let result = (|| {
                self.budget.charge_entry()?;
                self.budget.check_time()?;
                if start > end || end > span.length {
                    return Err(invalid("MIME part outside its verified message range"));
                }
                finding.span = Some(Span {
                    offset: offset + start,
                    length: end - start,
                });
                if part.has_problems() {
                    return Err(invalid("damaged MIME part structure"));
                }
                if !part.has_known_transfer_encoding() {
                    return Err(Problem::Unsupported(
                        "unknown MIME transfer encoding".into(),
                    ));
                }
                let (payload, problems) = part.decoded_checked();
                if !problems.is_empty() {
                    return Err(invalid("invalid MIME part transfer encoding"));
                }
                finding.output = Some(self.store_bytes(id, &payload)?);
                finding
                    .evidence
                    .push("MIME part boundaries and transfer encoding checked");
                Ok(())
            })();
            if let Err(error) = result {
                finding.failed(error)?;
                self.report.findings[index].status = Status::Partial;
            }
            self.report.findings.push(finding);
        }
        Ok(Some(span))
    }
}

fn close(message: &[u8], start: usize, boundary: &str) -> Option<usize> {
    let boundary = boundary.as_bytes();
    if boundary.is_empty()
        || boundary.len() > 70
        || boundary
            .iter()
            .any(|&byte| !byte.is_ascii() || byte.is_ascii_control())
    {
        return None;
    }
    let mut position = start;
    for line in message.get(start..)?.split_inclusive(|&byte| byte == b'\n') {
        position += line.len();
        if let Some(rest) = line
            .strip_prefix(b"--")
            .and_then(|rest| rest.strip_prefix(boundary))
            .and_then(|rest| rest.strip_prefix(b"--"))
            && rest
                .iter()
                .all(|&byte| matches!(byte, b' ' | b'\t' | b'\r' | b'\n'))
        {
            return Some(position);
        }
    }
    None
}
