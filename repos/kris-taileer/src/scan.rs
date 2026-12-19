use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom};
use std::sync::LazyLock;
use std::thread;

use memchr::memmem::Finder;
use sha2::{Digest, Sha256};

use crate::{
    Budget, Codec, archive, codec::XZ_MAGIC, compound, fit, hexdump, image, macho, media, mime,
    pdf, read_at, rpm, seven_cli, sparse, squashfs, tar, wrp, zip,
};

pub(crate) const GZIP: &[u8; 3] = b"\x1f\x8b\x08";
const SEGMENT: usize = 1024 * 1024;
const MAX_THREADS: usize = 8;
const OVERLAP: usize = scan_overlap();
const GZIP_RECOVERY_LIMIT: usize = 64;

#[derive(Clone, Copy)]
pub(crate) enum Format {
    ZipEnd,
    ZipLocal,
    Tar,
    Archive(archive::Kind),
    Wrp,
    Stream(Codec),
    Hexdump,
    Compound,
    Rpm,
    Media(media::Format),
    MediaContainer(media::container::Format),
    Wave,
    Skippable,
    ZstdIndex,
    AndroidSparse,
    Fit,
    ExternalArchive(seven_cli::Format),
    Executable { elf: bool },
    Macho { universal: bool },
    Pdf,
    Mime,
    Image(image::Kind),
}

impl Format {
    pub(crate) fn priority(self) -> u8 {
        match self {
            Self::ZipEnd => 0,
            Self::ZipLocal => 2,
            _ => 1,
        }
    }
}

#[derive(Clone, Copy)]
pub(crate) struct Candidate {
    pub offset: u64,
    pub format: Format,
}

static FINDERS: LazyLock<[(Finder<'static>, Format); 47]> = LazyLock::new(|| {
    use Format::*;
    [
        (Finder::new(zip::END), ZipEnd),
        (Finder::new(zip::LOCAL), ZipLocal),
        (Finder::new(tar::MAGIC), Tar),
        (Finder::new(archive::SEVEN), Archive(archive::Kind::Seven)),
        (Finder::new(archive::RAR), Archive(archive::Kind::Rar4)),
        (Finder::new(archive::AR), Archive(archive::Kind::Ar)),
        (Finder::new(archive::CAB), Archive(archive::Kind::Cab)),
        (Finder::new(archive::XAR), Archive(archive::Kind::Xar)),
        (
            Finder::new(archive::ISO_MARKER),
            Archive(archive::Kind::Iso),
        ),
        (Finder::new(compound::MAGIC), Compound),
        (Finder::new(rpm::MAGIC), Rpm),
        (Finder::new(pdf::MAGIC), Pdf),
        (Finder::new(mime::MAGIC), Mime),
        (Finder::new(sparse::MAGIC), AndroidSparse),
        (Finder::new(fit::MAGIC), Fit),
        (
            Finder::new(squashfs::MAGIC),
            ExternalArchive(seven_cli::Format::Squashfs),
        ),
        (
            Finder::new(seven_cli::NSIS_MAGIC),
            ExternalArchive(seven_cli::Format::Nsis),
        ),
        (Finder::new(b"MZ"), Executable { elf: false }),
        (Finder::new(b"\x7fELF"), Executable { elf: true }),
        (Finder::new(&macho::THIN[0]), Macho { universal: false }),
        (Finder::new(&macho::THIN[1]), Macho { universal: false }),
        (Finder::new(&macho::THIN[2]), Macho { universal: false }),
        (Finder::new(&macho::THIN[3]), Macho { universal: false }),
        (Finder::new(&macho::FAT[0]), Macho { universal: true }),
        (Finder::new(&macho::FAT[1]), Macho { universal: true }),
        (Finder::new(&macho::FAT[2]), Macho { universal: true }),
        (Finder::new(&macho::FAT[3]), Macho { universal: true }),
        (Finder::new(media::ID3), Media(media::Format::Id3)),
        (Finder::new(media::FLAC), Media(media::Format::Flac)),
        (Finder::new(media::wave::MARKER), Wave),
        (
            Finder::new(media::container::AVI),
            MediaContainer(media::container::Format::Avi),
        ),
        (
            Finder::new(media::container::OGG),
            MediaContainer(media::container::Format::Ogg),
        ),
        (
            Finder::new(media::container::EBML),
            MediaContainer(media::container::Format::Matroska),
        ),
        (Finder::new(archive::NEWC), Archive(archive::Kind::Cpio)),
        (Finder::new(archive::CPIO_CRC), Archive(archive::Kind::Cpio)),
        (Finder::new(wrp::MAGIC), Wrp),
        (
            Finder::new(GZIP),
            Stream(Codec::Gzip {
                damaged_signature: None,
            }),
        ),
        (
            Finder::new(XZ_MAGIC),
            Stream(Codec::Xz {
                damaged_signature: None,
            }),
        ),
        (Finder::new(b"BZh"), Stream(Codec::Bzip2)),
        (Finder::new(crate::codec::LZIP_MAGIC), Stream(Codec::Lzip)),
        (Finder::new(crate::codec::LZOP_MAGIC), Stream(Codec::Lzop)),
        (
            Finder::new(crate::codec::SNAPPY_MAGIC),
            Stream(Codec::Snappy),
        ),
        (Finder::new(b"\x28\xb5\x2f\xfd"), Stream(Codec::Zstd)),
        (Finder::new(b"\x04\x22\x4d\x18"), Stream(Codec::Lz4)),
        (
            Finder::new(crate::codec::LZ4_LEGACY_MAGIC),
            Stream(Codec::Lz4Legacy),
        ),
        (Finder::new(b"\x2a\x4d\x18"), Skippable),
        (Finder::new(hexdump::FIRST_ROW), Hexdump),
    ]
});
static IMAGE_FINDERS: LazyLock<Vec<Finder<'static>>> = LazyLock::new(|| {
    image::SIGNATURES
        .iter()
        .map(|signature| Finder::new(signature.bytes))
        .collect()
});
static XZ_CHECK_FINDERS: LazyLock<[Finder<'static>; 3]> = LazyLock::new(|| {
    [
        Finder::new(b"\x00\x01\x69\x22\xde\x36"),
        Finder::new(b"\x00\x04\xe6\xd6\xb4\x46"),
        Finder::new(b"\x00\x0a\xe1\xfb\x0c\xa1"),
    ]
});
static GZIP_RECOVERY: LazyLock<Finder<'static>> = LazyLock::new(|| Finder::new(b"\x08\0\0\0\0\0"));

const fn scan_overlap() -> usize {
    let mut width = archive::CPIO_HEADER_LEN;
    let mut index = 0;
    while index < image::SIGNATURES.len() {
        let signature = &image::SIGNATURES[index];
        let window = signature.before + signature.lookahead;
        if window > width {
            width = window;
        }
        index += 1;
    }
    width - 1
}

#[derive(Default)]
pub(crate) struct Candidates {
    pub hits: Vec<Candidate>,
    pub gzip_recovery: Vec<(u64, [u8; 2])>,
    pub gzip_recovery_limited: bool,
    pub elf_upx_marker: Option<u64>,
    pub limited: Option<&'static str>,
    pub sha256: Option<String>,
}

pub(crate) fn find(
    input: &mut File,
    size: u64,
    budget: &mut Budget,
    hash_input: bool,
    elf: bool,
) -> io::Result<Candidates> {
    let length = size.min(budget.scan_left);
    let workers = if length >= 4 * SEGMENT as u64 {
        thread::available_parallelism()
            .map_or(1, usize::from)
            .min(MAX_THREADS)
    } else {
        1
    };
    find_with_workers(input, size, length, budget, hash_input, elf, workers)
}

fn find_with_workers(
    input: &mut File,
    size: u64,
    length: u64,
    budget: &mut Budget,
    hash_input: bool,
    elf: bool,
    workers: usize,
) -> io::Result<Candidates> {
    let mut result = Candidates::default();
    let mut hash = (hash_input && length == size).then(Sha256::new);
    let observations = budget.candidates_left.saturating_mul(4).clamp(4096, 131072);
    let batch = SEGMENT * workers;
    let mut block = vec![0; length.min(batch as u64) as usize + OVERLAP];
    input.seek(SeekFrom::Start(0))?;
    let mut offset = 0;
    let mut carry = 0;
    while offset < length {
        if budget.check_time().is_err() {
            result.limited = Some("time budget");
            break;
        }
        let count = (length - offset).min(batch as u64) as usize;
        let end = carry + count;
        input.read_exact(&mut block[carry..end])?;
        budget.scan_left -= count as u64;
        if elf && offset == 0 {
            result.elf_upx_marker =
                memchr::memmem::find(&block[..count.min(65536)], b"UPX!").map(|found| found as u64);
        }
        let source = &block[..end];
        let base = offset - carry as u64;
        let room = observations - result.hits.len();
        let hits = if count <= SEGMENT {
            if let Some(hash) = &mut hash {
                hash.update(&source[carry..]);
            }
            vec![search_segment(source, carry, end, base, room)]
        } else {
            thread::scope(|scope| {
                let tasks = (carry..end)
                    .step_by(SEGMENT)
                    .map(|start| {
                        scope.spawn(move || {
                            search_segment(source, start, (start + SEGMENT).min(end), base, room)
                        })
                    })
                    .collect::<Vec<_>>();
                if let Some(hash) = &mut hash {
                    hash.update(&source[carry..]);
                }
                tasks
                    .into_iter()
                    .map(|task| task.join().expect("signature search worker panicked"))
                    .collect()
            })
        };
        offset += count as u64;
        for (mut found, truncated, recovered_gzip) in hits {
            let remaining = GZIP_RECOVERY_LIMIT - result.gzip_recovery.len();
            result.gzip_recovery_limited |= recovered_gzip.len() > remaining;
            result
                .gzip_recovery
                .extend(recovered_gzip.into_iter().take(remaining));
            let remaining = observations - result.hits.len();
            let exhausted = truncated || found.len() > remaining;
            found.truncate(remaining);
            result.hits.append(&mut found);
            if exhausted {
                result.limited = Some("signature observation budget");
                break;
            }
        }
        if result.limited.is_some() {
            break;
        }
        carry = OVERLAP.min(end);
        block.copy_within(end - carry..end, 0);
    }
    if result.limited.is_none() && length < size {
        result.limited = Some("scan byte budget");
    }
    if offset == size {
        result.sha256 = hash.map(|hash| format!("{:x}", hash.finalize()));
    }
    Ok(result)
}

type SegmentHits = (Vec<Candidate>, bool, Vec<(u64, [u8; 2])>);

fn search_segment(source: &[u8], start: usize, end: usize, base: u64, limit: usize) -> SegmentHits {
    let origin = start.saturating_sub(OVERLAP);
    let carry = start - origin;
    let block = &source[origin..end];
    let base = base + origin as u64;
    let mut hits = Vec::new();
    for (finder, format) in FINDERS.iter() {
        let cpio = matches!(format, Format::Archive(archive::Kind::Cpio));
        let width = match format {
            Format::Media(format) => format.lookahead(),
            Format::MediaContainer(media::container::Format::Ogg) => 6,
            Format::Executable { elf: false } => 64,
            Format::Executable { elf: true } => 16,
            _ if cpio => archive::CPIO_HEADER_LEN,
            _ => finder.needle().len(),
        };
        for found in finder.find_iter(block) {
            if found + width <= carry || found + width > block.len() {
                continue;
            }
            if cpio
                && !block[found + finder.needle().len()..found + width]
                    .iter()
                    .all(u8::is_ascii_hexdigit)
            {
                continue;
            }
            if let Format::Media(format) = format
                && !format.plausible(&block[found..found + width])
            {
                continue;
            }
            let displacement = match format {
                Format::Tar => tar::MAGIC_OFFSET,
                Format::Archive(archive::Kind::Iso) => archive::ISO_MARKER_OFFSET,
                Format::ExternalArchive(seven_cli::Format::Nsis) => 4,
                Format::Wave => {
                    if found < 8 || !matches!(&block[found - 8..found - 4], b"RIFF" | b"RF64") {
                        continue;
                    }
                    8
                }
                Format::MediaContainer(media::container::Format::Avi) => {
                    if found < 8 || &block[found - 8..found - 4] != b"RIFF" {
                        continue;
                    }
                    8
                }
                Format::MediaContainer(media::container::Format::Ogg)
                    if block[found + 4] != 0 || block[found + 5] & 2 == 0 =>
                {
                    continue;
                }
                Format::Skippable => {
                    if found == 0 || block[found - 1] & 0xf0 != 0x50 {
                        continue;
                    }
                    1
                }
                Format::Executable { elf } => {
                    if base + found as u64 == 0 {
                        continue;
                    }
                    let header = &block[found..found + width];
                    if *elf {
                        if !matches!(header[4], 1 | 2)
                            || !matches!(header[5], 1 | 2)
                            || header[6] != 1
                        {
                            continue;
                        }
                    } else {
                        let position = crate::le32(header, 60) as usize;
                        if !(64..=16 * 1024 * 1024).contains(&position)
                            || block
                                .get(found + position..found + position + 4)
                                .is_some_and(|magic| magic != b"PE\0\0")
                        {
                            continue;
                        }
                    }
                    0
                }
                _ => 0,
            };
            let Some(offset) = (base + found as u64).checked_sub(displacement) else {
                continue;
            };
            if hits.len() == limit {
                return (hits, true, Vec::new());
            }
            let format = if matches!(format, Format::Skippable) && block[found - 1] == 0x5e {
                Format::ZstdIndex
            } else {
                *format
            };
            hits.push(Candidate { offset, format });
        }
    }
    for finder in XZ_CHECK_FINDERS.iter() {
        for found in finder.find_iter(block) {
            let Some(start) = found.checked_sub(XZ_MAGIC.len()) else {
                continue;
            };
            if found + finder.needle().len() <= carry || &block[start..found] == XZ_MAGIC {
                continue;
            }
            if hits.len() == limit {
                return (hits, true, Vec::new());
            }
            hits.push(Candidate {
                offset: base + start as u64,
                format: Format::Stream(Codec::Xz {
                    damaged_signature: Some(block[start..found].try_into().unwrap()),
                }),
            });
        }
    }
    for (finder, signature) in IMAGE_FINDERS.iter().zip(image::SIGNATURES) {
        if signature.kind == image::Kind::JxlRaw && base != 0 {
            continue;
        }
        for found in finder.find_iter(block) {
            let end = found + signature.lookahead;
            if end <= carry || end > block.len() || found < signature.before {
                continue;
            }
            let start = found - signature.before;
            if signature.kind == image::Kind::JxlRaw && start != 0 {
                break;
            }
            if signature.plausible(&block[start..end]) {
                if hits.len() == limit {
                    return (hits, true, Vec::new());
                }
                hits.push(Candidate {
                    offset: base + start as u64,
                    format: Format::Image(signature.kind),
                });
            }
        }
    }
    let gzip = GZIP_RECOVERY
        .find_iter(block)
        .filter_map(|found| {
            let start = found.checked_sub(2)?;
            let offset = base + start as u64;
            let end = found + 9;
            if end <= carry || end > block.len() || offset == 0 || block[start..].starts_with(GZIP)
            {
                return None;
            }
            let xfl = block[found + 6];
            let os = block[found + 7];
            let deflate_type = block[found + 8] & 6;
            (matches!(xfl, 0 | 2 | 4) && (os <= 13 || os == 255) && deflate_type != 6)
                .then(|| (offset, block[start..found].try_into().unwrap()))
        })
        .take(GZIP_RECOVERY_LIMIT + 1)
        .collect();
    (hits, false, gzip)
}

pub(crate) fn prefix(input: &mut File, size: u64) -> io::Result<[u8; 4]> {
    let mut prefix = [0; 4];
    read_at(input, 0, &mut prefix[..size.min(4) as usize])?;
    Ok(prefix)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;
    use std::time::{Duration, Instant};

    #[test]
    fn worker_counts_agree_on_signatures_crossing_segment_edges() {
        let mut bytes = vec![0xa5; 5 * SEGMENT];
        bytes[SEGMENT - 1..SEGMENT + 2].copy_from_slice(GZIP);
        let riff = b"RIFF\x10\0\0\0WEBP";
        bytes[3 * SEGMENT - 10..3 * SEGMENT + 2].copy_from_slice(riff);
        let mut input = tempfile::tempfile().unwrap();
        input.write_all(&bytes).unwrap();
        let length = bytes.len() as u64;
        let mut run = |workers| {
            let mut budget = Budget {
                started: Instant::now(),
                duration: Duration::from_secs(60),
                scan_left: length,
                decoder_left: 0,
                output_left: 0,
                candidates_left: 1,
                entries_left: 0,
            };
            let result = find_with_workers(
                &mut input,
                length,
                length,
                &mut budget,
                true,
                false,
                workers,
            )
            .unwrap();
            assert_eq!(budget.scan_left, 0);
            assert_eq!(budget.candidates_left, 1);
            assert_eq!(result.limited, None);
            assert_eq!(result.hits.len(), 2);
            assert!(matches!(
                result.hits[0].format,
                Format::Stream(Codec::Gzip { .. })
            ));
            assert!(matches!(
                result.hits[1].format,
                Format::Image(image::Kind::Webp)
            ));
            assert_eq!(result.hits[0].offset, SEGMENT as u64 - 1);
            assert_eq!(result.hits[1].offset, 3 * SEGMENT as u64 - 10);
            result.sha256
        };
        assert_eq!(run(1), run(3));
    }
}
