use std::io::Read;

use flate2::bufread::ZlibDecoder;

use super::Source;
use crate::{Problem, invalid};

pub(crate) const MAGIC: &[u8] = b"xar!";
const TOC_LIMIT: u64 = 8 * 1024 * 1024;

pub(super) fn probe(source: &mut Source<'_>) -> Result<u64, Problem> {
    let header = source.read::<28>(0)?;
    let header_size = u64::from(u16::from_be_bytes([header[4], header[5]]));
    if &header[..4] != MAGIC || header[6..8] != [0, 1] || header_size < 28 {
        return Err(invalid("invalid XAR header or version"));
    }
    let packed = u64::from_be_bytes(header[8..16].try_into().unwrap());
    let decoded = u64::from_be_bytes(header[16..24].try_into().unwrap());
    let digest_size = match u32::from_be_bytes(header[24..].try_into().unwrap()) {
        0 => 0,
        1 => 20,
        2 => 16,
        3 => 32,
        4 => 64,
        _ => return Err(Problem::Unsupported("XAR TOC checksum algorithm".into())),
    };
    let heap_start = source.end(header_size, packed)?;
    if packed == 0 || decoded == 0 {
        return Err(invalid("empty XAR table of contents"));
    }
    if packed > TOC_LIMIT || decoded > TOC_LIMIT {
        return Err(Problem::Limited("XAR table of contents size"));
    }
    if source.budget.output_left < decoded {
        return Err(Problem::Limited("decompressed byte budget"));
    }
    let mut bytes = vec![0; packed as usize];
    source.fill(header_size, &mut bytes)?;
    let mut decoder = ZlibDecoder::new(bytes.as_slice());
    let mut xml = Vec::with_capacity(decoded as usize);
    let decoded_toc = decoder.by_ref().take(decoded + 1).read_to_end(&mut xml);
    source.budget.output_left = source.budget.output_left.saturating_sub(xml.len() as u64);
    decoded_toc.map_err(|error| invalid(format!("invalid XAR TOC compression: {error}")))?;
    source.budget.check_time()?;
    if xml.len() as u64 != decoded || decoder.total_in() != packed {
        return Err(invalid("XAR TOC sizes do not match compressed data"));
    }
    let xml = std::str::from_utf8(&xml).map_err(|_| invalid("XAR TOC is not UTF-8"))?;
    let document = roxmltree::Document::parse_with_options(
        xml,
        roxmltree::ParsingOptions {
            nodes_limit: 131_072,
            ..roxmltree::ParsingOptions::default()
        },
    )
    .map_err(|error| invalid(format!("invalid XAR table of contents: {error}")))?;
    let root = document.root_element();
    let toc = child(root, "toc")
        .filter(|_| root.has_tag_name("xar"))
        .ok_or_else(|| invalid("missing XAR TOC element"))?;
    let mut heap_length = digest_size;
    for element in toc.descendants().filter(roxmltree::Node::is_element) {
        source.budget.check_time()?;
        let extent = match element.tag_name().name() {
            "data" | "ea" => "length",
            "checksum" | "signature" | "x-signature" => "size",
            _ => continue,
        };
        let offset = number(element, "offset")?;
        let size = number(element, extent)?;
        let end = offset
            .checked_add(size)
            .ok_or_else(|| invalid("XAR extent overflow"))?;
        heap_length = heap_length.max(end);
    }
    source.end(heap_start, heap_length)
}

fn child<'a, 'input>(
    node: roxmltree::Node<'a, 'input>,
    name: &str,
) -> Option<roxmltree::Node<'a, 'input>> {
    node.children().find(|child| child.has_tag_name(name))
}

fn number(node: roxmltree::Node<'_, '_>, name: &str) -> Result<u64, Problem> {
    child(node, name)
        .and_then(|value| value.text())
        .and_then(|value| value.trim().parse().ok())
        .ok_or_else(|| invalid("missing or invalid XAR heap extent field"))
}
