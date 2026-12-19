use std::fs;
use std::io::Write;
use std::path::Path;

use flate2::{Compression, write::GzEncoder};
use tempfile::TempDir;
use unpaxer::{Finding, Limits, Options, Report, Span, Status, run_with_options};

const DEMO: [u8; 40] = [
    0x57, 0x52, 0x50, 0x31, 0x02, 0x1b, 0x00, 0x00, 0x00, 0xb1, 0xc9, 0xfd, 0xdd, 0x39, 0x7c, 0x9c,
    0x04, 0x71, 0x5e, 0x3c, 0x04, 0x39, 0x6c, 0x45, 0x8d, 0x05, 0x2c, 0xe5, 0xc5, 0x39, 0x74, 0xcf,
    0x80, 0x2b, 0xac, 0x07, 0x48, 0x09, 0x6c, 0x07,
];

#[test]
fn matches_the_c_demo_payload_fields_and_operation_sizes() {
    let (work, report) = analyze(&DEMO, Limits::default());
    let found = wrp(&report, 0);
    let meta = found.wrp.as_ref().unwrap();
    assert_eq!(found.status, Status::Complete);
    assert_eq!(
        (
            meta.version,
            meta.flags,
            meta.kind,
            meta.count,
            meta.counter
        ),
        (5, 0x13, 9, 24, 0xabcde)
    );
    assert_eq!(meta.frames, 4);
    assert_eq!(
        meta.layers
            .iter()
            .map(|layer| layer.output_bytes)
            .collect::<Vec<_>>(),
        [27, 22, 22, 22, 30, 24, 24]
    );
    let expected = (0u16..24)
        .map(|i| {
            (if i < 8 {
                64 + i
            } else if i < 16 {
                71
            } else {
                i * i
            }) as u8
        })
        .collect::<Vec<_>>();
    assert_eq!(artifact(&work, &report, found.output.unwrap()), expected);
}

#[test]
fn decodes_decimal_and_hexadecimal_dump_rows_and_rejects_gaps() {
    for hex in [false, true] {
        let mut text = String::from("dump output\r\n");
        for (index, row) in DEMO.chunks(16).enumerate() {
            let offset = index * 16;
            if hex {
                text.push_str(&format!("{offset:08x}: "));
                for word in row.chunks(2) {
                    for byte in word {
                        text.push_str(&format!("{byte:02x}"));
                    }
                    text.push(' ');
                }
                text.push_str(" ASCII preview");
            } else {
                text.push_str(&format!("  {offset:04}: "));
                for byte in row {
                    text.push_str(&format!("{byte:02X} "));
                }
            }
            text.push_str("\r\n");
        }
        text.push_str("finished\r\n");
        let (work, report) = analyze(text.as_bytes(), Limits::default());
        let dump = report
            .findings
            .iter()
            .find(|f| f.format == "hexdump")
            .unwrap();
        assert_eq!(dump.status, Status::Complete);
        let blob = dump.output.unwrap();
        assert_eq!(artifact(&work, &report, blob), DEMO);
        assert_eq!(wrp(&report, blob).status, Status::Complete);
    }

    let (_, report) = analyze(
        b"0000: ab cd\n0002: ab cd\n0005: ab cd\n",
        Limits::default(),
    );
    let dump = report
        .findings
        .iter()
        .find(|f| f.format == "hexdump")
        .unwrap();
    assert_eq!(dump.status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn deduplicates_many_identical_payloads_without_using_extra_file_slots() {
    let blob = DEMO.repeat(50);
    let (_, report) = analyze(
        &blob,
        Limits {
            max_outputs: 1,
            ..Limits::default()
        },
    );
    let found = report
        .findings
        .iter()
        .filter(|f| f.format == "wrp1")
        .collect::<Vec<_>>();
    assert_eq!(found.len(), 50);
    assert!(
        found
            .iter()
            .all(|f| f.status == Status::Complete && f.output == Some(1))
    );
    assert_eq!(report.artifacts.len(), 2);
}

#[test]
fn extracts_embedded_wrappers_across_scan_blocks_and_scans_nested_outputs() {
    let payload = b"nested";
    let mut gzip = GzEncoder::new(Vec::new(), Compression::default());
    gzip.write_all(payload).unwrap();
    let gzip = gzip.finish().unwrap();
    let wrapper = wrap(&gzip, 1);

    let offset = 64 * 1024 - 2;
    let mut input = vec![0xa5; offset];
    input.extend(&wrapper);
    input.extend(b"trailer bytes");
    let (work, report) = analyze(&input, Limits::default());
    let found = wrp(&report, 0);
    assert_eq!(
        found.span,
        Some(Span {
            offset: offset as u64,
            length: wrapper.len() as u64
        })
    );
    let recovered = found.output.unwrap();
    assert_eq!(artifact(&work, &report, recovered), gzip);
    let next = report
        .findings
        .iter()
        .find(|f| f.format == "gzip" && f.source == recovered)
        .unwrap();
    assert_eq!(artifact(&work, &report, next.output.unwrap()), payload);
}

#[test]
fn repairs_only_a_valid_wrapper_and_respects_byte_budgets() {
    let mut blob = DEMO;
    blob[..4].copy_from_slice(b"LOST");
    let (work, report) = analyze(&blob, Limits::default());
    let found = wrp(&report, 0);
    let repair = found.repair.as_ref().unwrap();
    assert_eq!(repair.before_hex, "4c4f5354");
    assert_eq!(repair.after_hex, "57525031");
    assert_eq!(artifact(&work, &report, found.output.unwrap()).len(), 24);
    assert_eq!(fs::read(work.path().join("input")).unwrap(), blob);
    for limits in [
        Limits {
            max_decoder_input_bytes: 39,
            ..Limits::default()
        },
        Limits {
            max_output_bytes: 23,
            ..Limits::default()
        },
    ] {
        let (_, report) = analyze(&blob, limits);
        assert_eq!(wrp(&report, 0).status, Status::Limited);
        assert_eq!(report.artifacts.len(), 1);
    }
    blob[20] ^= 1;
    let (_, report) = analyze(&blob, Limits::default());
    assert_eq!(wrp(&report, 0).status, Status::Rejected);
    assert!(wrp(&report, 0).repair.is_none());
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn rejects_valid_crc_with_inconsistent_inner_layers_and_handles_field_boundaries() {
    let mut invalid_frame = DEMO.to_vec();
    invalid_frame[13] = 0x38;
    rechecksum(&mut invalid_frame);
    let mut no_end = DEMO.to_vec();
    *no_end.last_mut().unwrap() = 1;
    rechecksum(&mut no_end);
    let bad_rle = framed(&[0, 71, 1], 1);
    let mut bad_padding = pack_fields(b"");
    bad_padding[5] |= 0x80;
    let bad_padding = framed(&rle_literals(&bad_padding), 7);
    let bad_count = framed(&[0x01, 0x80, 0x01, 0x01, 0x01, 0x01], 7);
    for malformed in [invalid_frame, no_end, bad_rle, bad_padding, bad_count] {
        let (_, report) = analyze(&malformed, Limits::default());
        assert_eq!(wrp(&report, 0).status, Status::Rejected);
        assert_eq!(report.artifacts.len(), 1);
    }

    for expected in [vec![], (0u8..64).map(|p| p.wrapping_mul(255)).collect()] {
        let (work, report) = analyze(&wrap(&expected, 1), Limits::default());
        assert_eq!(
            artifact(&work, &report, wrp(&report, 0).output.unwrap()),
            expected
        );
    }
}

fn wrap(data: &[u8], frame: usize) -> Vec<u8> {
    framed(&rle_literals(&pack_fields(data)), frame)
}

fn pack_fields(data: &[u8]) -> Vec<u8> {
    let count = (data.len() as u16).reverse_bits() >> 4;
    let counter = 0xabcdeu32.reverse_bits() >> 12;
    let mut fields = vec![
        (6u32, 3u32),
        (0x11, 5),
        (0x02, 4),
        (u32::from(count), 12),
        (counter, 20),
    ];
    let mut last = 0u8;
    for &byte in data {
        fields.push((u32::from(byte.wrapping_sub(last)), 8));
        last = byte;
    }
    let mut output = vec![0u8; 6 + data.len()];
    let mut index = 0;
    for (word, count) in fields {
        for bit in 0..count {
            output[index / 8] |= (((word >> bit) & 1) as u8) << (index % 8);
            index += 1;
        }
    }
    output
}

fn rle_literals(data: &[u8]) -> Vec<u8> {
    let mut literals = Vec::new();
    for &byte in data {
        if byte == 0 {
            literals.extend([0, 1, 0]);
        } else {
            literals.push(byte);
        }
    }
    literals
}

fn framed(rle: &[u8], frame: usize) -> Vec<u8> {
    let mut key = 0xa5u8;
    let mut body = Vec::new();
    for chunk in rle.chunks(frame) {
        body.push((chunk.len() as u8 * 8) + 1);
        for byte in chunk {
            body.push(byte.rotate_left(4) ^ key);
            key = key.wrapping_mul(31).wrapping_add(17);
        }
    }
    body.push(7);
    let mut blob = b"WRP1\x02".to_vec();
    blob.extend((body.len() as u32).to_le_bytes());
    blob.extend(crc32fast::hash(&body).to_le_bytes());
    blob.extend(body);
    blob
}

fn rechecksum(blob: &mut [u8]) {
    let sum = crc32fast::hash(&blob[13..]);
    blob[9..13].copy_from_slice(&sum.to_le_bytes());
}

fn analyze(input: &[u8], limits: Limits) -> (TempDir, Report) {
    let work = tempfile::tempdir().unwrap();
    let path = work.path().join("input");
    fs::write(&path, input).unwrap();
    let report = run_with_options(
        &path,
        &work.path().join("out"),
        limits,
        Options { native_only: true },
    )
    .unwrap();
    (work, report)
}

fn wrp(report: &Report, source: usize) -> &Finding {
    report
        .findings
        .iter()
        .find(|finding| finding.source == source && finding.format == "wrp1")
        .unwrap()
}

fn artifact(work: &TempDir, report: &Report, index: usize) -> Vec<u8> {
    let name = report.artifacts[index].path.as_deref().unwrap();
    fs::read(work.path().join("out").join(Path::new(name))).unwrap()
}
