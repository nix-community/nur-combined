use super::Source;
use crate::{Problem, invalid, le16, le32};

pub(crate) const MARKER: &[u8] = b"CD001";
const SECTOR: u64 = 2048;
pub(crate) const MARKER_OFFSET: u64 = 16 * SECTOR + 1;

pub(super) fn probe(source: &mut Source<'_>) -> Result<u64, Problem> {
    let mut length = None;
    for sector in 16..80 {
        let descriptor = source.read::<2048>(sector * SECTOR)?;
        if &descriptor[1..6] != MARKER || descriptor[6] != 1 {
            return Err(invalid("invalid ISO 9660 volume descriptor"));
        }
        match descriptor[0] {
            0 | 2 | 3 => (),
            1 => {
                let blocks = le32(&descriptor, 80);
                let blocks_be = u32::from_be_bytes(descriptor[84..88].try_into().unwrap());
                let block_size = le16(&descriptor, 128);
                let block_size_be = u16::from_be_bytes(descriptor[130..132].try_into().unwrap());
                if blocks != blocks_be || block_size != block_size_be || u64::from(blocks) <= sector
                {
                    return Err(invalid("invalid ISO 9660 volume length"));
                }
                if u64::from(block_size) != SECTOR {
                    return Err(Problem::Unsupported("ISO 9660 logical block size".into()));
                }
                if descriptor[120..128] != [1, 0, 0, 1, 1, 0, 0, 1] {
                    return Err(Problem::Unsupported("multi-volume ISO 9660 image".into()));
                }
                let root = &descriptor[156..190];
                let root_sector = le32(root, 2);
                let root_length = le32(root, 10);
                if root[0] < 34
                    || root[25] & 2 == 0
                    || root_length == 0
                    || root_sector != u32::from_be_bytes(root[6..10].try_into().unwrap())
                    || root_length != u32::from_be_bytes(root[14..18].try_into().unwrap())
                    || u64::from(root_sector) * SECTOR + u64::from(root_length)
                        > u64::from(blocks) * SECTOR
                {
                    return Err(invalid("invalid ISO 9660 root directory range"));
                }
                let end = source.end(0, u64::from(blocks) * SECTOR)?;
                if length.replace(end).is_some_and(|previous| previous != end) {
                    return Err(invalid("conflicting ISO 9660 volume lengths"));
                }
            }
            255 => {
                return length
                    .filter(|&end| (sector + 1) * SECTOR <= end)
                    .ok_or_else(|| invalid("ISO 9660 primary descriptor missing or truncated"));
            }
            _ => return Err(invalid("unknown ISO 9660 volume descriptor type")),
        }
    }
    Err(Problem::Limited("ISO 9660 volume descriptor count"))
}
