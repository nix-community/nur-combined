use std::io::Cursor;

use crate::{Budget, Problem, StegoInfo, archive, image, invalid, le16, le32, scan, zip};

const PIXEL_CAP: usize = 4_000_000;
const SAMPLE_CAP: usize = 16 * 1024 * 1024;
const HEADER_SEARCH: usize = 64;

pub(crate) enum Carrier {
    Pixels(Pixels),
    Coefficients { data: Vec<u8>, ends: Vec<usize> },
}

pub(crate) struct Pixels {
    data: Vec<u8>,
    width: usize,
    height: usize,
    channels: &'static str,
    method: &'static str,
}

impl Pixels {
    fn values<'a>(&'a self, indices: &'a [usize], columns: bool) -> impl Iterator<Item = u8> + 'a {
        (0..self.width * self.height).flat_map(move |index| {
            let pixel = if columns {
                index % self.height * self.width + index / self.height
            } else {
                index
            };
            indices
                .iter()
                .map(move |&channel| self.data[pixel * self.channels.len() + channel])
        })
    }
}

pub(crate) fn read(kind: image::Kind, bytes: &[u8]) -> Result<Option<Carrier>, Problem> {
    match kind {
        image::Kind::Png => Ok(Some(Carrier::Pixels(png_pixels(bytes)?))),
        image::Kind::Bmp => Ok(Some(Carrier::Pixels(bmp_pixels(bytes)?))),
        image::Kind::Jpeg => Ok(Some(jpeg_coefficients(bytes)?)),
        _ => Ok(None),
    }
}

fn png_pixels(bytes: &[u8]) -> Result<Pixels, Problem> {
    let mut decoder =
        png::Decoder::new_with_limits(Cursor::new(bytes), png::Limits { bytes: SAMPLE_CAP });
    decoder.set_ignore_text_chunk(true);
    decoder.set_ignore_iccp_chunk(true);
    if bytes.get(25) != Some(&3) {
        decoder.set_transformations(png::Transformations::EXPAND);
    }
    let mut reader = decoder.read_info().map_err(png_error)?;
    let header = reader.info();
    let width = header.width as usize;
    let height = header.height as usize;
    check_dimensions(width, height)?;
    let size = reader
        .output_buffer_size()
        .filter(|&size| size <= SAMPLE_CAP)
        .ok_or(Problem::Limited("PNG steganography sample size"))?;
    let mut buffer = vec![0; size];
    let frame = reader.next_frame(&mut buffer).map_err(png_error)?;
    if (width, height) != (frame.width as usize, frame.height as usize) {
        return Err(Problem::Unsupported(
            "PNG first frame differs from canvas size".into(),
        ));
    }
    buffer.truncate(frame.buffer_size());
    if frame.bit_depth == png::BitDepth::Sixteen {
        let count = buffer.len() / 2;
        for index in 0..count {
            buffer[index] = buffer[2 * index + 1];
        }
        buffer.truncate(count);
    }
    let channels = match frame.color_type {
        png::ColorType::Grayscale => "Y",
        png::ColorType::GrayscaleAlpha => "YA",
        png::ColorType::Rgb => "RGB",
        png::ColorType::Rgba => "RGBA",
        png::ColorType::Indexed => "I",
    };
    if frame.color_type == png::ColorType::Indexed && frame.bit_depth != png::BitDepth::Eight {
        let mut samples = Vec::with_capacity(width * height);
        for row in buffer.chunks_exact(frame.line_size) {
            unpack_row(row, width, frame.bit_depth as usize, &mut samples);
        }
        buffer = samples;
    }
    Ok(Pixels {
        data: buffer,
        width,
        height,
        channels,
        method: "png-pixel-lsb",
    })
}

fn png_error(error: png::DecodingError) -> Problem {
    match error {
        png::DecodingError::LimitsExceeded => Problem::Limited("PNG steganography memory budget"),
        _ => invalid(error.to_string()),
    }
}

fn bmp_pixels(bytes: &[u8]) -> Result<Pixels, Problem> {
    if bytes.len() < 26 {
        return Err(invalid("truncated BMP header"));
    }
    let data = le32(bytes, 10) as usize;
    let dib = le32(bytes, 14);
    let (width, height, depth, bottom_up) = if dib == 12 {
        (
            usize::from(le16(bytes, 18)),
            usize::from(le16(bytes, 20)),
            le16(bytes, 24),
            true,
        )
    } else {
        if bytes.len() < 54 || le32(bytes, 30) != 0 {
            return Err(Problem::Unsupported(
                "compressed or bitfield BMP steganography".into(),
            ));
        }
        let height = le32(bytes, 22) as i32;
        (
            le32(bytes, 18) as usize,
            height.unsigned_abs() as usize,
            le16(bytes, 28),
            height > 0,
        )
    };
    check_dimensions(width, height)?;
    let channels = match depth {
        1 | 2 | 4 | 8 => "I",
        24 => "RGB",
        32 => "RGBA",
        _ => return Err(Problem::Unsupported("BMP steganography pixel depth".into())),
    };
    let stride = (width * usize::from(depth)).div_ceil(32) * 4;
    let pixels = bytes
        .get(data..)
        .filter(|buffer| buffer.len() >= stride * height)
        .ok_or_else(|| invalid("truncated BMP pixel array"))?;
    let mut raster = Vec::with_capacity(width * height * channels.len());
    for y in 0..height {
        let row = if bottom_up { height - 1 - y } else { y };
        let bytes = &pixels[row * stride..(row + 1) * stride];
        match depth {
            8 => raster.extend_from_slice(&bytes[..width]),
            24 | 32 => {
                let n = channels.len();
                for pixel in bytes[..width * n].chunks_exact(n) {
                    raster.extend([pixel[2], pixel[1], pixel[0]]);
                    if n == 4 {
                        raster.push(pixel[3]);
                    }
                }
            }
            _ => {
                unpack_row(bytes, width, usize::from(depth), &mut raster);
            }
        }
    }
    Ok(Pixels {
        data: raster,
        width,
        height,
        channels,
        method: "bmp-pixel-lsb",
    })
}

fn unpack_row(bytes: &[u8], width: usize, depth: usize, samples: &mut Vec<u8>) {
    let mask = (1 << depth) - 1;
    for x in 0..width {
        let bit = x * depth;
        samples.push((bytes[bit / 8] >> (8 - depth - bit % 8)) & mask);
    }
}

fn check_dimensions(width: usize, height: usize) -> Result<(), Problem> {
    if width == 0
        || height == 0
        || width
            .checked_mul(height)
            .is_none_or(|size| size > PIXEL_CAP)
    {
        return Err(Problem::Limited("steganography pixel count"));
    }
    Ok(())
}

unsafe extern "C" {
    fn unpaxer_jpeg_coefficients(
        source: *const u8,
        length: usize,
        output: *mut u8,
        capacity: usize,
        ends: *mut usize,
        components: *mut usize,
    ) -> i32;
}

fn jpeg_coefficients(bytes: &[u8]) -> Result<Carrier, Problem> {
    let mut coefficients = vec![0; SAMPLE_CAP];
    let mut ends = [0; 4];
    let mut components = 0;
    let status = unsafe {
        unpaxer_jpeg_coefficients(
            bytes.as_ptr(),
            bytes.len(),
            coefficients.as_mut_ptr(),
            coefficients.len(),
            ends.as_mut_ptr(),
            &mut components,
        )
    };
    match status {
        0 if (1..=4).contains(&components) && ends[components - 1] <= coefficients.len() => {
            coefficients.truncate(ends[components - 1]);
            Ok(Carrier::Coefficients {
                data: coefficients,
                ends: ends[..components].to_vec(),
            })
        }
        2 => Err(Problem::Limited("JPEG coefficient sample count")),
        _ => Err(invalid("JPEG coefficient decoder rejected input")),
    }
}

pub(crate) struct View<'a> {
    pub info: StegoInfo,
    pub bytes: &'a [u8],
    pub text: Option<(usize, String)>,
}

pub(crate) fn views(
    carrier: &Carrier,
    visit: impl FnMut(View<'_>) -> Result<(), Problem>,
) -> Result<(), Problem> {
    let mut projections = Projections {
        visit,
        packed: Vec::new(),
        aligned: Vec::new(),
    };
    match carrier {
        Carrier::Pixels(raster) => {
            let mut subsets: Vec<_> = raster
                .channels
                .char_indices()
                .map(|(index, _)| &raster.channels[index..index + 1])
                .collect();
            for group in ["RGB", "BGR", "RGBA", "YA"] {
                if group
                    .bytes()
                    .all(|channel| raster.channels.as_bytes().contains(&channel))
                {
                    subsets.push(group);
                }
            }
            for channels in subsets {
                let indices: Vec<_> = channels
                    .bytes()
                    .map(|channel| {
                        raster
                            .channels
                            .bytes()
                            .position(|value| value == channel)
                            .unwrap()
                    })
                    .collect();
                for column_major in [false, true] {
                    let order = if column_major { "columns" } else { "rows" };
                    projections.planes(raster.method, channels, order, |info, limit, dest| {
                        let values = raster.values(&indices, column_major);
                        pack(values, info, limit, dest)
                    })?;
                }
            }
        }
        Carrier::Coefficients { data, ends } => {
            if ends.len() > 1 {
                projections.coefficients(data, "all")?;
            }
            let mut start = 0;
            for (&end, name) in
                ends.iter()
                    .zip(["component-1", "component-2", "component-3", "component-4"])
            {
                projections.coefficients(&data[start..end], name)?;
                start = end;
            }
        }
    }
    Ok(())
}

struct Projections<F> {
    visit: F,
    packed: Vec<u8>,
    aligned: Vec<u8>,
}

impl<F: FnMut(View<'_>) -> Result<(), Problem>> Projections<F> {
    fn project(
        &mut self,
        mut info: StegoInfo,
        mut generate: impl FnMut(usize, &mut Vec<u8>) -> usize,
    ) -> Result<(), Problem> {
        let bits = generate(usize::MAX, &mut self.packed);
        for shift in 0..8 {
            info.skip_bits = shift;
            let bytes = if shift == 0 {
                &self.packed
            } else {
                align(&self.packed, shift, info.lsb_first, &mut self.aligned);
                &self.aligned
            };
            let bytes = &bytes[..bits.saturating_sub(usize::from(shift)) / 8];
            (self.visit)(View {
                info,
                bytes,
                text: text_hint(bytes),
            })?;
        }
        Ok(())
    }

    fn planes(
        &mut self,
        method: &'static str,
        channels: &'static str,
        order: &'static str,
        mut generate: impl FnMut(StegoInfo, usize, &mut Vec<u8>) -> usize,
    ) -> Result<(), Problem> {
        for (plane, bits) in [(0, 1), (1, 1), (0, 2)] {
            for lsb in [false, true] {
                let info = StegoInfo::new(method, channels, order, plane, bits, lsb);
                self.project(info, |limit, dest| generate(info, limit, dest))?;
            }
        }
        Ok(())
    }

    fn coefficients(&mut self, samples: &[u8], channels: &'static str) -> Result<(), Problem> {
        let order = "component-block-zigzag";
        self.planes(
            "jpeg-nonzero-ac-lsb",
            channels,
            order,
            |info, limit, dest| pack(samples.iter().copied(), info, limit, dest),
        )?;
        if samples.len() >= 128 {
            for lsb in [false, true] {
                let info =
                    StegoInfo::new("jpeg-ac-magnitude-at-least-two", channels, order, 0, 1, lsb);
                self.project(info, |limit, dest| {
                    let values = samples.iter().copied().filter(|sample| sample & 0x40 != 0);
                    pack(values, info, limit, dest)
                })?;
                let info =
                    StegoInfo::new("jpeg-nonzero-ac-signed-parity", channels, order, 0, 1, lsb);
                self.project(info, |limit, dest| {
                    let values = samples.iter().map(|sample| (sample & 1) ^ (sample >> 7));
                    pack(values, info, limit, dest)
                })?;
            }
        }
        Ok(())
    }
}

pub(crate) fn align(bytes: &[u8], shift: u8, lsb: bool, output: &mut Vec<u8>) {
    output.clear();
    output.extend(bytes.windows(2).map(|pair| {
        if lsb {
            pair[0] >> shift | pair[1] << (8 - shift)
        } else {
            pair[0] << shift | pair[1] >> (8 - shift)
        }
    }));
}

fn pack(
    values: impl Iterator<Item = u8>,
    info: StegoInfo,
    limit: usize,
    output: &mut Vec<u8>,
) -> usize {
    output.clear();
    let bits = info.bits_per_sample;
    let mut byte = 0;
    let mut used = 0;
    let mask = (1 << bits) - 1;
    for value in values.take(limit.saturating_mul(8 / usize::from(bits))) {
        let value = (value >> info.bit_plane) & mask;
        byte = if info.lsb_first {
            byte | (value << used)
        } else {
            (byte << bits) | value
        };
        used += bits;
        if used == 8 {
            output.push(byte);
            byte = 0;
            used = 0;
        }
    }
    let bit_count = output.len() * 8 + usize::from(used);
    if used != 0 {
        output.push(if info.lsb_first {
            byte
        } else {
            byte << (8 - used)
        });
    }
    bit_count
}

#[derive(Clone, Copy)]
pub(crate) enum Payload {
    Image(image::Kind),
    Zip,
    Archive { seven: bool },
    Gzip,
    Zlib,
}

impl Payload {
    pub(crate) fn name(self) -> &'static str {
        match self {
            Self::Image(kind) => kind.name(),
            Self::Zip => "zip",
            Self::Archive { seven: true } => "7z",
            Self::Archive { seven: false } => "rar",
            Self::Gzip => "gzip",
            Self::Zlib => "zlib",
        }
    }
}

pub(crate) fn signatures(bytes: &[u8]) -> Vec<(usize, Payload)> {
    stream_signatures(bytes, HEADER_SEARCH).collect()
}

pub(crate) fn stream_signatures(
    bytes: &[u8],
    start_limit: usize,
) -> impl Iterator<Item = (usize, Payload)> + '_ {
    const MARKERS: &[(&[u8], Payload)] = &[
        (zip::LOCAL, Payload::Zip),
        (archive::SEVEN, Payload::Archive { seven: true }),
        (archive::RAR, Payload::Archive { seven: false }),
        (scan::GZIP, Payload::Gzip),
    ];
    let prefix = move |length: usize| &bytes[..bytes.len().min(start_limit.saturating_add(length))];
    let zlib = bytes
        .get(..4)
        .filter(|head| {
            start_limit != 0 && crate::zlib_prefix((*head).try_into().unwrap()) && head[1] & 32 == 0
        })
        .map(|_| (0, Payload::Zlib));
    zlib.into_iter()
        .chain(MARKERS.iter().flat_map(move |&(magic, kind)| {
            memchr::memmem::find_iter(prefix(magic.len()), magic)
                .take_while(move |&offset| offset < start_limit)
                .map(move |offset| (offset, kind))
        }))
        .chain(
            image::SIGNATURES
                .iter()
                .filter(|signature| !signature.kind.damaged())
                .flat_map(move |signature| {
                    memchr::memmem::find_iter(
                        prefix(signature.before + signature.bytes.len()),
                        signature.bytes,
                    )
                    .filter_map(move |marker| {
                        let offset = marker.checked_sub(signature.before)?;
                        let end = offset + signature.before + signature.lookahead;
                        (offset < start_limit
                            && bytes
                                .get(offset..end)
                                .is_some_and(|head| signature.plausible(head)))
                        .then_some((offset, Payload::Image(signature.kind)))
                    })
                }),
        )
}

pub(crate) fn charge_view(budget: &mut Budget, view: &[u8]) -> Result<(), Problem> {
    budget.check_time()?;
    budget.scan_left = budget
        .scan_left
        .checked_sub(view.len() as u64)
        .ok_or(Problem::Limited("steganography scan byte budget"))?;
    Ok(())
}

/// Rank readable prefixes for the report. A high score alone never creates a file.
pub(crate) fn text_hint(view: &[u8]) -> Option<(usize, String)> {
    let prefix = &view[..view.len().min(100)];
    let valid = match std::str::from_utf8(prefix) {
        Ok(s) => s,
        Err(e) => std::str::from_utf8(&prefix[..e.valid_up_to()]).ok()?,
    };
    let text = valid
        .split(|c: char| c.is_control() && !matches!(c, '\n' | '\r' | '\t'))
        .next()?
        .trim();
    if text.len() < 16 || text.contains(['{', '}']) {
        return None;
    }
    let count = text.chars().count();
    let letters = text.chars().filter(|c| c.is_alphabetic()).count();
    let words = text
        .split_whitespace()
        .filter(|word| word.chars().any(char::is_alphabetic))
        .count();
    if count < 16 || letters * 100 < count * 65 || (words < 3 && text.is_ascii()) {
        return None;
    }
    let mut freq = std::collections::HashMap::new();
    for c in text.chars() {
        *freq.entry(c).or_insert(0usize) += 1;
    }
    if freq.len() < 8 || freq.values().any(|&n| n * 3 > count) {
        return None;
    }
    let score = letters + freq.len() + words.min(12) * 2;
    Some((score, text.to_owned()))
}

/// Recognize a bounded printable label{value} token in derived text.
pub(crate) fn braced_token(view: &[u8]) -> Option<std::ops::Range<usize>> {
    for (open, _) in view.iter().enumerate().filter(|(_, byte)| **byte == b'{') {
        let start = view[..open]
            .iter()
            .rposition(|byte| !byte.is_ascii_alphanumeric() && !matches!(byte, b'_' | b'-'))
            .map_or(0, |index| index + 1);
        if !(2..=32).contains(&(open - start)) || !view[start].is_ascii_alphabetic() {
            continue;
        }
        let body = &view[open + 1..];
        if let Some(close) = body.iter().take(129).position(|byte| {
            !byte.is_ascii_graphic() && *byte != b' ' || matches!(byte, b'{' | b'}')
        }) && close >= 3
            && body[close] == b'}'
        {
            return Some(start..open + close + 2);
        }
    }
    None
}

#[derive(Debug, serde::Deserialize)]
#[serde(deny_unknown_fields)]
pub struct LsbRecipe {
    pub method: Option<String>,
    pub channels: String,
    pub order: String,
    pub bit_plane: u8,
    #[serde(default = "one")]
    pub bits_per_sample: u8,
    #[serde(default)]
    pub lsb_first: bool,
    #[serde(default)]
    pub skip_bits: u8,
    #[serde(default)]
    pub derived_offset: usize,
    pub derived_length: Option<usize>,
    #[serde(default)]
    pub save_plane: bool,
}

fn one() -> u8 {
    1
}

impl LsbRecipe {
    pub fn validate(&self) -> std::io::Result<()> {
        if channel_group(&self.channels).is_none()
            || !matches!(self.order.as_str(), "rows" | "columns")
            || !matches!(self.bits_per_sample, 1 | 2 | 4)
            || self.bit_plane > 8 - self.bits_per_sample
            || self.skip_bits > 7
            || self.derived_length == Some(0)
            || self.derived_length.is_none() && self.derived_offset != 0
            || self.save_plane && (self.channels.len() != 1 || self.bits_per_sample != 1)
        {
            return Err(std::io::Error::new(
                std::io::ErrorKind::InvalidInput,
                "invalid LSB recipe",
            ));
        }
        Ok(())
    }
}

fn channel_group(channels: &str) -> Option<&'static str> {
    ["R", "G", "B", "A", "Y", "I", "RGB", "BGR", "RGBA", "YA"]
        .into_iter()
        .find(|&group| group == channels)
}

impl crate::Engine<'_> {
    pub(crate) fn apply_lsb_recipe(
        &mut self,
        input: &mut std::fs::File,
        size: u64,
        recipe: &LsbRecipe,
        binwalk: bool,
    ) -> std::io::Result<()> {
        use crate::{Finding, Span};
        if size > 32 * 1024 * 1024 {
            return Err(std::io::Error::new(
                std::io::ErrorKind::InvalidInput,
                "LSB recipe image exceeds 32 MiB",
            ));
        }
        let span = Span {
            offset: 0,
            length: size,
        };
        let response = (|| {
            if self.report.limits.max_depth == 0 {
                return Err(Problem::Limited("recursion depth budget"));
            }
            let bytes = archive::archive_bytes(input, span, &mut self.budget)?;
            let raster = match bytes.as_slice() {
                bytes if bytes.starts_with(b"\x89PNG\r\n\x1a\n") => png_pixels(bytes)?,
                bytes if bytes.starts_with(b"BM") => bmp_pixels(bytes)?,
                _ => return Err(invalid("LSB recipes require a PNG or BMP carrier")),
            };
            if recipe
                .method
                .as_deref()
                .is_some_and(|method| method != raster.method)
            {
                return Err(invalid("LSB recipe method does not match the carrier"));
            }
            let channels = channel_group(&recipe.channels).unwrap();
            let indices: Vec<_> = channels
                .bytes()
                .map(|channel| {
                    raster
                        .channels
                        .bytes()
                        .position(|c| c == channel)
                        .ok_or_else(|| invalid("selected channel is absent from the carrier"))
                })
                .collect::<Result<_, _>>()?;
            let order = if recipe.order == "columns" {
                "columns"
            } else {
                "rows"
            };
            let mut transform = StegoInfo::new(
                raster.method,
                channels,
                order,
                recipe.bit_plane,
                recipe.bits_per_sample,
                recipe.lsb_first,
            );
            transform.skip_bits = recipe.skip_bits;
            let sample_count = raster.width * raster.height * indices.len();
            self.budget.scan_left = self
                .budget
                .scan_left
                .checked_sub(sample_count as u64)
                .ok_or(Problem::Limited("LSB recipe sample budget"))?;
            self.budget.check_time()?;
            let mut stream = Vec::new();
            let bits = pack(
                raster.values(&indices, order == "columns"),
                transform,
                usize::MAX,
                &mut stream,
            );
            if transform.skip_bits != 0 {
                let mut aligned = Vec::new();
                align(
                    &stream,
                    transform.skip_bits,
                    transform.lsb_first,
                    &mut aligned,
                );
                stream = aligned;
            }
            stream.truncate(bits.saturating_sub(usize::from(transform.skip_bits)) / 8);
            if let Some(length) = recipe.derived_length {
                let slice = recipe
                    .derived_offset
                    .checked_add(length)
                    .and_then(|end| stream.get(recipe.derived_offset..end))
                    .ok_or_else(|| invalid("LSB recipe byte range exceeds the derived stream"))?;
                let extension = if std::str::from_utf8(slice).is_ok_and(|text| {
                    text.chars()
                        .all(|c| !c.is_control() || matches!(c, '\t' | '\r' | '\n'))
                }) {
                    "txt"
                } else {
                    "bin"
                };
                transform.derived_offset = Some(recipe.derived_offset);
                transform.derived_length = Some(length);
                let mut finding = Finding::new(0, "lsb-recipe", 0);
                finding.span = Some(span);
                finding.stego = Some(transform);
                finding.output = Some(self.emit_bytes(0, slice, extension)?);
                self.report.findings.push(finding);
            } else {
                self.carve_lsb_stream(
                    0,
                    span,
                    &stream,
                    transform,
                    &mut std::collections::HashSet::new(),
                )?;
            }
            if recipe.save_plane {
                let samples: Vec<_> = raster
                    .values(&indices, false)
                    .map(|value| 255 * ((value >> recipe.bit_plane) & 1))
                    .collect();
                let mut plane = Vec::new();
                let mut encoder =
                    png::Encoder::new(&mut plane, raster.width as u32, raster.height as u32);
                encoder.set_color(png::ColorType::Grayscale);
                encoder.set_depth(png::BitDepth::Eight);
                encoder
                    .write_header()
                    .and_then(|mut writer| writer.write_image_data(&samples))
                    .map_err(|error| invalid(error.to_string()))?;
                let mut finding = Finding::new(0, "lsb-plane", 0);
                finding.span = Some(span);
                finding.stego = Some(StegoInfo::new(
                    raster.method,
                    channels,
                    "rows",
                    recipe.bit_plane,
                    1,
                    false,
                ));
                finding.output = Some(self.emit_bytes(0, &plane, "png")?);
                self.report.findings.push(finding);
            }
            if binwalk {
                self.inspect_binwalk(&stream, Some((span, transform)))?;
            }
            Ok(())
        })();
        if let Err(error) = response {
            let mut finding = Finding::new(0, "lsb-recipe", 0);
            finding.span = Some(span);
            finding.failed(error)?;
            self.report.findings.push(finding);
        }
        Ok(())
    }
}
