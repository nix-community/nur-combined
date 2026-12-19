use std::collections::BTreeMap;
use std::fs::File;
use std::io::{self, Read, Seek};

use crate::{
    Budget, Codec, Engine, Finding, Problem, Span, Status, cover, invalid, range, read_at,
};

pub(crate) const THIN: [[u8; 4]; 4] = [
    *b"\xfe\xed\xfa\xce",
    *b"\xfe\xed\xfa\xcf",
    *b"\xce\xfa\xed\xfe",
    *b"\xcf\xfa\xed\xfe",
];
pub(crate) const FAT: [[u8; 4]; 4] = [
    *b"\xca\xfe\xba\xbe",
    *b"\xca\xfe\xba\xbf",
    *b"\xbe\xba\xfe\xca",
    *b"\xbf\xba\xfe\xca",
];

#[derive(Clone, Copy)]
struct Order(bool);

impl Order {
    fn u32(self, bytes: &[u8], index: usize) -> u32 {
        let bytes = bytes[index..index + 4].try_into().unwrap();
        if self.0 {
            u32::from_le_bytes(bytes)
        } else {
            u32::from_be_bytes(bytes)
        }
    }

    fn u64(self, bytes: &[u8], index: usize) -> u64 {
        let bytes = bytes[index..index + 8].try_into().unwrap();
        if self.0 {
            u64::from_le_bytes(bytes)
        } else {
            u64::from_be_bytes(bytes)
        }
    }
}

struct Slice {
    cpu: u32,
    subtype: u32,
    extent: Span,
}

impl Engine<'_> {
    pub(crate) fn extract_macho(
        &mut self,
        id: usize,
        file: &mut File,
        region: Span,
        universal: bool,
        covered: &mut BTreeMap<u64, u64>,
    ) -> io::Result<()> {
        let mut parent = Finding::new(
            id,
            if universal { "macho-fat" } else { "macho" },
            region.offset,
        );
        let result = (|| {
            let mut reader = range::Reader::new(file, region, &self.budget);
            let parsed = if universal {
                fat(&mut reader, region.length, &mut self.budget)
            } else {
                thin(
                    &mut reader,
                    Span {
                        offset: 0,
                        length: region.length,
                    },
                    &mut self.budget,
                )
                .map(|slice| (slice.extent.length, vec![slice]))
            };
            if let Some(reason) = reader.finish(&mut self.budget) {
                return Err(Problem::Limited(reason));
            }
            let (length, slices) = parsed?;
            parent.span = Some(Span {
                offset: region.offset,
                length,
            });
            parent.evidence.push(if universal {
                "universal architecture ranges, alignment and Mach-O slice headers checked"
            } else {
                "Mach-O load commands and declared file data ranges checked"
            });
            Ok(slices)
        })();
        let slices = match result {
            Ok(slices) => slices,
            Err(error) => {
                parent.failed(error)?;
                self.report.findings.push(parent);
                return Ok(());
            }
        };
        if !universal {
            if region.offset > 0 {
                if let Err(error) = self.store_macho(id, file, &mut parent) {
                    parent.failed(error)?;
                } else {
                    cover(covered, parent.span.unwrap());
                }
            }
            self.report.findings.push(parent);
            return Ok(());
        }
        let index = self.report.findings.len();
        self.report.findings.push(parent);
        for slice in slices {
            let span = Span {
                offset: region.offset + slice.extent.offset,
                length: slice.extent.length,
            };
            let mut finding = Finding::new(id, "macho-slice", span.offset);
            finding.container_offset = Some(region.offset);
            finding.span = Some(span);
            finding.name = Some(format!(
                "CPU {:#x}, subtype {:#x}",
                slice.cpu, slice.subtype
            ));
            if let Err(error) = self.store_macho(id, file, &mut finding) {
                finding.failed(error)?;
                self.report.findings[index].status = Status::Partial;
            } else {
                cover(covered, span);
                finding
                    .evidence
                    .push("architecture matches the universal binary index");
            }
            self.report.findings.push(finding);
        }
        Ok(())
    }

    fn store_macho(
        &mut self,
        id: usize,
        input: &mut File,
        finding: &mut Finding,
    ) -> Result<(), Problem> {
        let span = finding.span.unwrap();
        let decoded = self.decode(input, span, Codec::Stored, Some(span.length))?;
        finding.output = Some(self.store_with_extension(id, decoded.output, "macho")?);
        Ok(())
    }
}

fn thin(
    reader: &mut (impl Read + Seek),
    span: Span,
    budget: &mut Budget,
) -> Result<Slice, Problem> {
    if span.length < 28 {
        return Err(invalid("truncated Mach-O header"));
    }
    let available = span.length;
    let mut header = [0; 28];
    read_at(reader, span.offset, &mut header)?;
    let magic: [u8; 4] = header[..4].try_into().unwrap();
    let variant = THIN
        .iter()
        .position(|tag| *tag == magic)
        .ok_or_else(|| invalid("invalid Mach-O magic"))?;
    let large = variant % 2 != 0;
    let order = Order(variant >= 2);
    let cpu = order.u32(&header, 4);
    let subtype = order.u32(&header, 8);
    let file_type = order.u32(&header, 12);
    if file_type == 12 {
        return Err(Problem::Unsupported("Mach-O fileset commands".into()));
    }
    let count = order.u32(&header, 16);
    let start = if large { 32 } else { 28 };
    let commands_end = start + u64::from(order.u32(&header, 20));
    if cpu == 0
        || !matches!(file_type, 1..=12)
        || count == 0
        || commands_end > available
        || u64::from(count) > (commands_end - start) / 8
    {
        return Err(invalid("invalid Mach-O header or load commands"));
    }
    let mut extent = commands_end;
    let mut position = start;
    let mut has_segment = false;
    for _ in 0..count {
        budget.charge_entry()?;
        let mut tag = [0; 8];
        let address = span.offset + position;
        read_at(reader, address, &mut tag)?;
        let code = order.u32(&tag, 0) & 0x7fff_ffff;
        let length = u64::from(order.u32(&tag, 4));
        if length < 8
            || length > commands_end - position
            || length % (if large { 8 } else { 4 }) != 0
        {
            return Err(invalid("invalid Mach-O load command length"));
        }
        match code {
            1 | 0x19 => {
                if (code == 0x19) != large {
                    return Err(invalid("Mach-O segment width disagrees with the header"));
                }
                has_segment = true;
                extent = extent.max(segment(
                    reader, address, length, large, order, available, budget,
                )?);
            }
            2 => {
                let mut command = [0; 24];
                command_data(reader, address, length, &mut command)?;
                let stride = if large { 16 } else { 12 };
                let syms = fields(order, &command, 8, stride, available)?;
                let strings = fields(order, &command, 16, 1, available)?;
                extent = extent.max(syms).max(strings);
            }
            0xb => {
                let mut command = [0; 80];
                command_data(reader, address, length, &mut command)?;
                let module_stride = if large { 56 } else { 52 };
                for (at, stride) in [
                    (32, 8),
                    (40, module_stride),
                    (48, 4),
                    (56, 4),
                    (64, 8),
                    (72, 8),
                ] {
                    extent = extent.max(fields(order, &command, at, stride, available)?);
                }
            }
            0x22 => {
                let mut command = [0; 48];
                command_data(reader, address, length, &mut command)?;
                for at in (8..48).step_by(8) {
                    extent = extent.max(fields(order, &command, at, 1, available)?);
                }
            }
            0x1d | 0x1e | 0x21 | 0x26 | 0x29 | 0x2b | 0x2c | 0x2e | 0x33 | 0x34 | 0x36 | 0x37
            | 0x38 => {
                let mut command = [0; 16];
                command_data(reader, address, length, &mut command)?;
                extent = extent.max(fields(order, &command, 8, 1, available)?);
            }
            0x31 => {
                let mut command = [0; 40];
                command_data(reader, address, length, &mut command)?;
                extent = extent.max(end(
                    order.u64(&command, 24),
                    order.u64(&command, 32),
                    available,
                )?);
            }
            _ => (),
        }
        position += length;
    }
    if position != commands_end || !has_segment {
        return Err(invalid("Mach-O load command table incomplete"));
    }
    Ok(Slice {
        cpu,
        subtype,
        extent: Span {
            offset: 0,
            length: extent,
        },
    })
}

fn segment(
    reader: &mut (impl Read + Seek),
    start: u64,
    length: u64,
    large: bool,
    order: Order,
    available: u64,
    budget: &mut Budget,
) -> Result<u64, Problem> {
    let (header, entry, nsections, file_offset, file_size, size_at, offset_at, reloc_at) = if large
    {
        (72, 80, 64, 40, 48, 40, 48, 56)
    } else {
        (56, 68, 48, 32, 36, 36, 40, 48)
    };
    let mut command = [0; 72];
    command_data(reader, start, length, &mut command[..header])?;
    let field = |bytes: &[u8], at: usize| {
        if large {
            order.u64(bytes, at)
        } else {
            u64::from(order.u32(bytes, at))
        }
    };
    let count = u64::from(order.u32(&command, nsections));
    if length != header as u64 + count * entry {
        return Err(invalid("Mach-O section count disagrees with segment size"));
    }
    let mut extent = end(
        field(&command, file_offset),
        field(&command, file_size),
        available,
    )?;
    let mut section = [0; 80];
    for index in 0..count {
        budget.charge_entry()?;
        read_at(
            reader,
            start + header as u64 + index * entry,
            &mut section[..entry as usize],
        )?;
        let kind = order.u32(&section, reloc_at + 8) & 0xff;
        if !matches!(kind, 1 | 0xc | 0x12) {
            extent = extent.max(end(
                u64::from(order.u32(&section, offset_at)),
                field(&section, size_at),
                available,
            )?);
        }
        extent = extent.max(fields(order, &section, reloc_at, 8, available)?);
    }
    Ok(extent)
}

fn fat(
    reader: &mut (impl Read + Seek),
    available: u64,
    budget: &mut Budget,
) -> Result<(u64, Vec<Slice>), Problem> {
    let mut header = [0; 8];
    reader.read_exact(&mut header)?;
    let magic: [u8; 4] = header[..4].try_into().unwrap();
    let variant = FAT
        .iter()
        .position(|tag| *tag == magic)
        .ok_or_else(|| invalid("invalid Mach-O universal magic"))?;
    let large = variant % 2 != 0;
    let order = Order(variant >= 2);
    let count = u64::from(order.u32(&header, 4));
    let stride = if large { 32 } else { 20 };
    let start = 8 + count * stride;
    if !(1..=128).contains(&count) || start > available {
        return Err(invalid("invalid Mach-O universal index bounds"));
    }
    let mut members = Vec::with_capacity(count as usize);
    let mut ranges = Vec::with_capacity(count as usize);
    let mut entry = [0; 32];
    for _ in 0..count {
        budget.charge_entry()?;
        reader.read_exact(&mut entry[..stride as usize])?;
        let (offset, length, alignment) = if large {
            if order.u32(&entry, 28) != 0 {
                return Err(invalid("nonzero reserved Mach-O universal entry"));
            }
            (
                order.u64(&entry, 8),
                order.u64(&entry, 16),
                order.u32(&entry, 24),
            )
        } else {
            (
                u64::from(order.u32(&entry, 8)),
                u64::from(order.u32(&entry, 12)),
                order.u32(&entry, 16),
            )
        };
        let end = end(offset, length, available)?;
        if offset < start || alignment > 31 || !offset.is_multiple_of(1 << alignment) || length < 28
        {
            return Err(invalid("invalid Mach-O universal slice range or alignment"));
        }
        members.push(Slice {
            cpu: order.u32(&entry, 0),
            subtype: order.u32(&entry, 4),
            extent: Span { offset, length },
        });
        ranges.push((offset, end));
    }
    ranges.sort_unstable();
    if ranges.windows(2).any(|pair| pair[0].1 > pair[1].0) {
        return Err(invalid("overlapping Mach-O architecture ranges"));
    }
    for member in &members {
        let image = thin(reader, member.extent, budget)?;
        if (image.cpu, image.subtype) != (member.cpu, member.subtype) {
            return Err(invalid(
                "Mach-O slice architecture differs from the universal table",
            ));
        }
    }
    Ok((ranges.last().unwrap().1, members))
}

fn command_data(
    reader: &mut (impl Read + Seek),
    offset: u64,
    length: u64,
    bytes: &mut [u8],
) -> Result<(), Problem> {
    if length < bytes.len() as u64 {
        return Err(invalid("truncated Mach-O load command"));
    }
    read_at(reader, offset, bytes)?;
    Ok(())
}

fn fields(
    order: Order,
    bytes: &[u8],
    offset: usize,
    stride: u64,
    available: u64,
) -> Result<u64, Problem> {
    end(
        u64::from(order.u32(bytes, offset)),
        u64::from(order.u32(bytes, offset + 4)) * stride,
        available,
    )
}

fn end(offset: u64, length: u64, available: u64) -> Result<u64, Problem> {
    if length == 0 {
        return Ok(0);
    }
    offset
        .checked_add(length)
        .filter(|&position| position <= available)
        .ok_or_else(|| invalid("Mach-O command range outside input"))
}
