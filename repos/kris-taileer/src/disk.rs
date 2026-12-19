use std::fs::File;
use std::io;

use crate::{Budget, Engine, Finding, Problem, Span, Status, invalid, le32, read_at};

const GPT: &[u8] = b"EFI PART";
const TABLE_LIMIT: u64 = 4 * 1024 * 1024;

struct Partition {
    number: usize,
    location: Span,
    name: Option<String>,
    extended: bool,
}

struct Table {
    format: &'static str,
    header: Span,
    partitions: Vec<Partition>,
    backup: bool,
}

impl Engine<'_> {
    pub(crate) fn describe_partitions(
        &mut self,
        id: usize,
        file: &mut File,
        size: u64,
    ) -> io::Result<()> {
        let table = match probe(file, size, &mut self.budget) {
            Ok(Some(table)) => table,
            Ok(None) => {
                return self.extract_filesystem(
                    id,
                    file,
                    Span {
                        offset: 0,
                        length: size,
                    },
                    None,
                );
            }
            Err(error) => {
                let mut finding = Finding::new(id, "partition-table", 0);
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(());
            }
        };
        let mut finding = Finding::new(id, table.format, table.header.offset);
        finding.span = Some(table.header);
        finding.evidence.push(match (table.format, table.backup) {
            ("gpt", true) => "GPT backup header and partition array CRC32 verified",
            ("gpt", false) => "GPT primary header and partition array CRC32 verified",
            _ => "MBR signature, primary entries and sector ranges checked",
        });
        if table.backup {
            finding.detail = Some("primary GPT unavailable; used verified backup metadata".into());
        }
        if table.partitions.iter().any(|partition| partition.extended) {
            finding.status = Status::Partial;
        }
        self.report.findings.push(finding);
        for partition in table.partitions {
            let mut finding = Finding::new(id, "partition", partition.location.offset);
            finding.container_offset = Some(0);
            finding.span = Some(partition.location);
            finding.name = partition
                .name
                .or_else(|| Some(format!("partition {}", partition.number)));
            if partition.extended {
                finding.status = Status::Unsupported;
                finding.detail = Some("MBR extended partition chain".into());
            } else {
                finding
                    .evidence
                    .push("partition range is inside the source image");
            }
            self.report.findings.push(finding);
            if !partition.extended {
                self.extract_filesystem(id, file, partition.location, Some(0))?;
            }
        }
        Ok(())
    }
}

fn probe(file: &mut File, size: u64, budget: &mut Budget) -> Result<Option<Table>, Problem> {
    if size < 1024 || !size.is_multiple_of(512) {
        return Ok(None);
    }
    let mut header = [0; 512];
    read_at(file, 0, &mut header)?;
    let protective = &header[510..] == b"\x55\xaa"
        && header[446..510]
            .as_chunks::<16>()
            .0
            .iter()
            .any(|entry| entry[4] == 0xee);
    let mut gpt_error = None;
    for sector in [512, 4096] {
        if size < 6 * sector || !size.is_multiple_of(sector) {
            continue;
        }
        let sectors = size / sector;
        for index in [1, sectors - 1] {
            let mut magic = [0; 8];
            read_at(file, index * sector, &mut magic)?;
            if magic != GPT {
                continue;
            }
            match gpt(file, sector, sectors, index, budget) {
                Ok(table) => return Ok(Some(table)),
                Err(error @ (Problem::Io(_) | Problem::Limited(_))) => return Err(error),
                Err(error) => gpt_error = Some(error),
            }
        }
    }
    if let Some(error) = gpt_error {
        return Err(error);
    }
    if protective {
        return Err(invalid("protective MBR has no readable GPT header"));
    }
    mbr(&header, size, budget)
}

fn mbr(header: &[u8; 512], size: u64, budget: &mut Budget) -> Result<Option<Table>, Problem> {
    if &header[510..] != b"\x55\xaa" {
        return Ok(None);
    }
    let mut partitions = Vec::new();
    for (index, entry) in header[446..510].as_chunks::<16>().0.iter().enumerate() {
        let kind = entry[4];
        if kind == 0 {
            continue;
        }
        let start = u64::from(le32(entry, 8));
        let blocks = u64::from(le32(entry, 12));
        if !matches!(entry[0], 0 | 0x80)
            || start == 0
            || blocks == 0
            || (start + blocks) * 512 > size
        {
            return Ok(None);
        }
        budget.charge_entry()?;
        partitions.push(Partition {
            number: index + 1,
            location: Span {
                offset: start * 512,
                length: blocks * 512,
            },
            name: None,
            extended: matches!(kind, 0x05 | 0x0f | 0x85),
        });
    }
    if partitions.is_empty() {
        return Ok(None);
    }
    check_overlap(&partitions)?;
    Ok(Some(Table {
        format: "mbr",
        header: Span {
            offset: 0,
            length: 512,
        },
        partitions,
        backup: false,
    }))
}

fn gpt(
    file: &mut File,
    sector: u64,
    sectors: u64,
    index: u64,
    budget: &mut Budget,
) -> Result<Table, Problem> {
    let mut header = vec![0; sector as usize];
    read_budgeted(file, index * sector, &mut header, budget)?;
    let size = u64::from(le32(&header, 12));
    let expected_crc = le32(&header, 16);
    header[16..20].fill(0);
    let last_header = sectors - 1;
    let backup_index = if index == 1 { last_header } else { 1 };
    let first = le64(&header[40..48]);
    let last = le64(&header[48..56]);
    if &header[..8] != GPT
        || le32(&header, 8) != 0x0001_0000
        || !(92..=sector).contains(&size)
        || le32(&header, 20) != 0
        || crc32fast::hash(&header[..size as usize]) != expected_crc
        || le64(&header[24..32]) != index
        || le64(&header[32..40]) != backup_index
        || first < 2
        || first > last
        || last >= last_header
    {
        return Err(invalid("invalid GPT header geometry or CRC"));
    }
    let array_start = le64(&header[72..80]);
    let count = u64::from(le32(&header, 80));
    let stride = u64::from(le32(&header, 84));
    let length = count * stride;
    if count == 0 || stride < 128 || !stride.is_multiple_of(128) {
        return Err(invalid("invalid GPT partition entry size or count"));
    }
    if length > TABLE_LIMIT {
        return Err(Problem::Limited("GPT partition table size"));
    }
    let array_end = array_start
        .checked_add(length.div_ceil(sector))
        .ok_or_else(|| invalid("GPT partition table range overflow"))?;
    if array_start < 2
        || array_end > last_header
        || if index == 1 {
            array_end > first
        } else {
            array_start <= last
        }
    {
        return Err(invalid("GPT partition table overlaps usable sectors"));
    }
    let mut entries = vec![0; length as usize];
    read_budgeted(file, array_start * sector, &mut entries, budget)?;
    if crc32fast::hash(&entries) != le32(&header, 88) {
        return Err(invalid("GPT partition array CRC mismatch"));
    }
    let mut partitions = Vec::new();
    for (number, entry) in entries.chunks_exact(stride as usize).enumerate() {
        if entry[..16].iter().all(|&byte| byte == 0) {
            continue;
        }
        budget.check_time()?;
        budget.charge_entry()?;
        let start = le64(&entry[32..40]);
        let end = le64(&entry[40..48]);
        if start < first || end < start || end > last || entry[16..32].iter().all(|&byte| byte == 0)
        {
            return Err(invalid(
                "GPT partition outside the usable range or without an identifier",
            ));
        }
        let name: Vec<_> = entry[56..128]
            .as_chunks::<2>()
            .0
            .iter()
            .map(|bytes| u16::from_le_bytes(*bytes))
            .take_while(|&word| word != 0)
            .collect();
        partitions.push(Partition {
            number: number + 1,
            location: Span {
                offset: start * sector,
                length: (end - start + 1) * sector,
            },
            name: (!name.is_empty()).then(|| String::from_utf16_lossy(&name)),
            extended: false,
        });
    }
    check_overlap(&partitions)?;
    Ok(Table {
        format: "gpt",
        header: Span {
            offset: index * sector,
            length: size,
        },
        partitions,
        backup: index != 1,
    })
}

fn check_overlap(partitions: &[Partition]) -> Result<(), Problem> {
    let mut ranges: Vec<_> = partitions
        .iter()
        .map(|partition| partition.location)
        .collect();
    ranges.sort_unstable_by_key(|span| span.offset);
    if ranges
        .windows(2)
        .any(|pair| pair[0].offset + pair[0].length > pair[1].offset)
    {
        return Err(invalid("partition ranges overlap"));
    }
    Ok(())
}

fn le64(bytes: &[u8]) -> u64 {
    u64::from_le_bytes(bytes.try_into().unwrap())
}

fn read_budgeted(
    file: &mut File,
    offset: u64,
    bytes: &mut [u8],
    budget: &mut Budget,
) -> Result<(), Problem> {
    budget.check_time()?;
    budget.decoder_left = budget
        .decoder_left
        .checked_sub(bytes.len() as u64)
        .ok_or(Problem::Limited("decoder input byte budget"))?;
    read_at(file, offset, bytes)?;
    Ok(())
}
