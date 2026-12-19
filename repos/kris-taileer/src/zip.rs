use std::fs::File;
use std::io::{self, Read, Seek};
use std::str;

use crate::{Budget, Codec, Problem, Span, invalid, le16, le32, read_at};

pub(crate) const END: &[u8; 4] = b"PK\x05\x06";
pub(crate) const END_HEADER_LEN: u64 = 22;
pub(crate) const LOCAL: &[u8; 4] = b"PK\x03\x04";
const CENTRAL: &[u8; 4] = b"PK\x01\x02";
const ZIP64_LOCATOR: &[u8; 4] = b"PK\x06\x07";
const ZIP64_END: &[u8; 4] = b"PK\x06\x06";

pub(crate) struct Archive {
    pub span: Span,
    pub entries: Vec<Entry>,
    central_offset: u64,
    local_headers: Vec<u64>,
}

pub(crate) struct Entry {
    pub name: String,
    pub method: u16,
    pub size: u64,
    pub compressed: u64,
    pub crc: u32,
    pub header_offset: u64,
    pub directory: bool,
    pub comment: Option<Span>,
    raw_name: Vec<u8>,
    flags: u16,
}

pub(crate) struct Member {
    pub data: Span,
    pub damaged_signature: Option<[u8; 4]>,
    pub recovered_local_fields: bool,
}

impl Archive {
    pub(crate) fn has_member(&self, name: &str) -> bool {
        self.entries
            .iter()
            .any(|entry| entry.name == name && !entry.directory)
    }

    pub(crate) fn package_profile(&self) -> Option<&'static str> {
        let layouts = [
            ("apk", "AndroidManifest.xml", "classes.dex"),
            ("apk", "AndroidManifest.xml", "resources.arsc"),
            ("docx", "[Content_Types].xml", "word/document.xml"),
            ("xlsx", "[Content_Types].xml", "xl/workbook.xml"),
            ("pptx", "[Content_Types].xml", "ppt/presentation.xml"),
        ];
        layouts.into_iter().find_map(|(profile, marker, member)| {
            (self.has_member(marker) && self.has_member(member)).then_some(profile)
        })
    }

    pub fn probe(
        input: &mut File,
        file_size: u64,
        end_offset: u64,
        budget: &mut Budget,
    ) -> Result<Self, Problem> {
        let header = Header::probe(input, file_size, end_offset)?;
        Self::read_directory(input, header, budget)
    }

    pub(crate) fn read_directory(
        input: &mut File,
        header: Header,
        budget: &mut Budget,
    ) -> Result<Self, Problem> {
        let Header {
            archive_end,
            start: origin,
            central_offset,
            directory,
        } = header;
        let mut entries = Vec::new();
        let mut first_header = central_offset;
        input.seek(io::SeekFrom::Start(central_offset))?;
        let mut next = central_offset;
        for _ in 0..directory.count {
            budget.check_time()?;
            budget.charge_entry()?;
            let mut info = [0; 46];
            if directory.end - next < info.len() as u64 {
                return Err(invalid("truncated ZIP directory entry"));
            }
            input.read_exact(&mut info)?;
            if &info[..4] != CENTRAL {
                return Err(invalid("invalid ZIP central directory signature"));
            }
            let name_size = usize::from(le16(&info, 28));
            let extra_size = u64::from(le16(&info, 30));
            let comment_size = u64::from(le16(&info, 32));
            if le16(&info, 34) != 0 {
                return Err(Problem::Unsupported("multi-disk ZIP entry".into()));
            }
            let record_len = 46 + name_size as u64 + extra_size + comment_size;
            if record_len > directory.end - next || name_size == 0 {
                return Err(invalid("invalid ZIP directory field lengths"));
            }
            if name_size > 4096 {
                return Err(Problem::Limited("ZIP filename length"));
            }
            let comment = (comment_size != 0).then_some(Span {
                offset: next + record_len - comment_size,
                length: comment_size,
            });
            next += record_len;
            let mut raw_name = vec![0; name_size];
            input.read_exact(&mut raw_name)?;
            let [size, compressed, local] = resolve_large_fields(
                input,
                extra_size as usize,
                [le32(&info, 24), le32(&info, 20), le32(&info, 42)],
            )?;
            let header_offset = origin
                .checked_add(local)
                .filter(|&offset| offset < central_offset)
                .ok_or_else(|| invalid("ZIP local header starts outside its data area"))?;
            first_header = first_header.min(header_offset);
            let flags = le16(&info, 8);
            if flags & (1 << 11) != 0 && str::from_utf8(&raw_name).is_err() {
                return Err(invalid("ZIP entry has an invalid UTF-8 filename"));
            }
            let directory = raw_name.ends_with(b"/") && size == 0 && compressed == 0;
            entries.push(Entry {
                name: String::from_utf8_lossy(&raw_name).into_owned(),
                method: le16(&info, 10),
                size,
                compressed,
                crc: le32(&info, 16),
                header_offset,
                directory,
                comment,
                raw_name,
                flags,
            });
            input.seek(io::SeekFrom::Start(next))?;
        }
        if next != directory.end {
            return Err(invalid(
                "unexpected records follow the ZIP central directory",
            ));
        }
        let mut local_headers: Vec<_> = entries.iter().map(|entry| entry.header_offset).collect();
        local_headers.sort_unstable();
        local_headers.dedup();
        Ok(Self {
            span: Span {
                offset: first_header,
                length: archive_end - first_header,
            },
            entries,
            central_offset,
            local_headers,
        })
    }

    pub fn member(&self, input: &mut File, entry: &Entry) -> Result<Member, Problem> {
        let local = Local::read(input, entry.header_offset, self.central_offset)?;
        if local.name != entry.raw_name
            || local.flags != entry.flags
            || local.method != entry.method
        {
            return Err(invalid("ZIP local and central headers disagree"));
        }
        let descriptor = entry.flags & 8 != 0;
        let mut recovered_local_fields = false;
        for (local, expected) in [
            (u64::from(local.crc), u64::from(entry.crc)),
            (local.compressed, entry.compressed),
            (local.size, entry.size),
        ] {
            if local == expected {
                continue;
            }
            if local != 0 {
                return Err(invalid(
                    "ZIP local sizes or CRC disagree with the directory",
                ));
            }
            recovered_local_fields |= !descriptor;
        }
        let end = if recovered_local_fields {
            let next = self
                .local_headers
                .partition_point(|&offset| offset <= entry.header_offset);
            self.local_headers
                .get(next)
                .copied()
                .unwrap_or(self.central_offset)
        } else {
            self.central_offset
        };
        if end
            .checked_sub(local.data)
            .is_none_or(|length| entry.compressed > length)
            || (entry.method == 0 && entry.size != entry.compressed)
        {
            return Err(invalid("invalid ZIP compressed data range"));
        }
        Ok(Member {
            data: Span {
                offset: local.data,
                length: entry.compressed,
            },
            damaged_signature: (&local.signature != LOCAL).then_some(local.signature),
            recovered_local_fields,
        })
    }
}

#[derive(Clone, Copy)]
pub(crate) struct Header {
    pub start: u64,
    pub archive_end: u64,
    central_offset: u64,
    directory: Directory,
}

impl Header {
    pub(crate) fn probe(
        input: &mut File,
        file_size: u64,
        end_offset: u64,
    ) -> Result<Self, Problem> {
        if file_size - end_offset < END_HEADER_LEN {
            return Err(invalid("truncated ZIP end record"));
        }
        let mut end = [0; END_HEADER_LEN as usize];
        read_at(input, end_offset, &mut end)?;
        let archive_end = end_offset
            .checked_add(END_HEADER_LEN + u64::from(le16(&end, 20)))
            .filter(|&end| end <= file_size)
            .ok_or_else(|| invalid("ZIP comment extends beyond input"))?;
        let directory = directory(input, &end, end_offset)?;
        let central_offset = directory
            .end
            .checked_sub(directory.size)
            .ok_or_else(|| invalid("ZIP central directory starts before input"))?;
        let start = central_offset
            .checked_sub(directory.offset)
            .ok_or_else(|| invalid("invalid ZIP central directory offset"))?;
        if directory.origin.is_some_and(|locator| locator != start) {
            return Err(invalid(
                "inconsistent ZIP64 locator and central directory offsets",
            ));
        }
        if directory.count > directory.size / 46 {
            return Err(invalid("ZIP central directory is too short"));
        }
        if directory.count == 0 && (directory.size != 0 || directory.offset != 0) {
            return Err(invalid("inconsistent empty ZIP directory"));
        }
        Ok(Self {
            start,
            archive_end,
            central_offset,
            directory,
        })
    }
}

#[derive(Clone, Copy)]
struct Directory {
    count: u64,
    size: u64,
    offset: u64,
    end: u64,
    origin: Option<u64>,
}

fn directory(input: &mut File, end: &[u8; 22], end_offset: u64) -> Result<Directory, Problem> {
    let disks = [le16(end, 4), le16(end, 6)];
    let counts = [le16(end, 8), le16(end, 10)];
    let size = le32(end, 12);
    let offset = le32(end, 16);
    if let Some(locator_offset) = end_offset.checked_sub(20) {
        let mut locator = [0; 20];
        read_at(input, locator_offset, &mut locator)?;
        if &locator[..4] == ZIP64_LOCATOR {
            if le32(&locator, 4) != 0
                || le32(&locator, 16) != 1
                || disks.iter().any(|&disk| disk != 0 && disk != u16::MAX)
            {
                return Err(Problem::Unsupported("multi-disk ZIP64".into()));
            }
            let record_offset = locator_offset
                .checked_sub(56)
                .ok_or_else(|| invalid("missing ZIP64 end record"))?;
            let mut record = [0; 56];
            read_at(input, record_offset, &mut record)?;
            if &record[..4] != ZIP64_END || le64(&record, 4) != 44 {
                return Err(Problem::Unsupported(
                    "ZIP64 locator without a fixed-size end record".into(),
                ));
            }
            let large_count = le64(&record, 32);
            let large_size = le64(&record, 40);
            let large_offset = le64(&record, 48);
            if le32(&record, 16) != 0 || le32(&record, 20) != 0 || le64(&record, 24) != large_count
            {
                return Err(Problem::Unsupported("multi-disk ZIP64".into()));
            }
            if counts
                .iter()
                .any(|&count| count != u16::MAX && u64::from(count) != large_count)
                || (size != u32::MAX && u64::from(size) != large_size)
                || (offset != u32::MAX && u64::from(offset) != large_offset)
            {
                return Err(invalid("ZIP64 and classic end records disagree"));
            }
            let origin = record_offset
                .checked_sub(le64(&locator, 8))
                .ok_or_else(|| invalid("ZIP64 locator points outside input"))?;
            return Ok(Directory {
                count: large_count,
                size: large_size,
                offset: large_offset,
                end: record_offset,
                origin: Some(origin),
            });
        }
    }
    if disks != [0, 0] || counts[0] != counts[1] {
        return Err(Problem::Unsupported("multi-disk ZIP".into()));
    }
    if counts[1] == u16::MAX || size == u32::MAX || offset == u32::MAX {
        return Err(invalid("ZIP64 end record or locator missing"));
    }
    Ok(Directory {
        count: u64::from(counts[1]),
        size: u64::from(size),
        offset: u64::from(offset),
        end: end_offset,
        origin: None,
    })
}

struct Local {
    signature: [u8; 4],
    flags: u16,
    method: u16,
    crc: u32,
    size: u64,
    compressed: u64,
    name: Vec<u8>,
    data: u64,
    zip64: bool,
}

impl Local {
    fn read(input: &mut File, offset: u64, end: u64) -> Result<Self, Problem> {
        let mut header = [0; 30];
        if end - offset < header.len() as u64 {
            return Err(invalid("truncated ZIP local header"));
        }
        read_at(input, offset, &mut header)?;
        let name_size = usize::from(le16(&header, 26));
        let extra_size = usize::from(le16(&header, 28));
        let length = (header.len() + name_size + extra_size) as u64;
        if name_size == 0 || length > end - offset {
            return Err(invalid("invalid ZIP local field lengths"));
        }
        if name_size > 4096 {
            return Err(Problem::Limited("ZIP filename length"));
        }
        let mut name = vec![0; name_size];
        input.read_exact(&mut name)?;
        let [size, compressed] =
            resolve_large_fields(input, extra_size, [le32(&header, 22), le32(&header, 18)])?;
        let flags = le16(&header, 6);
        if flags & (1 << 11) != 0 && str::from_utf8(&name).is_err() {
            return Err(invalid("ZIP entry has an invalid UTF-8 filename"));
        }
        Ok(Self {
            signature: header[..4].try_into().unwrap(),
            flags,
            method: le16(&header, 8),
            crc: le32(&header, 14),
            size,
            compressed,
            name,
            data: offset + length,
            zip64: [le32(&header, 22), le32(&header, 18)].contains(&u32::MAX),
        })
    }
}

impl Entry {
    pub fn codec(&self) -> Result<Codec, Problem> {
        if self.flags & (1 | 1 << 6 | 1 << 13) != 0 {
            return Err(Problem::Unsupported("encrypted ZIP entry".into()));
        }
        if self.flags & !((1 << 1) | (1 << 2) | (1 << 3) | (1 << 11)) != 0 {
            return Err(Problem::Unsupported(format!(
                "ZIP entry flags 0x{:04x}",
                self.flags
            )));
        }
        match self.method {
            0 => Ok(Codec::Stored),
            8 => Ok(Codec::Deflate),
            12 => Ok(Codec::Bzip2),
            20 | 93 => Ok(Codec::Zstd),
            method => Err(Problem::Unsupported(format!(
                "ZIP compression method {method}"
            ))),
        }
    }

    pub fn recover_local(
        input: &mut File,
        offset: u64,
        end: u64,
    ) -> Result<(Self, Span, Option<bool>), Problem> {
        let local = Local::read(input, offset, end)?;
        if &local.signature != LOCAL {
            return Err(invalid("invalid ZIP local signature"));
        }
        let descriptor = (local.flags & 8 != 0).then_some(local.zip64);
        if local.compressed > end - local.data
            || (descriptor.is_none() && local.method == 0 && local.size != local.compressed)
        {
            return Err(invalid("invalid ZIP local compressed data range"));
        }
        Ok((
            Self {
                name: String::from_utf8_lossy(&local.name).into_owned(),
                method: local.method,
                size: local.size,
                compressed: local.compressed,
                crc: local.crc,
                header_offset: offset,
                directory: descriptor.is_none()
                    && local.name.ends_with(b"/")
                    && local.size == 0
                    && local.compressed == 0,
                comment: None,
                raw_name: local.name,
                flags: local.flags,
            },
            Span {
                offset: local.data,
                length: if descriptor.is_some() && local.compressed == 0 {
                    end - local.data
                } else {
                    local.compressed
                },
            },
            descriptor,
        ))
    }
}

pub(crate) fn locate_stored_descriptor(
    input: &mut File,
    data: Span,
    zip64: bool,
    budget: &mut Budget,
) -> Result<Span, Problem> {
    let mut window = data;
    window.length = data
        .length
        .min(crate::archive::MAX_BUFFERED_INPUT)
        .min(budget.decoder_left);
    let bytes = crate::archive::archive_bytes(input, window, budget)?;
    let width = if zip64 { 20 } else { 12 };
    let mut candidates = Vec::new();
    let mut add_candidate = |payload_end: usize, metadata: usize| -> Result<(), Problem> {
        budget.charge_entry()?;
        candidates.push((payload_end, metadata));
        Ok(())
    };
    for position in memchr::memmem::find_iter(&bytes, b"PK\x07\x08") {
        if bytes.len() - position >= width + 4 {
            add_candidate(position, position + 4)?;
        }
    }
    for marker in [LOCAL, CENTRAL] {
        for position in memchr::memmem::find_iter(&bytes, marker) {
            if let Some(end) = position.checked_sub(width) {
                add_candidate(end, end)?;
            }
        }
    }
    if window.length == data.length
        && let Some(end) = bytes.len().checked_sub(width)
    {
        add_candidate(end, end)?;
    }
    candidates.sort_unstable();
    let mut crc = crc32fast::Hasher::new();
    let mut checked = 0;
    for (end, metadata) in candidates {
        budget.check_time()?;
        for chunk in bytes[checked..end].chunks(64 * 1024) {
            budget.check_time()?;
            crc.update(chunk);
        }
        checked = end;
        let trailer = &bytes[metadata..];
        let length = end as u64;
        let (compressed, decoded) = descriptor_sizes(trailer, zip64);
        if compressed == length && decoded == length && le32(trailer, 0) == crc.clone().finalize() {
            return Ok(Span {
                offset: data.offset,
                length,
            });
        }
    }
    if window.length < data.length {
        return Err(Problem::Limited("stored ZIP descriptor search byte budget"));
    }
    Err(invalid("no matching descriptor for stored ZIP entry"))
}

fn descriptor_sizes(entry: &[u8], zip64: bool) -> (u64, u64) {
    if zip64 {
        (le64(entry, 4), le64(entry, 12))
    } else {
        (u64::from(le32(entry, 4)), u64::from(le32(entry, 8)))
    }
}

pub(crate) fn verify_descriptor(
    input: &mut File,
    offset: u64,
    end: u64,
    zip64: bool,
    decoded: &crate::Decoded,
) -> Result<u64, Problem> {
    let mut fields = [0; 24];
    let count = (end - offset).min(fields.len() as u64) as usize;
    read_at(input, offset, &mut fields[..count])?;
    let length = if zip64 { 20 } else { 12 };
    for prefix in [4, 0] {
        if prefix == 4 && &fields[..4] != b"PK\x07\x08" || prefix + length > count {
            continue;
        }
        let entry = &fields[prefix..];
        let (compressed, size) = descriptor_sizes(entry, zip64);
        if le32(entry, 0) == decoded.crc
            && compressed == decoded.read
            && size == decoded.output.size
        {
            return Ok(offset + (prefix + length) as u64);
        }
    }
    Err(invalid(
        "ZIP data descriptor CRC or sizes do not match decompressed entry",
    ))
}

fn resolve_large_fields<const N: usize>(
    input: &mut File,
    extra_size: usize,
    fields: [u32; N],
) -> Result<[u64; N], Problem> {
    let mut values = fields.map(u64::from);
    if !fields.contains(&u32::MAX) {
        return Ok(values);
    }
    let mut extra = vec![0; extra_size];
    input.read_exact(&mut extra)?;
    let mut extra = extra.as_slice();
    while extra.len() >= 4 {
        let length = usize::from(le16(extra, 2));
        let data = extra
            .get(4..4 + length)
            .ok_or_else(|| invalid("truncated ZIP extra field"))?;
        if le16(extra, 0) == 1 {
            let mut large = data.as_chunks::<8>().0.iter();
            for (field, value) in fields.into_iter().zip(&mut values) {
                if field == u32::MAX {
                    let bytes = large
                        .next()
                        .ok_or_else(|| invalid("missing ZIP64 extra field value"))?;
                    *value = u64::from_le_bytes(*bytes);
                }
            }
            return Ok(values);
        }
        extra = &extra[4 + length..];
    }
    Err(invalid("missing ZIP64 extra field"))
}

fn le64(buffer: &[u8], offset: usize) -> u64 {
    u64::from_le_bytes(buffer[offset..offset + 8].try_into().unwrap())
}
