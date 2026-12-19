use std::fs::File;
use std::io::Read;

use crate::{Budget, Problem, Span, invalid, le16, le32, range};

pub(crate) const MAGIC: &[u8; 4] = b"hsqs";

pub(crate) fn probe(file: &mut File, region: Span, budget: &mut Budget) -> Result<Span, Problem> {
    let mut reader = range::Reader::new(file, region, budget);
    let mut header = [0; 96];
    let result = reader.read_exact(&mut header);
    if let Some(reason) = reader.finish(budget) {
        return Err(Problem::Limited(reason));
    }
    result?;
    if &header[..4] != MAGIC {
        return Err(invalid("invalid SquashFS signature"));
    }
    if le16(&header, 28) != 4 || le16(&header, 30) != 0 {
        return Err(Problem::Unsupported(
            "SquashFS version other than 4.0".into(),
        ));
    }
    let block = le32(&header, 12);
    let length = u64_at(&header, 40);
    let inode = u64_at(&header, 64);
    let directories = u64_at(&header, 72);
    if le32(&header, 4) == 0
        || !(4096..=1048576).contains(&block)
        || !block.is_power_of_two()
        || block.trailing_zeros() != u32::from(le16(&header, 22))
        || !(96..=region.length).contains(&length)
        || !(96..directories).contains(&inode)
        || directories > length
        || [48, 56, 80, 88]
            .iter()
            .map(|&position| u64_at(&header, position))
            .any(|position| position != u64::MAX && !(directories..length).contains(&position))
    {
        return Err(invalid("invalid SquashFS superblock geometry"));
    }
    Ok(Span {
        offset: region.offset,
        length,
    })
}

fn u64_at(bytes: &[u8], index: usize) -> u64 {
    u64::from_le_bytes(bytes[index..index + 8].try_into().unwrap())
}
