mod lzop;

use std::fs::File;
use std::hash::Hasher as _;
use std::io::{self, BufRead, BufReader, Cursor, Read, Seek, SeekFrom, Write};
use std::path::Path;

use crc32fast::Hasher;
use flate2::{Decompress, FlushDecompress, Status};
use sha2::{Digest, Sha256};
use tempfile::NamedTempFile;

use crate::{Budget, Problem, Span, invalid, le16, le32};

const BLOCK: usize = 32 * 1024;
pub(crate) const XZ_MAGIC: &[u8; 6] = b"\xfd7zXZ\0";
pub(crate) const LZIP_MAGIC: &[u8; 4] = b"LZIP";
pub(crate) const SNAPPY_MAGIC: &[u8; 10] = b"\xff\x06\0\0sNaPpY";
pub(crate) const LZ4_LEGACY_MAGIC: &[u8; 4] = b"\x02\x21\x4c\x18";
pub(crate) use lzop::MAGIC as LZOP_MAGIC;
const LZ4_LEGACY_BLOCK: usize = 8 * 1024 * 1024;

#[derive(Clone, Copy)]
pub(crate) enum Codec {
    Stored,
    Deflate,
    Gzip { damaged_signature: Option<[u8; 2]> },
    GzipMissingSignature,
    Zlib,
    Xz { damaged_signature: Option<[u8; 6]> },
    Bzip2,
    Zstd,
    Lz4,
    Lz4Legacy,
    Lzip,
    Lzop,
    Snappy,
}

impl Codec {
    pub(crate) fn format(self) -> &'static str {
        match self {
            Self::Stored => "stored",
            Self::Deflate => "deflate",
            Self::Gzip { .. } | Self::GzipMissingSignature => "gzip",
            Self::Zlib => "zlib",
            Self::Xz { .. } => "xz",
            Self::Bzip2 => "bzip2",
            Self::Zstd => "zstd",
            Self::Lz4 => "lz4",
            Self::Lz4Legacy => "lz4-legacy",
            Self::Lzip => "lzip",
            Self::Lzop => "lzop",
            Self::Snappy => "snappy",
        }
    }
}

pub(crate) struct Decoded {
    pub output: Output,
    pub read: u64,
    pub crc: u32,
}

pub(crate) struct Output {
    pub file: NamedTempFile,
    pub size: u64,
    pub sha256: String,
}

pub(crate) fn decode(
    input: &mut File,
    span: Span,
    codec: Codec,
    directory: &Path,
    budget: &mut Budget,
    expected_size: Option<u64>,
) -> Result<Decoded, Problem> {
    budget.check_time()?;
    if expected_size.is_some_and(|size| size > budget.output_left) {
        return Err(Problem::Limited("decompressed byte budget"));
    }
    let span = match codec {
        Codec::Lz4 => lz4_span(input, span, budget)?,
        Codec::Lz4Legacy => lz4_legacy_span(input, span, budget)?,
        _ => span,
    };
    let available = span.length.min(budget.decoder_left);
    input.seek(SeekFrom::Start(span.offset))?;
    let mut limited = input.take(available);
    let mut data = BufReader::with_capacity(BLOCK, &mut limited);
    let mut sink = Sink {
        file: NamedTempFile::new_in(directory)?,
        size: 0,
        hash: Sha256::new(),
        crc: Some(Hasher::new()),
        xxh: None,
        expected_size,
    };

    let result = match codec {
        Codec::Stored => copy(&mut data, &mut sink, budget),
        Codec::Deflate => inflate(&mut data, &mut sink, budget, false),
        Codec::Zlib => inflate(&mut data, &mut sink, budget, true),
        Codec::Gzip { damaged_signature } => {
            gzip(&mut data, &mut sink, budget, damaged_signature.is_some())
        }
        Codec::GzipMissingSignature => gzip(
            &mut Cursor::new([0x1f, 0x8b]).chain(&mut data),
            &mut sink,
            budget,
            false,
        ),
        Codec::Xz {
            damaged_signature: None,
        } => xz(&mut data, &mut sink, budget),
        Codec::Xz {
            damaged_signature: Some(_),
        } => data
            .read_exact(&mut [0; XZ_MAGIC.len()])
            .map_err(Problem::Io)
            .and_then(|()| {
                xz(
                    &mut Cursor::new(XZ_MAGIC).chain(&mut data),
                    &mut sink,
                    budget,
                )
            }),
        Codec::Bzip2 => bzip(&mut data, &mut sink, budget),
        Codec::Zstd => zstd_frame(&mut data, &mut sink, budget),
        Codec::Lz4 => lz4(&mut data, &mut sink, budget),
        Codec::Lz4Legacy => lz4_legacy(&mut data, &mut sink, budget),
        Codec::Lzip => lzip(&mut data, &mut sink, budget),
        Codec::Lzop => lzop::decode(&mut data, &mut sink, budget),
        Codec::Snappy => copy(
            &mut snap::read::FrameDecoder::new(&mut data),
            &mut sink,
            budget,
        )
        .map_err(|error| match error {
            Problem::Io(error) if error.kind() == io::ErrorKind::Other => {
                invalid(error.to_string())
            }
            error => error,
        }),
    };
    let buffered = data.buffer().len();
    let fetched = available - limited.limit();
    budget.decoder_left -= fetched;
    if available < span.length
        && fetched == available
        && !matches!(result, Err(Problem::Limited(_)))
        && (result.is_err()
            || matches!(
                codec,
                Codec::Stored | Codec::Lz4 | Codec::Lz4Legacy | Codec::Snappy
            ))
    {
        return Err(Problem::Limited("decoder input byte budget"));
    }
    result?;
    let read = fetched - buffered as u64;
    if matches!(codec, Codec::Lz4 | Codec::Lz4Legacy) && read != span.length {
        return Err(invalid("LZ4 decoder stopped before the frame end"));
    }
    Ok(Decoded {
        output: Output {
            file: sink.file,
            size: sink.size,
            sha256: format!("{:x}", sink.hash.finalize()),
        },
        read,
        crc: sink.crc.expect("stream checksum enabled").finalize(),
    })
}

struct Sink {
    file: NamedTempFile,
    size: u64,
    hash: Sha256,
    crc: Option<Hasher>,
    xxh: Option<twox_hash::XxHash64>,
    expected_size: Option<u64>,
}

pub(crate) fn capture(
    directory: &Path,
    budget: &mut Budget,
    expected_size: Option<u64>,
    mut read: impl FnMut(&mut [u8]) -> Result<usize, Problem>,
) -> Result<Output, Problem> {
    if expected_size.is_some_and(|size| size > budget.output_left) {
        return Err(Problem::Limited("decompressed byte budget"));
    }
    let mut sink = Sink {
        file: NamedTempFile::new_in(directory)?,
        size: 0,
        hash: Sha256::new(),
        crc: None,
        xxh: None,
        expected_size,
    };
    let mut buffer = [0; BLOCK];
    loop {
        budget.check_time()?;
        let count = read(&mut buffer)?;
        if count == 0 {
            break;
        }
        sink.append(&buffer[..count], budget)?;
    }
    if expected_size.is_some_and(|size| size != sink.size) {
        return Err(invalid("decoded size differs from archive entry size"));
    }
    Ok(Output {
        file: sink.file,
        size: sink.size,
        sha256: format!("{:x}", sink.hash.finalize()),
    })
}

impl Sink {
    fn crc(&self) -> u32 {
        self.crc
            .as_ref()
            .expect("stream checksum enabled")
            .clone()
            .finalize()
    }

    fn append(&mut self, data: &[u8], budget: &mut Budget) -> Result<(), Problem> {
        if data.len() as u64 > budget.output_left {
            budget.output_left = 0;
            return Err(Problem::Limited("decompressed byte budget"));
        }
        budget.output_left -= data.len() as u64;
        if self
            .expected_size
            .is_some_and(|size| data.len() as u64 > size - self.size)
        {
            return Err(invalid("decoded size exceeds declared length"));
        }
        self.file.as_file_mut().write_all(data)?;
        self.size += data.len() as u64;
        self.hash.update(data);
        if let Some(crc) = &mut self.crc {
            crc.update(data);
        }
        if let Some(hash) = &mut self.xxh {
            hash.write(data);
        }
        Ok(())
    }
}

fn copy(source: &mut impl Read, sink: &mut Sink, budget: &mut Budget) -> Result<(), Problem> {
    let mut output = [0; BLOCK];
    loop {
        budget.check_time()?;
        match source.read(&mut output) {
            Ok(0) => return Ok(()),
            Ok(n) => sink.append(&output[..n], budget)?,
            Err(error) if error.kind() == io::ErrorKind::Interrupted => continue,
            Err(error) => return Err(error.into()),
        }
    }
}

fn inflate(
    source: &mut impl BufRead,
    sink: &mut Sink,
    budget: &mut Budget,
    zlib: bool,
) -> Result<(), Problem> {
    let mut decoder = Decompress::new(zlib);
    drive(source, sink, budget, |input, output| {
        let before = decoder.total_in();
        let written = decoder.total_out();
        let end = decoder
            .decompress(input, output, FlushDecompress::None)
            .map(|status| status == Status::StreamEnd)
            .map_err(|error| invalid(error.to_string()));
        (
            decoder.total_in() - before,
            decoder.total_out() - written,
            end,
        )
    })
}

fn drive(
    source: &mut impl BufRead,
    sink: &mut Sink,
    budget: &mut Budget,
    mut step: impl FnMut(&[u8], &mut [u8]) -> (u64, u64, Result<bool, Problem>),
) -> Result<(), Problem> {
    let mut output = [0; BLOCK];
    loop {
        budget.check_time()?;
        let (read, produced, end) = step(source.fill_buf()?, &mut output);
        source.consume(read as usize);
        sink.append(&output[..produced as usize], budget)?;
        if end? {
            return Ok(());
        }
        if read == 0 && produced == 0 {
            return Err(invalid("compressed stream ended before its end marker"));
        }
    }
}

fn xz(source: &mut impl BufRead, sink: &mut Sink, budget: &mut Budget) -> Result<(), Problem> {
    use xz2::stream::{Action, Error, Status, Stream, TELL_UNSUPPORTED_CHECK};

    let mut decoder = Stream::new_stream_decoder(128 * 1024 * 1024, TELL_UNSUPPORTED_CHECK)
        .map_err(|error| invalid(error.to_string()))?;
    drive(source, sink, budget, |input, output| {
        let before = decoder.total_in();
        let written = decoder.total_out();
        let end = match decoder.process(input, output, Action::Run) {
            Err(Error::MemLimit) => Err(Problem::Limited("XZ decoder memory budget")),
            Err(Error::UnsupportedCheck) => Err(Problem::Unsupported("XZ integrity check".into())),
            Err(error) => Err(invalid(error.to_string())),
            Ok(status) => Ok(status == Status::StreamEnd),
        };
        (
            decoder.total_in() - before,
            decoder.total_out() - written,
            end,
        )
    })
}

fn lzip(source: &mut impl BufRead, sink: &mut Sink, budget: &mut Budget) -> Result<(), Problem> {
    use xz2::stream::{Action, Error, Status, Stream};

    let mut header = [0; 6];
    source.read_exact(&mut header)?;
    if &header[..4] != LZIP_MAGIC || !matches!(header[4], 0 | 1) {
        return Err(invalid("invalid lzip signature or version"));
    }
    let power = header[5] & 31;
    if !(12..=29).contains(&power) {
        return Err(invalid("invalid lzip dictionary size"));
    }
    let base = 1u32 << power;
    let dictionary = base - (base / 16) * u32::from(header[5] >> 5);
    if dictionary < 4096 {
        return Err(invalid("invalid lzip dictionary size"));
    }
    let mut alone = [0xff; 13];
    alone[0] = 0x5d;
    alone[1..5].copy_from_slice(&dictionary.to_le_bytes());
    let mut decoder =
        Stream::new_lzma_decoder(128 * 1024 * 1024).map_err(|error| invalid(error.to_string()))?;
    drive(
        &mut Cursor::new(alone).chain(&mut *source),
        sink,
        budget,
        |input, output| {
            let read = decoder.total_in();
            let written = decoder.total_out();
            let result = match decoder.process(input, output, Action::Run) {
                Ok(status) => Ok(status == Status::StreamEnd),
                Err(Error::MemLimit) => Err(Problem::Limited("lzip decoder memory budget")),
                Err(error) => Err(invalid(error.to_string())),
            };
            (
                decoder.total_in() - read,
                decoder.total_out() - written,
                result,
            )
        },
    )?;
    let mut trailer = [0; 12];
    source.read_exact(&mut trailer)?;
    let size = u64::from_le_bytes(trailer[4..].try_into().unwrap());
    if size != sink.size || le32(&trailer, 0) != sink.crc() {
        return Err(invalid("lzip CRC or uncompressed size mismatch"));
    }
    if header[4] == 1 {
        let mut member_size = [0; 8];
        source.read_exact(&mut member_size)?;
        let member_size = u64::from_le_bytes(member_size);
        if member_size != decoder.total_in() - alone.len() as u64 + 26 {
            return Err(invalid("lzip member size mismatch"));
        }
    }
    Ok(())
}

fn bzip(source: &mut impl BufRead, sink: &mut Sink, budget: &mut Budget) -> Result<(), Problem> {
    let mut decoder = bzip2::Decompress::new(false);
    drive(source, sink, budget, |input, output| {
        let before = decoder.total_in();
        let written = decoder.total_out();
        let end = decoder
            .decompress(input, output)
            .map(|status| status == bzip2::Status::StreamEnd)
            .map_err(|error| invalid(error.to_string()));
        (
            decoder.total_in() - before,
            decoder.total_out() - written,
            end,
        )
    })
}

fn zstd_frame(
    source: &mut impl BufRead,
    sink: &mut Sink,
    budget: &mut Budget,
) -> Result<(), Problem> {
    use zstd::stream::raw::{DParameter, Decoder, InBuffer, Operation, OutBuffer};

    if let Some(id) = zstd::zstd_safe::get_dict_id_from_frame(source.fill_buf()?) {
        return Err(Problem::Unsupported(format!(
            "Zstd dictionary {id} required"
        )));
    }
    let mut decoder = Decoder::new()?;
    decoder.set_parameter(DParameter::WindowLogMax(27))?;
    drive(source, sink, budget, |input, output| {
        let mut input = InBuffer::around(input);
        let mut output = OutBuffer::around(output);
        let end = decoder
            .run(&mut input, &mut output)
            .map(|remaining| remaining == 0)
            .map_err(|error| invalid(error.to_string()));
        (input.pos() as u64, output.pos() as u64, end)
    })
}

pub(crate) fn decode_zstd_seekable(
    file: &mut File,
    table: &crate::zstd_seekable::Table,
    directory: &Path,
    budget: &mut Budget,
) -> Result<Output, Problem> {
    let unpacked: u64 = table.frames.iter().map(|frame| frame.unpacked).sum();
    if unpacked > budget.output_left {
        return Err(Problem::Limited("decompressed byte budget"));
    }
    let mut sink = Sink {
        file: NamedTempFile::new_in(directory)?,
        size: 0,
        hash: Sha256::new(),
        crc: None,
        xxh: None,
        expected_size: None,
    };
    file.seek(SeekFrom::Start(table.span.offset))?;
    for frame in &table.frames {
        budget.check_time()?;
        budget.decoder_left = budget
            .decoder_left
            .checked_sub(frame.packed)
            .ok_or(Problem::Limited("decoder input byte budget"))?;
        let mut source = BufReader::with_capacity(BLOCK, (&mut *file).take(frame.packed));
        let header = source.fill_buf()?;
        let end = sink.size + frame.unpacked;
        sink.expected_size = Some(end);
        sink.xxh = frame.checksum.map(|_| twox_hash::XxHash64::with_seed(0));
        if header.starts_with(b"\x28\xb5\x2f\xfd") {
            zstd_frame(&mut source, &mut sink, budget)?;
            if source.get_ref().limit() != 0 || !source.buffer().is_empty() {
                return Err(invalid("Zstd frame ended before its seek-table extent"));
            }
        } else if header.len() >= 8
            && le32(header, 0) & 0xffff_fff0 == 0x184d_2a50
            && frame.packed == 8 + u64::from(le32(header, 4))
            && frame.unpacked == 0
        {
            let remaining = source.get_ref().limit();
            source
                .into_inner()
                .into_inner()
                .seek(SeekFrom::Current(remaining as i64))?;
        } else {
            return Err(invalid("invalid indexed Zstd frame type or length"));
        }
        if sink.size != end {
            return Err(invalid(
                "Zstd decoded length differs from the seek-table entry",
            ));
        }
        if let (Some(expected), Some(hash)) = (frame.checksum, sink.xxh.take())
            && hash.finish() as u32 != expected
        {
            return Err(invalid("Zstd seek-table frame checksum mismatch"));
        }
    }
    Ok(Output {
        file: sink.file,
        size: sink.size,
        sha256: format!("{:x}", sink.hash.finalize()),
    })
}

fn lz4_span(input: &mut File, mut span: Span, budget: &mut Budget) -> Result<Span, Problem> {
    let limit = span.offset + span.length;
    let mut descriptor = [0; 6];
    read_lz4_field(input, span.offset, limit, &mut descriptor, budget)?;
    let flags = descriptor[4];
    let block_limit = match descriptor[5] >> 4 {
        4..=7 => 1u64 << (8 + 2 * (descriptor[5] >> 4)),
        _ => return Err(invalid("invalid LZ4 block size code")),
    };
    if flags & 0xc2 != 0x40 || descriptor[5] & 15 != 0 {
        return Err(invalid("invalid LZ4 frame flags"));
    }
    if flags & 1 != 0 {
        return Err(Problem::Unsupported(
            "LZ4 frame requires a dictionary".into(),
        ));
    }
    let mut offset = span.offset + 7 + if flags & 8 != 0 { 8 } else { 0 };
    loop {
        budget.check_time()?;
        let mut field = [0; 4];
        read_lz4_field(input, offset, limit, &mut field, budget)?;
        offset += 4;
        let block = le32(&field, 0);
        if block == 0 {
            let checksum_size = if flags & 4 != 0 { 4 } else { 0 };
            if limit - offset < checksum_size {
                return Err(invalid("truncated LZ4 content checksum"));
            }
            span.length = offset - span.offset + checksum_size;
            return Ok(span);
        }
        let size = u64::from(block & 0x7fff_ffff);
        let checksum_size = if flags & 16 != 0 { 4 } else { 0 };
        if size > block_limit || size + checksum_size > limit - offset {
            return Err(invalid("invalid or truncated LZ4 block"));
        }
        offset += size + checksum_size;
    }
}

fn lz4(source: &mut impl BufRead, sink: &mut Sink, budget: &mut Budget) -> Result<(), Problem> {
    use lz4_flex::frame::{Error, FrameDecoder};

    let mut decoder = FrameDecoder::new(source);
    let mut output = [0; BLOCK];
    loop {
        budget.check_time()?;
        match decoder.read(&mut output) {
            Ok(0) if decoder.get_mut().fill_buf()?.is_empty() => return Ok(()),
            Ok(size) => sink.append(&output[..size], budget)?,
            Err(error) if error.kind() == io::ErrorKind::Interrupted => continue,
            Err(error) if error.get_ref().is_some_and(|inner| inner.is::<Error>()) => {
                return Err(invalid(error.to_string()));
            }
            Err(error) => return Err(error.into()),
        }
    }
}

fn lz4_legacy_span(input: &mut File, span: Span, budget: &mut Budget) -> Result<Span, Problem> {
    let limit = span.offset + span.length;
    let mut offset = span.offset + 4;
    let mut blocks = 0;
    while offset < limit {
        budget.check_time()?;
        let mut field = [0; 4];
        read_lz4_field(input, offset, limit, &mut field, budget)?;
        let length = le32(&field, 0);
        if &field == LZ4_LEGACY_MAGIC
            || &field == b"\x04\x22\x4d\x18"
            || length & !15 == 0x184d_2a50
        {
            break;
        }
        offset += 4;
        if length == 0 {
            break;
        }
        if length as usize > lz4_flex::block::get_maximum_output_size(LZ4_LEGACY_BLOCK)
            || u64::from(length) > limit - offset
        {
            return Err(invalid("invalid or truncated legacy LZ4 block"));
        }
        offset += u64::from(length);
        blocks += 1;
    }
    if blocks == 0 {
        return Err(invalid("empty legacy LZ4 frame"));
    }
    Ok(Span {
        offset: span.offset,
        length: offset - span.offset,
    })
}

fn lz4_legacy(
    source: &mut impl BufRead,
    sink: &mut Sink,
    budget: &mut Budget,
) -> Result<(), Problem> {
    let mut field = [0; 4];
    source.read_exact(&mut field)?;
    if &field != LZ4_LEGACY_MAGIC {
        return Err(invalid("invalid legacy LZ4 magic"));
    }
    let mut compressed = Vec::new();
    let mut output = vec![0; LZ4_LEGACY_BLOCK];
    let mut previous = LZ4_LEGACY_BLOCK;
    while !source.fill_buf()?.is_empty() {
        budget.check_time()?;
        source.read_exact(&mut field)?;
        let length = le32(&field, 0) as usize;
        if length == 0 {
            return Ok(());
        }
        if previous != LZ4_LEGACY_BLOCK
            || length > lz4_flex::block::get_maximum_output_size(LZ4_LEGACY_BLOCK)
        {
            return Err(invalid("invalid legacy LZ4 block sequence"));
        }
        compressed.resize(length, 0);
        source.read_exact(&mut compressed)?;
        previous = lz4_flex::block::decompress_into(&compressed, &mut output)
            .map_err(|error| invalid(error.to_string()))?;
        sink.append(&output[..previous], budget)?;
    }
    Ok(())
}

fn read_lz4_field(
    input: &mut File,
    offset: u64,
    end: u64,
    field: &mut [u8],
    budget: &mut Budget,
) -> Result<(), Problem> {
    if !offset
        .checked_add(field.len() as u64)
        .is_some_and(|next| next <= end)
    {
        return Err(invalid("truncated LZ4 frame"));
    }
    budget.decoder_left = budget
        .decoder_left
        .checked_sub(field.len() as u64)
        .ok_or(Problem::Limited("decoder input byte budget"))?;
    crate::read_at(input, offset, field)?;
    Ok(())
}

fn gzip(
    source: &mut impl BufRead,
    sink: &mut Sink,
    budget: &mut Budget,
    repair_magic: bool,
) -> Result<(), Problem> {
    let mut header = [0; 10];
    source.read_exact(&mut header)?;
    if header[2] != 8 || header[3] & 0xe0 != 0 {
        return Err(invalid("invalid gzip method or flags"));
    }
    if repair_magic {
        header[..2].copy_from_slice(b"\x1f\x8b");
    } else if &header[..2] != b"\x1f\x8b" {
        return Err(invalid("invalid gzip signature"));
    }
    let flags = header[3];
    let mut header_crc = Hasher::new();
    header_crc.update(&header);

    if flags & 4 != 0 {
        let mut length = [0; 2];
        source.read_exact(&mut length)?;
        header_crc.update(&length);
        let mut remaining = usize::from(le16(&length, 0));
        while remaining > 0 {
            budget.check_time()?;
            let bytes = source.fill_buf()?;
            if bytes.is_empty() {
                return Err(invalid("truncated gzip extra field"));
            }
            let read = remaining.min(bytes.len());
            header_crc.update(&bytes[..read]);
            source.consume(read);
            remaining -= read;
        }
    }
    for flag in [8, 16] {
        if flags & flag != 0 {
            gzip_text_field(source, &mut header_crc, budget)?;
        }
    }
    if flags & 2 != 0 {
        let mut crc = [0; 2];
        source.read_exact(&mut crc)?;
        if header_crc.finalize() as u16 != le16(&crc, 0) {
            return Err(invalid("gzip header CRC mismatch"));
        }
    }

    inflate(source, sink, budget, false)?;
    let mut trailer = [0; 8];
    source.read_exact(&mut trailer)?;
    if sink.crc() != le32(&trailer, 0) || sink.size as u32 != le32(&trailer, 4) {
        return Err(invalid("gzip CRC or uncompressed size mismatch"));
    }
    Ok(())
}

fn gzip_text_field(
    source: &mut impl BufRead,
    crc: &mut Hasher,
    budget: &Budget,
) -> Result<(), Problem> {
    let mut remaining = 64 * 1024;
    while remaining > 0 {
        budget.check_time()?;
        let bytes = source.fill_buf()?;
        if bytes.is_empty() {
            return Err(invalid("truncated gzip header string"));
        }
        let bytes = &bytes[..bytes.len().min(remaining)];
        if let Some(end) = memchr::memchr(0, bytes) {
            crc.update(&bytes[..=end]);
            source.consume(end + 1);
            return Ok(());
        }
        let read = bytes.len();
        crc.update(bytes);
        source.consume(read);
        remaining -= read;
    }
    Err(Problem::Limited("gzip header string length"))
}

pub(crate) fn write_output(
    bytes: &[u8],
    directory: &Path,
    budget: &Budget,
    known_sha256: Option<String>,
) -> Result<Output, Problem> {
    let mut file = NamedTempFile::new_in(directory)?;
    let mut hash = known_sha256.is_none().then(Sha256::new);
    for chunk in bytes.chunks(64 * 1024) {
        budget.check_time()?;
        file.as_file_mut().write_all(chunk)?;
        if let Some(hash) = &mut hash {
            hash.update(chunk);
        }
    }
    let sha256 = known_sha256.unwrap_or_else(|| format!("{:x}", hash.unwrap().finalize()));
    Ok(Output {
        file,
        size: bytes.len() as u64,
        sha256,
    })
}
