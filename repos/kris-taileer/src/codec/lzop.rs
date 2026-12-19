use std::io::Read;

use super::Sink;
use crate::{Budget, Problem, invalid};

pub(crate) const MAGIC: &[u8; 9] = b"\x89LZO\0\r\n\x1a\n";
const ADLER_DATA: u32 = 1;
const ADLER_PACKED: u32 = 2;
const EXTRA_FIELD: u32 = 0x40;
const CRC_DATA: u32 = 0x100;
const CRC_PACKED: u32 = 0x200;
const MULTIPART: u32 = 0x400;
const FILTER: u32 = 0x800;
const CRC_HEADER: u32 = 0x1000;
const BLOCK_MAX: usize = 64 * 1024 * 1024;

pub(super) fn decode(
    source: &mut impl Read,
    sink: &mut Sink,
    budget: &mut Budget,
) -> Result<(), Problem> {
    let flags = header(source, budget)?;
    let mut input = Vec::new();
    let mut output = Vec::new();
    loop {
        budget.check_time()?;
        let unpacked = word(source)? as usize;
        if unpacked == 0 {
            return Ok(());
        }
        let packed = word(source)? as usize;
        if packed == 0 || packed > unpacked || unpacked > BLOCK_MAX {
            return Err(invalid("invalid lzop block lengths"));
        }
        if unpacked as u64 > budget.output_left {
            return Err(Problem::Limited("decompressed byte budget"));
        }
        let check_output = Checksum::read(source, flags & ADLER_DATA != 0, flags & CRC_DATA != 0)?;
        let check_input = if packed < unpacked {
            Checksum::read(source, flags & ADLER_PACKED != 0, flags & CRC_PACKED != 0)?
        } else {
            Checksum::default()
        };
        input.resize(packed, 0);
        source.read_exact(&mut input)?;
        check_input.verify(&input)?;
        let bytes = if packed == unpacked {
            &input
        } else {
            output.resize(unpacked, 0);
            let written = lzo::decompress_into(&input, &mut output)
                .map_err(|error| invalid(format!("invalid LZO1X block: {error:?}")))?;
            if written != unpacked {
                return Err(invalid("LZO1X block output size mismatch"));
            }
            &output
        };
        check_output.verify(bytes)?;
        sink.append(bytes, budget)?;
    }
}

fn header(source: &mut impl Read, budget: &Budget) -> Result<u32, Problem> {
    let mut magic = [0; MAGIC.len()];
    source.read_exact(&mut magic)?;
    if &magic != MAGIC {
        return Err(invalid("invalid lzop magic"));
    }
    let mut bytes = Vec::with_capacity(280);
    append(source, &mut bytes, 4)?;
    let version = u16::from_be_bytes(bytes[..2].try_into().unwrap());
    if version < 0x900 {
        return Err(invalid("invalid lzop version"));
    }
    if version >= 0x940 {
        append(source, &mut bytes, 4)?;
        let required = u16::from_be_bytes(bytes[4..6].try_into().unwrap());
        if !(0x900..=0x1040).contains(&required) {
            return Err(Problem::Unsupported("lzop required decoder version".into()));
        }
        if bytes[7] > 9 {
            return Err(invalid("invalid lzop compression level"));
        }
    } else {
        append(source, &mut bytes, 1)?;
    }
    let method = bytes[if version >= 0x940 { 6 } else { 4 }];
    if !matches!(method, 1..=3) {
        return Err(Problem::Unsupported(format!("lzop method {method}")));
    }
    let position = bytes.len();
    append(source, &mut bytes, 4)?;
    let flags = u32::from_be_bytes(bytes[position..].try_into().unwrap());
    if flags & !0xfff0_3fff != 0 || flags & (FILTER | MULTIPART) != 0 {
        return Err(Problem::Unsupported(
            "lzop filtered, multipart or reserved flags".into(),
        ));
    }
    append(source, &mut bytes, if version >= 0x940 { 13 } else { 9 })?;
    let name_length = usize::from(*bytes.last().unwrap());
    append(source, &mut bytes, name_length)?;
    let crc = flags & CRC_HEADER != 0;
    Checksum::read(source, !crc, crc)?.verify(&bytes)?;
    if flags & EXTRA_FIELD != 0 {
        let length = word(source)?;
        if length > 1024 * 1024 {
            return Err(Problem::Limited("lzop header extra field limit"));
        }
        budget.check_time()?;
        bytes.clear();
        bytes.extend_from_slice(&length.to_be_bytes());
        append(source, &mut bytes, length as usize)?;
        Checksum::read(source, !crc, crc)?.verify(&bytes)?;
    }
    Ok(flags)
}

fn append(source: &mut impl Read, bytes: &mut Vec<u8>, length: usize) -> Result<(), Problem> {
    let offset = bytes.len();
    bytes.resize(offset + length, 0);
    source.read_exact(&mut bytes[offset..])?;
    Ok(())
}

#[derive(Default)]
struct Checksum {
    adler: Option<u32>,
    crc: Option<u32>,
}

impl Checksum {
    fn read(source: &mut impl Read, adler: bool, crc: bool) -> Result<Self, Problem> {
        Ok(Self {
            adler: adler.then(|| word(source)).transpose()?,
            crc: crc.then(|| word(source)).transpose()?,
        })
    }

    fn verify(&self, bytes: &[u8]) -> Result<(), Problem> {
        if self
            .adler
            .is_some_and(|value| value != adler2::adler32_slice(bytes))
            || self
                .crc
                .is_some_and(|value| value != crc32fast::hash(bytes))
        {
            return Err(invalid("lzop checksum mismatch"));
        }
        Ok(())
    }
}

fn word(source: &mut impl Read) -> Result<u32, Problem> {
    let mut field = [0; 4];
    source.read_exact(&mut field)?;
    Ok(u32::from_be_bytes(field))
}
