mod bmff;
mod jpeg2000;
mod jpegxl;
pub(crate) mod metadata;
mod photoshop;
mod tiff;

use std::fs::File;

use crate::{Budget, ImageInfo, JpegImage, Problem, Span, invalid, jpeg, le16, le32, read_at};

#[derive(Clone, Copy, PartialEq, Eq)]
pub(crate) enum Kind {
    Jpeg,
    Png,
    Gif,
    Webp,
    Bmp,
    Tiff,
    BigTiff,
    Dng,
    Jp2,
    J2k,
    Jxl,
    JxlRaw,
    Psd,
    Psb,
    Ico,
    Avif,
    Heif,
    Bmff,
    DamagedPng,
    DamagedJpeg,
}

pub(crate) struct Signature {
    pub kind: Kind,
    pub bytes: &'static [u8],
    pub before: usize,
    pub lookahead: usize,
}

pub(crate) const SIGNATURES: &[Signature] = &[
    Signature::new(Kind::Jpeg, jpeg::MAGIC, 0, 3),
    Signature::new(Kind::Png, PNG, 0, 8),
    Signature::new(Kind::Gif, b"GIF8", 0, 6),
    Signature::new(Kind::Webp, b"WEBP", 8, 4),
    Signature::new(Kind::Bmp, b"BM", 0, 18),
    Signature::new(Kind::Tiff, b"II*\0", 0, 4),
    Signature::new(Kind::Tiff, b"MM\0*", 0, 4),
    Signature::new(Kind::BigTiff, b"II+\0\x08\0\0\0", 0, 8),
    Signature::new(Kind::BigTiff, b"MM\0+\0\x08\0\0", 0, 8),
    Signature::new(Kind::Jp2, jpeg2000::JP2, 0, 12),
    Signature::new(Kind::J2k, jpeg2000::CODESTREAM, 0, 4),
    Signature::new(Kind::Jxl, jpegxl::CONTAINER, 0, 12),
    Signature::new(Kind::JxlRaw, jpegxl::CODESTREAM, 0, 2),
    Signature::new(Kind::Psd, photoshop::MAGIC, 0, 6),
    Signature::new(Kind::Ico, b"\0\0\x01\0", 0, 22),
    Signature::new(Kind::Bmff, b"ftyp", 4, 4),
    Signature::new(Kind::DamagedPng, b"\0\0\0\x0dIHDR", 8, 8),
    Signature::new(Kind::DamagedJpeg, b"JFIF\0", 6, 5),
    Signature::new(Kind::DamagedJpeg, b"Exif\0\0", 6, 6),
];

impl Signature {
    const fn new(kind: Kind, bytes: &'static [u8], before: usize, lookahead: usize) -> Self {
        Self {
            kind,
            bytes,
            before,
            lookahead,
        }
    }

    pub(crate) fn plausible(&self, header: &[u8]) -> bool {
        match self.kind {
            Kind::Gif => matches!(&header[4..6], b"7a" | b"9a"),
            Kind::Psd => matches!(&header[4..6], b"\0\x01" | b"\0\x02"),
            Kind::Webp => header.starts_with(b"RIFF"),
            Kind::Bmp => bmp_prefix(header),
            Kind::Ico => {
                let count = u32::from(le16(header, 4));
                count != 0
                    && valid_icon_entry(&header[6..])
                    && le32(header, 14) >= 12
                    && le32(header, 18) >= 6 + 16 * count
            }
            Kind::Bmff => {
                let size = be32(header, 0);
                size == 1 || size >= 16 && size.is_multiple_of(4)
            }
            Kind::DamagedPng => !header.starts_with(PNG),
            Kind::DamagedJpeg => {
                !header.starts_with(b"\xff\xd8")
                    && matches!(
                        (&header[2..4], &header[6..]),
                        (b"\xff\xe0", b"JFIF\0") | (b"\xff\xe1", b"Exif\0\0")
                    )
            }
            _ => true,
        }
    }
}

impl Kind {
    pub(crate) fn name(self) -> &'static str {
        match self {
            Self::Jpeg => "jpeg",
            Self::Png => "png",
            Self::Gif => "gif",
            Self::Webp => "webp",
            Self::Bmp => "bmp",
            Self::Tiff => "tiff",
            Self::BigTiff => "bigtiff",
            Self::Dng => "dng",
            Self::Jp2 => "jp2",
            Self::J2k => "j2k",
            Self::Jxl | Self::JxlRaw => "jxl",
            Self::Psd => "psd",
            Self::Psb => "psb",
            Self::Ico => "ico",
            Self::Avif => "avif",
            Self::Heif => "heif",
            Self::Bmff => "isobmff",
            Self::DamagedPng | Self::DamagedJpeg => "image-signature-repair",
        }
    }

    pub(crate) fn damaged(self) -> bool {
        matches!(self, Self::DamagedPng | Self::DamagedJpeg)
    }

    pub(crate) fn extension(self) -> &'static str {
        match self {
            Self::Jpeg => "jpg",
            Self::BigTiff => "tif",
            _ => self.name(),
        }
    }
}

pub(crate) struct Image {
    pub span: Span,
    pub kind: Kind,
    pub info: ImageInfo,
    pub jpeg: Option<JpegImage>,
    pub evidence: &'static str,
}

struct Layout {
    length: u64,
    dimensions: Option<(u32, u32)>,
    evidence: &'static str,
}

pub(crate) fn probe(
    input: &mut File,
    size: u64,
    offset: u64,
    kind: Kind,
    budget: &mut Budget,
) -> Result<Option<Image>, Problem> {
    if kind == Kind::Jpeg {
        let (span, image) = jpeg::probe(input, size, offset, budget)?;
        return Ok(Some(Image {
            span,
            kind,
            info: ImageInfo::new(Some((u32::from(image.width), u32::from(image.height)))),
            jpeg: Some(image),
            evidence: "JPEG frame and scan headers, segment bounds and end marker checked",
        }));
    }
    let mut source = Source {
        input,
        offset,
        len: size - offset,
        budget,
    };
    let (kind, layout) = match kind {
        Kind::Png => (kind, png(&mut source, false)?),
        Kind::Gif => (kind, gif(&mut source)?),
        Kind::Bmp => (kind, bmp(&mut source)?),
        Kind::Webp => (kind, webp(&mut source)?),
        Kind::Ico => (kind, ico(&mut source)?),
        Kind::Tiff | Kind::BigTiff => tiff::probe(&mut source)?,
        Kind::Jp2 => (kind, jpeg2000::boxed(&mut source)?),
        Kind::J2k => (kind, jpeg2000::codestream(&mut source)?),
        Kind::Jxl | Kind::JxlRaw => (kind, jpegxl::probe(&mut source, kind == Kind::Jxl)?),
        Kind::Psd => photoshop::probe(&mut source)?,
        Kind::Bmff => match bmff::probe(&mut source)? {
            Some(result) => result,
            None => return Ok(None),
        },
        _ => unreachable!("image scanner only passes signature kinds"),
    };
    Ok(Some(Image {
        span: Span {
            offset,
            length: layout.length,
        },
        kind,
        info: ImageInfo::new(layout.dimensions),
        jpeg: None,
        evidence: layout.evidence,
    }))
}

struct Source<'a> {
    input: &'a mut File,
    offset: u64,
    len: u64,
    budget: &'a mut Budget,
}

impl Source<'_> {
    fn end(&self, start: u64, length: u64) -> Result<u64, Problem> {
        start
            .checked_add(length)
            .filter(|&end| end <= self.len)
            .ok_or_else(|| invalid("image structure extends beyond input"))
    }

    fn bytes<const N: usize>(&mut self, start: u64) -> Result<[u8; N], Problem> {
        let mut bytes = [0; N];
        self.read(start, &mut bytes)?;
        Ok(bytes)
    }

    fn read(&mut self, start: u64, bytes: &mut [u8]) -> Result<(), Problem> {
        self.budget.check_time()?;
        self.end(start, bytes.len() as u64)?;
        self.budget.decoder_left = self
            .budget
            .decoder_left
            .checked_sub(bytes.len() as u64)
            .ok_or(Problem::Limited("decoder input byte budget"))?;
        read_at(self.input, self.offset + start, bytes)?;
        Ok(())
    }
}

const PNG: &[u8; 8] = b"\x89PNG\r\n\x1a\n";

fn png(source: &mut Source<'_>, repair: bool) -> Result<Layout, Problem> {
    let header = source.bytes::<29>(0)?;
    if (!repair && &header[..8] != PNG) || &header[8..16] != b"\0\0\0\x0dIHDR" {
        return Err(invalid("invalid PNG signature or IHDR"));
    }
    let dimensions = (be32(&header, 16), be32(&header, 20));
    let depth = header[24];
    let color = header[25];
    let valid_depth = match color {
        0 => matches!(depth, 1 | 2 | 4 | 8 | 16),
        2 | 4 | 6 => matches!(depth, 8 | 16),
        3 => matches!(depth, 1 | 2 | 4 | 8),
        _ => false,
    };
    if dimensions.0 == 0
        || dimensions.1 == 0
        || dimensions.0 > i32::MAX as u32
        || dimensions.1 > i32::MAX as u32
        || !valid_depth
        || header[26..28] != [0, 0]
        || header[28] > 1
    {
        return Err(invalid("invalid PNG dimensions or color parameters"));
    }
    let mut next = 8;
    let mut palette = false;
    let mut idat = 0;
    let mut has_idat = false;
    let mut after_idat = false;
    let mut buffer = [0; 8192];
    loop {
        let chunk = source.bytes::<8>(next)?;
        let size = u64::from(be32(&chunk, 0));
        let code = &chunk[4..8];
        let start = next + 8;
        let end = source.end(start, size)?;
        if size > i32::MAX as u64
            || !code.iter().all(u8::is_ascii_alphabetic)
            || code[2].is_ascii_lowercase()
        {
            return Err(invalid("invalid PNG chunk header"));
        }
        match code {
            b"IHDR" if next == 8 => (),
            b"IHDR" => return Err(invalid("repeated PNG IHDR")),
            b"PLTE"
                if !palette
                    && !has_idat
                    && !matches!(color, 0 | 4)
                    && (3..=768).contains(&size)
                    && size.is_multiple_of(3)
                    && (color != 3 || size / 3 <= 1 << depth) =>
            {
                palette = true
            }
            b"PLTE" => return Err(invalid("invalid PNG palette")),
            b"IDAT" if !after_idat && (color != 3 || palette) => {
                has_idat = true;
                idat += size;
            }
            b"IDAT" => return Err(invalid("unexpected PNG IDAT")),
            b"IEND" if size == 0 && idat > 0 => (),
            b"IEND" => return Err(invalid("invalid PNG trailer or missing image data")),
            _ if code[0].is_ascii_uppercase() => {
                return Err(Problem::Unsupported("unknown critical PNG chunk".into()));
            }
            _ => (),
        }
        let mut crc = crc32fast::Hasher::new();
        crc.update(code);
        let mut pos = start;
        while pos < end {
            let take = (end - pos).min(buffer.len() as u64) as usize;
            source.read(pos, &mut buffer[..take])?;
            crc.update(&buffer[..take]);
            pos += take as u64;
        }
        if crc.finalize() != u32::from_be_bytes(source.bytes::<4>(end)?) {
            return Err(invalid("PNG chunk CRC mismatch"));
        }
        if code == b"IEND" {
            return Ok(Layout {
                length: end + 4,
                dimensions: Some(dimensions),
                evidence: "PNG chunk layout, CRCs and IEND checked",
            });
        }
        if has_idat && code != b"IDAT" {
            after_idat = true;
        }
        next = end + 4;
    }
}

pub(crate) struct SignatureRepair {
    pub kind: Kind,
    pub span: Span,
    pub magic: &'static [u8],
}

pub(crate) fn probe_repair(
    file: &mut File,
    size: u64,
    offset: u64,
    kind: Kind,
    budget: &mut Budget,
) -> Result<SignatureRepair, Problem> {
    match kind {
        Kind::DamagedPng => {
            let mut source = Source {
                input: file,
                offset,
                len: size - offset,
                budget,
            };
            let span = Span {
                offset,
                length: png(&mut source, true)?.length,
            };
            Ok(SignatureRepair {
                kind: Kind::Png,
                span,
                magic: PNG,
            })
        }
        Kind::DamagedJpeg => {
            let (span, _) = jpeg::probe_repaired(file, size, offset, budget)?;
            Ok(SignatureRepair {
                kind: Kind::Jpeg,
                span,
                magic: b"\xff\xd8",
            })
        }
        _ => unreachable!("only damaged image candidates are repaired"),
    }
}

fn gif(source: &mut Source<'_>) -> Result<Layout, Problem> {
    let header = source.bytes::<13>(0)?;
    if !matches!(&header[..6], b"GIF87a" | b"GIF89a") {
        return Err(invalid("invalid GIF signature"));
    }
    let dimensions = (u32::from(le16(&header, 6)), u32::from(le16(&header, 8)));
    if dimensions.0 == 0 || dimensions.1 == 0 {
        return Err(invalid("invalid GIF canvas"));
    }
    let mut next = 13 + color_table(header[10]);
    let mut images = false;
    loop {
        let [block] = source.bytes::<1>(next)?;
        next += 1;
        match block {
            0x3b if images => {
                return Ok(Layout {
                    length: next,
                    dimensions: Some(dimensions),
                    evidence: "GIF image descriptors, sub-block ranges and trailer checked",
                });
            }
            0x21 => {
                source.bytes::<1>(next)?;
                next = gif_blocks(source, next + 1)?;
            }
            0x2c => {
                let descriptor = source.bytes::<9>(next)?;
                let width = le16(&descriptor, 4);
                let height = le16(&descriptor, 6);
                if width == 0 || height == 0 {
                    return Err(invalid("invalid GIF image descriptor"));
                }
                let lzw = next + 9 + color_table(descriptor[8]);
                let [code_size, first_size] = source.bytes::<2>(lzw)?;
                if !(2..=8).contains(&code_size) || first_size == 0 {
                    return Err(invalid("invalid GIF LZW data header"));
                }
                next = gif_blocks(source, lzw + 1)?;
                images = true;
            }
            _ => return Err(invalid("invalid GIF block or missing image data")),
        }
    }
}

fn color_table(flags: u8) -> u64 {
    if flags & 0x80 == 0 {
        0
    } else {
        3 << ((flags & 7) + 1)
    }
}

fn gif_blocks(source: &mut Source<'_>, mut pos: u64) -> Result<u64, Problem> {
    loop {
        let [size] = source.bytes::<1>(pos)?;
        pos = source.end(pos + 1, u64::from(size))?;
        if size == 0 {
            return Ok(pos);
        }
    }
}

fn webp(source: &mut Source<'_>) -> Result<Layout, Problem> {
    let header = source.bytes::<12>(0)?;
    if &header[..4] != b"RIFF" || &header[8..] != b"WEBP" {
        return Err(invalid("invalid WebP RIFF header"));
    }
    let length = source.end(8, u64::from(le32(&header, 4)))?;
    if length < 20 || !length.is_multiple_of(2) {
        return Err(invalid("invalid WebP RIFF length"));
    }
    let mut pos = 12;
    let mut canvas = None;
    let mut dimensions = None;
    let mut animation = false;
    let mut animation_header = false;
    let mut animation_frame = false;
    while pos < length {
        let data = pos + 8;
        let (kind, size, end) = webp_chunk(source, pos, length)?;
        match &kind {
            b"VP8X" if pos == 12 && size == 10 => {
                let bytes = source.bytes::<10>(data)?;
                if bytes[0] & 0xc1 != 0 || bytes[1..4] != [0; 3] {
                    return Err(invalid("invalid WebP extended header flags"));
                }
                canvas = Some((le24(&bytes, 4) + 1, le24(&bytes, 7) + 1));
                animation = bytes[0] & 2 != 0;
            }
            b"VP8X" => return Err(invalid("unexpected WebP extended header")),
            b"VP8 " | b"VP8L" if !animation && dimensions.is_none() => {
                dimensions = Some(webp_dimensions(source, data, size, &kind)?);
            }
            b"VP8 " | b"VP8L" => return Err(invalid("unexpected WebP image chunk")),
            b"ANIM" if animation && !animation_header && size == 6 => animation_header = true,
            b"ANIM" => return Err(invalid("unexpected WebP animation header")),
            b"ANMF" if animation_header && size >= 24 => {
                let frame = source.bytes::<16>(data)?;
                let (width, height) = canvas.expect("animation flag comes from VP8X");
                let frame_size = (le24(&frame, 6) + 1, le24(&frame, 9) + 1);
                if le24(&frame, 0) * 2 + frame_size.0 > width
                    || le24(&frame, 3) * 2 + frame_size.1 > height
                    || frame[15] & 0xfc != 0
                {
                    return Err(invalid("invalid WebP animation frame header"));
                }
                let mut child = data + 16;
                let frame_end = data + size;
                let mut has_image = false;
                while child < frame_end {
                    let (codec, length, next) = webp_chunk(source, child, frame_end)?;
                    if matches!(&codec, b"VP8 " | b"VP8L") {
                        if has_image
                            || webp_dimensions(source, child + 8, length, &codec)? != frame_size
                        {
                            return Err(invalid("invalid WebP animation frame bitstream"));
                        }
                        has_image = true;
                    }
                    child = next;
                }
                if !has_image {
                    return Err(invalid("missing WebP animation frame bitstream"));
                }
                animation_frame = true;
            }
            b"ANMF" => return Err(invalid("invalid WebP animation frame")),
            _ => (),
        }
        pos = end;
    }
    let dimensions = match (dimensions, canvas, animation_frame) {
        (Some(image), None, false) => image,
        (Some(image), Some(canvas), false) if image == canvas => canvas,
        (None, Some(canvas), true) => canvas,
        _ => return Err(invalid("WebP image data missing or inconsistent canvas")),
    };
    Ok(Layout {
        length,
        dimensions: Some(dimensions),
        evidence: "WebP RIFF and chunk ranges and image dimensions checked",
    })
}

fn webp_chunk(
    source: &mut Source<'_>,
    pos: u64,
    limit: u64,
) -> Result<([u8; 4], u64, u64), Problem> {
    if limit - pos < 8 {
        return Err(invalid("truncated WebP chunk header"));
    }
    let header = source.bytes::<8>(pos)?;
    let size = u64::from(le32(&header, 4));
    let end = pos + 8 + size + (size & 1);
    if end > limit || !size.is_multiple_of(2) && source.bytes::<1>(end - 1)? != [0] {
        return Err(invalid("invalid WebP chunk length or padding"));
    }
    Ok((header[..4].try_into().unwrap(), size, end))
}

fn webp_dimensions(
    source: &mut Source<'_>,
    pos: u64,
    size: u64,
    kind: &[u8],
) -> Result<(u32, u32), Problem> {
    if kind == b"VP8L" && size > 5 {
        let bytes = source.bytes::<5>(pos)?;
        let flags = le32(&bytes, 1);
        if bytes[0] == 0x2f && flags >> 29 == 0 {
            return Ok(((flags & 0x3fff) + 1, ((flags >> 14) & 0x3fff) + 1));
        }
    } else if kind == b"VP8 " && size > 10 {
        let bytes = source.bytes::<10>(pos)?;
        let width = le16(&bytes, 6) & 0x3fff;
        let height = le16(&bytes, 8) & 0x3fff;
        if bytes[0] & 1 == 0 && bytes[3..6] == [0x9d, 1, 0x2a] && width > 0 && height > 0 {
            return Ok((u32::from(width), u32::from(height)));
        }
    }
    Err(invalid("invalid WebP bitstream header"))
}

fn bmp_prefix(header: &[u8]) -> bool {
    let dib = le32(header, 14);
    let pixels = le32(header, 10);
    header.starts_with(b"BM")
        && header[6..10] == [0; 4]
        && matches!(dib, 12 | 40 | 52 | 56 | 108 | 124)
        && pixels >= 14 + dib
        && le32(header, 2) > pixels
}

struct Dib {
    size: u32,
    width: u32,
    height: u32,
    bits: u16,
    compression: u32,
    array_size: u32,
    colors: u32,
    top_down: bool,
}

fn dib(source: &mut Source<'_>, start: u64, limit: u64) -> Result<Dib, Problem> {
    if limit - start < 12 {
        return Err(invalid("truncated DIB header"));
    }
    let head = source.bytes::<12>(start)?;
    let size = le32(&head, 0);
    if u64::from(size) > limit - start {
        return Err(invalid("DIB header extends beyond image"));
    }
    let result = match size {
        12 if le16(&head, 8) == 1 => Dib {
            size,
            width: u32::from(le16(&head, 4)),
            height: u32::from(le16(&head, 6)),
            bits: le16(&head, 10),
            compression: 0,
            array_size: 0,
            colors: 0,
            top_down: false,
        },
        40 | 52 | 56 | 108 | 124 => {
            let head = source.bytes::<40>(start)?;
            let width = le32(&head, 4) as i32;
            let height = le32(&head, 8) as i32;
            if width <= 0 || le16(&head, 12) != 1 {
                return Err(invalid("invalid DIB width or plane count"));
            }
            Dib {
                size,
                width: width as u32,
                height: height.unsigned_abs(),
                bits: le16(&head, 14),
                compression: le32(&head, 16),
                array_size: le32(&head, 20),
                colors: le32(&head, 32),
                top_down: height < 0,
            }
        }
        _ => return Err(Problem::Unsupported("DIB header type".into())),
    };
    if result.width == 0
        || result.height == 0
        || !matches!(result.bits, 1 | 2 | 4 | 8 | 16 | 24 | 32)
    {
        return Err(invalid("invalid DIB dimensions or sample depth"));
    }
    Ok(result)
}

impl Dib {
    fn data_start(&self) -> u64 {
        let color_bytes = if self.size == 12 { 3 } else { 4 };
        let masks = match (self.size, self.compression) {
            (40, 3) => 12,
            (40, 6) => 16,
            _ => 0,
        };
        let colors = if self.colors == 0 && self.bits <= 8 {
            1u32 << self.bits
        } else {
            self.colors
        };
        u64::from(self.size) + masks + u64::from(colors) * color_bytes
    }

    fn row_bytes(&self) -> u64 {
        (u64::from(self.width) * u64::from(self.bits)).div_ceil(32) * 4
    }
}

fn bmp(source: &mut Source<'_>) -> Result<Layout, Problem> {
    let header = source.bytes::<18>(0)?;
    if !bmp_prefix(&header) {
        return Err(invalid("invalid BMP file header"));
    }
    let length = source.end(0, u64::from(le32(&header, 2)))?;
    let pixels = u64::from(le32(&header, 10));
    let dib = dib(source, 14, length)?;
    let minimum = match dib.compression {
        0 | 3 | 6 => dib.row_bytes() * u64::from(dib.height),
        1 | 2 if !dib.top_down && dib.array_size > 0 => u64::from(dib.array_size),
        _ => return Err(Problem::Unsupported("BMP compression method".into())),
    };
    if pixels < 14 + dib.data_start() || minimum > length - pixels {
        return Err(invalid("BMP pixel array outside declared file size"));
    }
    Ok(Layout {
        length,
        dimensions: Some((dib.width, dib.height)),
        evidence: "BMP file and DIB headers and pixel range checked",
    })
}

fn ico(source: &mut Source<'_>) -> Result<Layout, Problem> {
    let header = source.bytes::<6>(0)?;
    let count = u64::from(le16(&header, 4));
    if &header[..4] != b"\0\0\x01\0" || count == 0 {
        return Err(invalid("invalid ICO directory"));
    }
    let directory_end = source.end(6, 16 * count)?;
    let mut length = directory_end;
    let mut dimensions = (0, 0);
    for index in 0..count {
        source.budget.charge_entry()?;
        let entry = source.bytes::<16>(6 + 16 * index)?;
        let start = u64::from(le32(&entry, 12));
        let size = u64::from(le32(&entry, 8));
        let end = source.end(start, size)?;
        if start < directory_end || !valid_icon_entry(&entry) || size < 12 {
            return Err(invalid("invalid ICO image range"));
        }
        let width = icon_dimension(entry[0]);
        let height = icon_dimension(entry[1]);
        let prefix = source.bytes::<8>(start)?;
        if &prefix == PNG {
            if size < 33 {
                return Err(invalid("truncated ICO PNG entry"));
            }
            let header = source.bytes::<16>(start + 8)?;
            if &header[..8] != b"\0\0\0\x0dIHDR"
                || be32(&header, 8) != width
                || be32(&header, 12) != height
            {
                return Err(invalid("ICO entry disagrees with PNG dimensions"));
            }
        } else {
            let dib = dib(source, start, end)?;
            if dib.width != width || dib.height != height * 2 || dib.data_start() >= size {
                return Err(invalid("ICO entry disagrees with DIB dimensions or bounds"));
            }
        }
        if (width * height) > (dimensions.0 * dimensions.1) {
            dimensions = (width, height);
        }
        length = length.max(end);
    }
    Ok(Layout {
        length,
        dimensions: Some(dimensions),
        evidence: "ICO directory, embedded image headers and entry ranges checked",
    })
}

fn valid_icon_entry(entry: &[u8]) -> bool {
    entry[3] == 0
        && le16(entry, 4) <= 1
        && matches!(le16(entry, 6), 0 | 1 | 2 | 4 | 8 | 16 | 24 | 32)
}

fn icon_dimension(value: u8) -> u32 {
    if value == 0 { 256 } else { u32::from(value) }
}

fn be32(bytes: &[u8], offset: usize) -> u32 {
    u32::from_be_bytes(bytes[offset..offset + 4].try_into().unwrap())
}

fn le24(bytes: &[u8], offset: usize) -> u32 {
    u32::from_le_bytes([bytes[offset], bytes[offset + 1], bytes[offset + 2], 0])
}
