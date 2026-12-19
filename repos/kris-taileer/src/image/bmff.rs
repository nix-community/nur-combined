use super::{Kind, Layout, Source, be32};
use crate::{Problem, invalid};

pub(super) fn probe(source: &mut Source<'_>) -> Result<Option<(Kind, Layout)>, Problem> {
    let header = match read_box(source, 0, source.len) {
        Ok(header) if header.kind == *b"ftyp" => header,
        Ok(_) | Err(Problem::Invalid(_)) => return Ok(None),
        Err(error) => return Err(error),
    };
    let size = header.end - header.data;
    if size < 8 || !size.is_multiple_of(4) {
        return Ok(None);
    }
    if size > 4096 {
        return Err(Problem::Limited("image file type box length"));
    }
    let mut brands = vec![0; size as usize];
    source.read(header.data, &mut brands)?;
    let mut kind = None;
    let mut sequence = false;
    for (index, brand) in brands.as_chunks::<4>().0.iter().enumerate() {
        if index == 1 {
            continue;
        }
        match brand {
            b"avif" | b"avis" => kind = Some(Kind::Avif),
            b"heic" | b"heix" | b"hevc" | b"hevx" | b"heim" | b"heis" | b"hevm" | b"hevs"
            | b"mif1" | b"msf1"
                if kind.is_none() =>
            {
                kind = Some(Kind::Heif)
            }
            _ => (),
        }
        sequence |= matches!(
            brand,
            b"avis" | b"msf1" | b"hevc" | b"hevx" | b"hevm" | b"hevs"
        );
    }
    let Some(kind) = kind else { return Ok(None) };

    let mut pos = header.end;
    let mut metadata = None;
    let mut media = Vec::new();
    let mut movie = false;
    while source.len - pos >= 8 {
        let peek = source.bytes::<8>(pos)?;
        match &peek[4..] {
            b"meta" | b"mdat" | b"moov" | b"uuid" | b"free" | b"skip" | b"wide" | b"pdin"
            | b"etyp" | b"meco" | b"sidx" | b"moof" | b"mfra" | b"styp" => (),
            _ => break,
        }
        let next = read_box(source, pos, source.len)?;
        pos = next.end;
        match &next.kind {
            b"meta" if metadata.is_none() => metadata = Some(read_meta(source, next)?),
            b"meta" => return Err(invalid("multiple image metadata boxes")),
            b"mdat" if next.end > next.data => {
                source.budget.charge_entry()?;
                media.push(next.data..next.end);
            }
            b"moov" => movie |= has_track(source, next)?,
            _ => (),
        }
    }
    let dimensions = metadata.as_ref().and_then(|meta| meta.dimensions);
    let valid_item = if let Some(meta) = metadata {
        for extent in &meta.extents {
            let valid = if extent.inline {
                meta.inline_data.is_some_and(|size| extent.end <= size)
            } else {
                let index = media.partition_point(|range| range.start <= extent.start);
                index > 0 && extent.end <= media[index - 1].end
            };
            if !valid {
                return Err(invalid("ISO BMFF item extent outside image data"));
            }
        }
        meta.pict && meta.primary.is_some() && meta.items && !meta.extents.is_empty()
    } else {
        false
    };
    if !(valid_item || sequence && movie && !media.is_empty()) {
        return Err(invalid(
            "image boxes or image data missing from ISO BMFF container",
        ));
    }
    Ok(Some((
        kind,
        Layout {
            length: pos,
            dimensions,
            evidence: "ISO BMFF image brands, box sizes and item data ranges or track layout checked",
        },
    )))
}

#[derive(Clone, Copy)]
struct BoxHeader {
    kind: [u8; 4],
    data: u64,
    end: u64,
}

fn read_box(source: &mut Source<'_>, pos: u64, limit: u64) -> Result<BoxHeader, Problem> {
    if limit - pos < 8 {
        return Err(invalid("truncated ISO BMFF box header"));
    }
    let header = source.bytes::<8>(pos)?;
    let kind = header[4..8].try_into().unwrap();
    let mut data = pos + 8;
    let size = match be32(&header, 0) {
        0 => {
            return Err(Problem::Unsupported(
                "ISO BMFF box extends to end of file without explicit size".into(),
            ));
        }
        1 if limit - pos >= 16 => {
            let size = u64::from_be_bytes(source.bytes::<8>(data)?);
            data += 8;
            size
        }
        1 => return Err(invalid("truncated extended ISO BMFF box header")),
        size => u64::from(size),
    };
    if kind == *b"uuid" {
        data = data
            .checked_add(16)
            .ok_or_else(|| invalid("invalid ISO BMFF UUID box header"))?;
    }
    if size < data - pos || size > limit - pos {
        return Err(invalid("ISO BMFF box extends beyond its container"));
    }
    Ok(BoxHeader {
        kind,
        data,
        end: pos + size,
    })
}

#[derive(Default)]
struct Metadata {
    pict: bool,
    primary: Option<u32>,
    items: bool,
    inline_data: Option<u64>,
    extents: Vec<Extent>,
    dimensions: Option<(u32, u32)>,
}

fn read_meta(source: &mut Source<'_>, meta: BoxHeader) -> Result<Metadata, Problem> {
    if meta.end - meta.data < 4 || source.bytes::<4>(meta.data)? != [0; 4] {
        return Err(invalid("invalid ISO BMFF image metadata header"));
    }
    let mut pos = meta.data + 4;
    let mut result = Metadata::default();
    let mut properties = None;
    let mut locations_seen = false;
    while pos < meta.end {
        let child = read_box(source, pos, meta.end)?;
        let size = child.end - child.data;
        match &child.kind {
            b"hdlr" if size >= 24 => {
                let handler = source.bytes::<12>(child.data)?;
                result.pict |= &handler[8..12] == b"pict";
            }
            b"iloc" if !locations_seen => {
                locations_seen = true;
                result.extents = read_locations(source, child)?;
            }
            b"iinf" if size >= 6 => {
                let mut cursor = Fields::new(child);
                let version = cursor.read(source, 4)? >> 24;
                result.items |= cursor.read(source, if version == 0 { 2 } else { 4 })? > 0;
            }
            b"pitm" => {
                let mut cursor = Fields::new(child);
                let id = match cursor.read(source, 4)? {
                    0 => cursor.read(source, 2)?,
                    0x0100_0000 => cursor.read(source, 4)?,
                    _ => return Err(Problem::Unsupported("ISO BMFF primary item version".into())),
                };
                if id == 0 || result.primary.replace(id as u32).is_some() {
                    return Err(invalid("invalid or duplicate ISO BMFF primary item"));
                }
            }
            b"idat" if result.inline_data.is_none() => result.inline_data = Some(size),
            b"iprp" if properties.is_none() => properties = Some(child),
            b"iloc" | b"idat" | b"iprp" => return Err(invalid("duplicate ISO BMFF metadata box")),
            _ => (),
        }
        pos = child.end;
    }
    if let (Some(primary), Some(properties)) = (result.primary, properties) {
        result.dimensions = read_dimensions(source, properties, primary)?;
    }
    Ok(result)
}

struct Fields {
    pos: u64,
    end: u64,
}

impl Fields {
    fn new(header: BoxHeader) -> Self {
        Self {
            pos: header.data,
            end: header.end,
        }
    }

    fn read(&mut self, source: &mut Source<'_>, size: usize) -> Result<u64, Problem> {
        if size > 8 || size as u64 > self.end - self.pos {
            return Err(invalid("invalid ISO BMFF field size"));
        }
        if size == 0 {
            return Ok(0);
        }
        let mut bytes = [0; 8];
        source.read(self.pos, &mut bytes[8 - size..])?;
        self.pos += size as u64;
        Ok(u64::from_be_bytes(bytes))
    }
}

struct Extent {
    start: u64,
    end: u64,
    inline: bool,
}

fn read_locations(source: &mut Source<'_>, header: BoxHeader) -> Result<Vec<Extent>, Problem> {
    let mut cursor = Fields::new(header);
    let version = cursor.read(source, 4)?;
    if !matches!(version, 0 | 0x0100_0000 | 0x0200_0000) {
        return Err(Problem::Unsupported(
            "ISO BMFF item location version".into(),
        ));
    }
    let widths = cursor.read(source, 2)? as u16;
    let offset_size = usize::from(widths >> 12);
    let length_size = usize::from((widths >> 8) & 15);
    let base_size = usize::from((widths >> 4) & 15);
    let index_size = usize::from(widths & 15);
    if version == 0 && index_size != 0
        || [offset_size, length_size, base_size, index_size]
            .iter()
            .any(|&size| size > 8)
    {
        return Err(invalid("invalid ISO BMFF item location field widths"));
    }
    let id_size = if version == 0x0200_0000 { 4 } else { 2 };
    let item_count = cursor.read(source, id_size)?;
    let mut extents = Vec::new();
    for _ in 0..item_count {
        source.budget.charge_entry()?;
        cursor.read(source, id_size)?;
        let method = if version == 0 {
            0
        } else {
            cursor.read(source, 2)?
        };
        let reference = cursor.read(source, 2)?;
        if method > 1 || reference != 0 {
            return Err(Problem::Unsupported(
                "ISO BMFF item data with indirect or external references".into(),
            ));
        }
        let base = cursor.read(source, base_size)?;
        let count = cursor.read(source, 2)?;
        for _ in 0..count {
            source.budget.charge_entry()?;
            cursor.read(source, index_size)?;
            let offset = cursor.read(source, offset_size)?;
            let length = cursor.read(source, length_size)?;
            if length == 0 {
                return Err(Problem::Unsupported(
                    "ISO BMFF item extent without explicit length".into(),
                ));
            }
            let start = base
                .checked_add(offset)
                .ok_or_else(|| invalid("ISO BMFF item offset overflow"))?;
            let end = start
                .checked_add(length)
                .ok_or_else(|| invalid("ISO BMFF item length overflow"))?;
            extents.push(Extent {
                start,
                end,
                inline: method == 1,
            });
        }
    }
    if cursor.pos != cursor.end {
        return Err(invalid("unexpected bytes in ISO BMFF item locations"));
    }
    Ok(extents)
}

enum Property {
    Spatial(u32, u32),
    Crop(Option<(u32, u32)>),
    Rotate,
    Other,
}

fn read_dimensions(
    source: &mut Source<'_>,
    properties: BoxHeader,
    primary: u32,
) -> Result<Option<(u32, u32)>, Problem> {
    let mut pos = properties.data;
    let mut catalog = Vec::new();
    let mut associations = Vec::new();
    while pos < properties.end {
        let group = read_box(source, pos, properties.end)?;
        match &group.kind {
            b"ipco" => {
                let mut next = group.data;
                while next < group.end {
                    source.budget.charge_entry()?;
                    let item = read_box(source, next, group.end)?;
                    catalog.push(read_property(source, item)?);
                    next = item.end;
                }
            }
            b"ipma" => read_associations(source, group, primary, &mut associations)?,
            _ => (),
        }
        pos = group.end;
    }
    let mut dimensions = None;
    for index in associations {
        match catalog
            .get(index as usize - 1)
            .ok_or_else(|| invalid("ISO BMFF association refers to a missing property"))?
        {
            Property::Spatial(width, height) => dimensions = Some((*width, *height)),
            Property::Crop(Some(size)) => dimensions = Some(*size),
            Property::Crop(None) => dimensions = None,
            Property::Rotate => dimensions = dimensions.map(|(width, height)| (height, width)),
            Property::Other => (),
        }
    }
    Ok(dimensions)
}

fn read_property(source: &mut Source<'_>, item: BoxHeader) -> Result<Property, Problem> {
    let size = item.end - item.data;
    match &item.kind {
        b"ispe" if size == 12 => {
            let data = source.bytes::<12>(item.data)?;
            let (width, height) = (be32(&data, 4), be32(&data, 8));
            if data[..4] != [0; 4] || width == 0 || height == 0 {
                return Err(invalid("invalid ISO BMFF image spatial dimensions"));
            }
            Ok(Property::Spatial(width, height))
        }
        b"clap" if size == 32 => {
            let data = source.bytes::<32>(item.data)?;
            let width = (be32(&data, 0), be32(&data, 4));
            let height = (be32(&data, 8), be32(&data, 12));
            if width.0 == 0 || width.1 == 0 || height.0 == 0 || height.1 == 0 {
                return Err(invalid("invalid ISO BMFF clean aperture dimensions"));
            }
            let dimensions = (width.0.is_multiple_of(width.1) && height.0.is_multiple_of(height.1))
                .then_some((width.0 / width.1, height.0 / height.1));
            Ok(Property::Crop(dimensions))
        }
        b"irot" if size == 1 => match source.bytes::<1>(item.data)?[0] {
            0 | 2 => Ok(Property::Other),
            1 | 3 => Ok(Property::Rotate),
            _ => Err(invalid("invalid ISO BMFF rotation property")),
        },
        b"ispe" | b"clap" | b"irot" => Err(invalid("invalid ISO BMFF image property length")),
        _ => Ok(Property::Other),
    }
}

fn read_associations(
    source: &mut Source<'_>,
    header: BoxHeader,
    primary: u32,
    result: &mut Vec<u64>,
) -> Result<(), Problem> {
    let mut cursor = Fields::new(header);
    let flags = cursor.read(source, 4)?;
    let id_size = match flags >> 24 {
        0 => 2,
        1 => 4,
        _ => {
            return Err(Problem::Unsupported(
                "ISO BMFF property association version".into(),
            ));
        }
    };
    let (index_size, index_mask) = if flags & 1 == 0 {
        (1, 0x7f)
    } else {
        (2, 0x7fff)
    };
    let count = cursor.read(source, 4)?;
    for _ in 0..count {
        source.budget.charge_entry()?;
        let id = cursor.read(source, id_size)?;
        let associated = cursor.read(source, 1)?;
        for _ in 0..associated {
            source.budget.charge_entry()?;
            let index = cursor.read(source, index_size)? & index_mask;
            if id == u64::from(primary) && index != 0 {
                result.push(index);
            }
        }
    }
    Ok(())
}

fn has_track(source: &mut Source<'_>, movie: BoxHeader) -> Result<bool, Problem> {
    let mut pos = movie.data;
    let mut track = false;
    while pos < movie.end {
        let child = read_box(source, pos, movie.end)?;
        track |= child.kind == *b"trak" && child.end > child.data;
        pos = child.end;
    }
    Ok(track)
}
