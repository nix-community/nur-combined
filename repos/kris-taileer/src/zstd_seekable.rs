use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom};

use crate::{Budget, Engine, Finding, Problem, Span, codec, invalid, le32, range};

pub(crate) struct Table {
    pub span: Span,
    pub frames: Vec<Frame>,
}

pub(crate) struct Frame {
    pub packed: u64,
    pub unpacked: u64,
    pub checksum: Option<u32>,
}

const TABLE_MAGIC: &[u8; 4] = b"\x5e\x2a\x4d\x18";
const FOOTER_MAGIC: &[u8; 4] = b"\xb1\xea\x92\x8f";

pub(crate) fn probe(
    file: &mut File,
    available: u64,
    offset: u64,
    budget: &mut Budget,
) -> Result<Option<Table>, Problem> {
    if available - offset < 17 {
        return Ok(None);
    }
    let region = Span {
        offset,
        length: available - offset,
    };
    let mut reader = range::Reader::new(file, region, budget);
    let result = table(&mut reader, region, budget);
    if let Some(reason) = reader.finish(budget) {
        return Err(Problem::Limited(reason));
    }
    result
}

fn table(
    reader: &mut (impl Read + Seek),
    region: Span,
    budget: &mut Budget,
) -> Result<Option<Table>, Problem> {
    let mut header = [0; 8];
    reader.read_exact(&mut header)?;
    let payload = u64::from(le32(&header, 4));
    if &header[..4] != TABLE_MAGIC || payload < 9 || payload > region.length - 8 {
        return Ok(None);
    }
    reader.seek(SeekFrom::Start(payload - 1))?;
    let mut footer = [0; 9];
    reader.read_exact(&mut footer)?;
    if &footer[5..] != FOOTER_MAGIC {
        return Ok(None);
    }
    let count = u64::from(le32(&footer, 0));
    let flags = footer[4];
    if flags & 0x7c != 0 {
        return Err(Problem::Unsupported(
            "reserved Zstd seek-table flags".into(),
        ));
    }
    let checksum = flags & 0x80 != 0;
    let entry = if checksum { 12 } else { 8 };
    if count * entry as u64 + 9 != payload {
        return Err(invalid(
            "Zstd seek-table size does not match the frame count",
        ));
    }
    if count > 4096 || count > budget.entries_left as u64 {
        return Err(Problem::Limited("Zstd seek-table frame count"));
    }
    budget.entries_left -= count as usize;
    let mut frames = Vec::with_capacity(count as usize);
    reader.seek(SeekFrom::Start(8))?;
    let mut packed = 0;
    for _ in 0..count {
        let mut bytes = [0; 12];
        reader.read_exact(&mut bytes[..entry])?;
        let length = u64::from(le32(&bytes, 0));
        if length < 4 || length > region.offset - packed {
            return Err(invalid("Zstd frame sizes precede the start of input"));
        }
        packed += length;
        frames.push(Frame {
            packed: length,
            unpacked: u64::from(le32(&bytes, 4)),
            checksum: checksum.then(|| le32(&bytes, 8)),
        });
    }
    Ok(Some(Table {
        span: Span {
            offset: region.offset - packed,
            length: packed + payload + 8,
        },
        frames,
    }))
}

impl Engine<'_> {
    pub(crate) fn extract_zstd_seekable(
        &mut self,
        id: usize,
        input: &mut File,
        table: Table,
    ) -> io::Result<Option<Span>> {
        let mut finding = Finding::new(id, "zstd-seekable", table.span.offset);
        finding.span = Some(table.span);
        let result = (|| {
            let output =
                codec::decode_zstd_seekable(input, &table, self.directory, &mut self.budget)?;
            finding.output = Some(self.store(id, output)?);
            finding.evidence.push(
                "Zstd seek-table frame extents, decoded sizes and available checksums verified",
            );
            Ok(())
        })();
        let span = match result {
            Ok(()) => Some(table.span),
            Err(error) => {
                finding.failed(error)?;
                None
            }
        };
        self.report.findings.push(finding);
        Ok(span)
    }
}
