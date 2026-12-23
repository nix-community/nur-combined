use std::fs;
use std::io::{Read, Write};
use std::path::Path;
use std::process::Command;

use base64::{Engine as _, engine::general_purpose};
use flate2::write::{DeflateEncoder, GzEncoder, ZlibEncoder};
use flate2::{Compression, GzBuilder};
use sha2::{Digest, Sha256};
use tempfile::TempDir;
use unpaxer::{Finding, Limits, Options, Report, Span, Status, run, run_with_stego};

const PAYLOAD: &[u8] = b"{\"device\":\"lab\",\"sample\":7}\n";

#[test]
fn cli_summarizes_extraction_and_keeps_details_optional() {
    let work = tempfile::tempdir().unwrap();
    let root = work.path().join("stream.gz");
    fs::write(&root, gzip(PAYLOAD)).unwrap();
    for (name, options, expected) in [
        ("summary", &[][..], "Extracted 1 file · depth 1."),
        ("verbose", &["--verbose"][..], "#0 +0x0 gzip Complete"),
        (
            "limited",
            &["--max-output-bytes", "1"][..],
            "Limit reached · gzip",
        ),
    ] {
        let output = Command::new(env!("CARGO_BIN_EXE_unpaxer"))
            .arg(&root)
            .arg("-o")
            .arg(work.path().join(name))
            .args(options)
            .output()
            .unwrap();
        assert!(output.status.success(), "{output:?}");
        let text = String::from_utf8(output.stdout).unwrap();
        assert!(text.contains(expected), "{text}");
        assert_eq!(text.contains("#0 +0x0 gzip"), name == "verbose");
    }
}

#[test]
fn cli_extracts_large_rar_and_warns_without_polluting_json() {
    fn record(kind: u8, flags: u16, body: &[u8]) -> Vec<u8> {
        let mut header = vec![kind];
        header.extend(flags.to_le_bytes());
        header.extend(((body.len() + 7) as u16).to_le_bytes());
        header.extend(body);
        let mut result = (crc32fast::hash(&header) as u16).to_le_bytes().to_vec();
        result.extend(header);
        result
    }

    let work = tempfile::tempdir().unwrap();
    let input = work.path().join("large.rar");
    let output = work.path().join("out");
    let mut file = fs::File::create(&input).unwrap();
    let block = [0x55; 64 * 1024];
    let blocks = 1025;
    let length = (block.len() * blocks) as u32;
    let mut crc = crc32fast::Hasher::new();
    let mut sha = Sha256::new();
    for _ in 0..blocks {
        crc.update(&block);
        sha.update(block);
    }
    let name = b"large.bin";
    let mut entry = Vec::new();
    entry.extend(length.to_le_bytes());
    entry.extend(length.to_le_bytes());
    entry.push(3);
    entry.extend(crc.finalize().to_le_bytes());
    entry.extend([0; 4]);
    entry.extend([20, 0x30]);
    entry.extend((name.len() as u16).to_le_bytes());
    entry.extend(0o100644u32.to_le_bytes());
    entry.extend(name);
    file.write_all(b"Rar!\x1a\x07\0").unwrap();
    file.write_all(&record(0x73, 0, &[0; 6])).unwrap();
    file.write_all(&record(0x74, 0x8000, &entry)).unwrap();
    for _ in 0..blocks {
        file.write_all(&block).unwrap();
    }
    file.write_all(&record(0x7b, 0, &[])).unwrap();
    drop(file);

    let command = Command::new(env!("CARGO_BIN_EXE_unpaxer"))
        .arg(&input)
        .arg("-o")
        .arg(&output)
        .args(["--native-only", "--json", "--max-seconds", "180"])
        .output()
        .unwrap();
    assert!(command.status.success(), "{command:?}");
    assert!(String::from_utf8_lossy(&command.stderr).contains("Extraction may take a while"));
    let report: serde_json::Value = serde_json::from_slice(&command.stdout).unwrap();
    assert!(report["findings"].as_array().unwrap().iter().any(|item| {
        item["format"] == "rar4-entry" && item["status"] == "complete" && item["output"] == 1
    }));
    let mut actual = Sha256::new();
    let mut extracted = fs::File::open(output.join("000001.bin")).unwrap();
    assert_eq!(extracted.metadata().unwrap().len(), u64::from(length));
    let mut bytes = [0; 64 * 1024];
    loop {
        let count = extracted.read(&mut bytes).unwrap();
        if count == 0 {
            break;
        }
        actual.update(&bytes[..count]);
    }
    assert_eq!(actual.finalize(), sha.finalize());
}

#[test]
fn cli_recovers_nested_payload_from_damaged_zip_in_pe() {
    let work = tempfile::tempdir().unwrap();
    let root = work.path().join("sample.exe");
    let output = work.path().join("out");

    let mut inner = gzip(PAYLOAD);
    inner[..2].copy_from_slice(b"??");
    let (mut archive, _) = zip(&[(b"config.gz", &inner, 8)]);
    archive[..4].copy_from_slice(b"BAD!");
    let mut input = pe();
    input.extend(b"overlay prefix");
    let offset = input.len();
    input.extend(archive);
    input.extend(b"overlay suffix");
    fs::write(&root, &input).unwrap();

    let command = Command::new(env!("CARGO_BIN_EXE_unpaxer"))
        .arg(&root)
        .arg("-o")
        .arg(&output)
        .arg("--json")
        .output()
        .unwrap();
    assert!(command.status.success(), "{:?}", command);
    let report: serde_json::Value = serde_json::from_slice(&command.stdout).unwrap();
    let on_disk: serde_json::Value =
        serde_json::from_slice(&fs::read(output.join("report.json")).unwrap()).unwrap();
    assert_eq!(report, on_disk);
    let findings = report["findings"].as_array().unwrap();
    assert!(findings.iter().any(|item| item["format"] == "pe-overlay"));
    assert!(findings.iter().any(|item| {
        item["format"] == "zip-entry"
            && item["container_offset"] == offset
            && item["repair"]["offset"] == offset
            && item["repair"]["before_hex"] == "42414421"
            && item["repair"]["after_hex"] == "504b0304"
            && item["output"] == 1
    }));
    assert!(findings.iter().any(|item| {
        item["format"] == "gzip"
            && item["source"] == 1
            && item["repair"]["before_hex"] == "3f3f"
            && item["output"] == 2
    }));
    assert_eq!(fs::read(output.join("000002.bin")).unwrap(), PAYLOAD);
    assert_eq!(fs::read(root).unwrap(), input);
}

#[test]
fn recovers_zeroed_local_zip_fields_only_with_valid_payloads() {
    let name = b"config";
    let (zip, _) = zip(&[(name, PAYLOAD, 0), (b"other", b"other data", 8)]);
    let start = 17;
    let data_start = start + 30 + name.len();
    for change in [None, Some(data_start), Some(start + 14)] {
        let mut input = vec![0x88; start];
        input.extend_from_slice(&zip);
        input[start..start + 4].fill(0);
        input[start + 14..start + 26].fill(0);
        if let Some(index) = change {
            input[index] ^= 1;
        }
        let (work, report) = analyze(&input, Limits::default());
        let entry = finding(&report, "zip-entry");
        assert_eq!(entry.container_offset, Some(start as u64));
        if change.is_none() {
            assert_eq!(entry.status, Status::Complete);
            assert_eq!(
                entry.span,
                Some(Span {
                    offset: data_start as u64,
                    length: PAYLOAD.len() as u64,
                })
            );
            assert!(
                entry
                    .evidence
                    .contains(&"zeroed local ZIP CRC or sizes recovered from central directory")
            );
            assert_eq!(artifact(&work, &report, entry.output.unwrap()), PAYLOAD);
        } else {
            assert_eq!(entry.status, Status::Rejected);
            assert!(entry.output.is_none());
        }
        let sibling = report
            .findings
            .iter()
            .find(|f| f.name.as_deref() == Some("other"))
            .unwrap();
        assert_eq!(
            artifact(&work, &report, sibling.output.unwrap()),
            b"other data"
        );
        assert_eq!(
            report
                .findings
                .iter()
                .filter(|f| f.format == "zip-entry")
                .count(),
            2
        );
    }
}

#[test]
fn bad_zip_member_does_not_hide_a_valid_sibling() {
    let (mut archive, _) = zip(&[(b"bad", b"damaged data", 0), (b"good", PAYLOAD, 8)]);
    archive[33] ^= 1;
    let (work, report) = analyze(&archive, Limits::default());
    assert_eq!(finding(&report, "zip").status, Status::Partial);
    assert!(
        report
            .findings
            .iter()
            .any(|f| f.name.as_deref() == Some("bad")
                && f.status == Status::Rejected
                && f.output.is_none())
    );
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);
}

#[test]
fn recovers_local_zip_entries_individually_without_a_directory() {
    let (mut archive, central) = zip(&[(b"bad", b"damaged data", 0), (b"good", PAYLOAD, 8)]);
    archive.truncate(central);
    archive[33] ^= 1;
    let (work, report) = analyze(&archive, Limits::default());
    assert_eq!(finding(&report, "zip").status, Status::Partial);
    let members = report
        .findings
        .iter()
        .filter(|f| f.format == "zip-entry")
        .collect::<Vec<_>>();
    assert_eq!(members.len(), 2);
    assert_eq!(members[0].status, Status::Rejected);
    assert_eq!(members[1].status, Status::Complete);
    assert_eq!(
        artifact(&work, &report, members[1].output.unwrap()),
        PAYLOAD
    );

    archive[6] |= 8;
    let (work, report) = analyze(&archive, Limits::default());
    assert_eq!(finding(&report, "zip-entry").status, Status::Rejected);
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);
}

#[test]
fn local_zip_keeps_aliases_when_output_slots_run_out() {
    for use_descriptor in [false, true] {
        let mut input = b"carrier prefix".to_vec();
        let start = input.len() as u64;
        for (name, payload, method, descriptor) in [
            (b"first".as_slice(), PAYLOAD, 0, false),
            (
                b"unique".as_slice(),
                b"not saved".as_slice(),
                8,
                use_descriptor,
            ),
            (b"alias".as_slice(), PAYLOAD, 8, false),
        ] {
            let (mut entry, central) = zip(&[(name, payload, method)]);
            let checksum_and_sizes = entry[14..26].to_vec();
            entry.truncate(central);
            if descriptor {
                entry[6] |= 8;
                entry[14..26].fill(0);
                entry.extend_from_slice(&checksum_and_sizes);
            }
            input.extend_from_slice(&entry);
        }
        let (work, report) = analyze(
            &input,
            Limits {
                max_outputs: 1,
                ..Limits::default()
            },
        );
        let containers: Vec<_> = report
            .findings
            .iter()
            .filter(|f| f.format == "zip")
            .collect();
        assert_eq!(containers.len(), 1, "uses descriptor: {use_descriptor}");
        assert_eq!(
            containers[0].span,
            Some(Span {
                offset: start,
                length: input.len() as u64 - start,
            })
        );
        let members: Vec<_> = report
            .findings
            .iter()
            .filter(|f| f.format == "zip-entry")
            .collect();
        assert_eq!(members.len(), 3);
        assert!(members.iter().all(|f| f.container_offset == Some(start)));
        assert_eq!(members[0].output, Some(1));
        assert_eq!(members[1].status, Status::Limited);
        assert_eq!(
            members[1].detail.as_deref(),
            Some("output file count budget")
        );
        assert_eq!(members[1].output, None);
        assert_eq!(members[2].status, Status::Complete);
        assert_eq!(members[2].output, Some(1));
        assert_eq!(report.artifacts.len(), 2);
        assert_eq!(artifact(&work, &report, 1), PAYLOAD);
    }
}

#[test]
fn recovers_embedded_zip_descriptors_and_ignores_markers_in_stored_data() {
    let stored = b"a PK\x07\x08 marker in the embedded file";
    let mut input = b"carrier prefix".to_vec();
    let start = input.len();
    for (filename, payload, method, signature) in [
        (b"first".as_slice(), stored.as_slice(), 0, true),
        (b"second".as_slice(), PAYLOAD, 8, false),
    ] {
        let (mut archive, central) = zip(&[(filename, payload, method)]);
        let descriptor = archive[14..26].to_vec();
        archive[6] = 8;
        archive[14..26].fill(0);
        input.extend(&archive[..central]);
        if signature {
            input.extend(b"PK\x07\x08");
        }
        input.extend(descriptor);
    }
    let end = input.len();
    input.extend(b"unrelated suffix");
    let (work, report) = analyze(&input, Limits::default());
    let container = finding(&report, "zip");
    assert_eq!(container.status, Status::Partial);
    assert_eq!(
        container.span,
        Some(Span {
            offset: start as u64,
            length: (end - start) as u64
        })
    );
    assert_eq!(artifact(&work, &report, 1), stored);
    assert_eq!(artifact(&work, &report, 2), PAYLOAD);
    assert_eq!(
        report
            .findings
            .iter()
            .filter(|item| item.format == "zip-entry")
            .count(),
        2
    );
}

#[test]
fn reads_zip64_offsets_and_extra_fields_for_embedded_members() {
    let (mut archive, central) = zip(&[(b"note", PAYLOAD, 0)]);
    let mut local_extra = vec![1, 0, 16, 0];
    local_extra.extend((PAYLOAD.len() as u64).to_le_bytes());
    local_extra.extend((PAYLOAD.len() as u64).to_le_bytes());
    put32(&mut archive, 18, u32::MAX);
    put32(&mut archive, 22, u32::MAX);
    put16(&mut archive, 28, local_extra.len() as u16);
    let central = central + local_extra.len();
    archive.splice(34..34, local_extra);
    let mut central_extra = vec![1, 0, 24, 0];
    central_extra.extend((PAYLOAD.len() as u64).to_le_bytes());
    central_extra.extend((PAYLOAD.len() as u64).to_le_bytes());
    central_extra.extend(0u64.to_le_bytes());
    put32(&mut archive, central + 20, u32::MAX);
    put32(&mut archive, central + 24, u32::MAX);
    put32(&mut archive, central + 42, u32::MAX);
    put16(&mut archive, central + 30, central_extra.len() as u16);
    let end = central + 50 + central_extra.len();
    archive.splice(central + 50..central + 50, central_extra);
    put16(&mut archive, end + 8, u16::MAX);
    put16(&mut archive, end + 10, u16::MAX);
    put32(&mut archive, end + 12, u32::MAX);
    put32(&mut archive, end + 16, u32::MAX);

    let mut zip64 = Vec::new();
    zip64.extend(b"PK\x06\x06");
    zip64.extend(44u64.to_le_bytes());
    zip64.extend([45, 0, 45, 0]);
    zip64.extend([0; 8]);
    zip64.extend(1u64.to_le_bytes());
    zip64.extend(1u64.to_le_bytes());
    zip64.extend(((end - central) as u64).to_le_bytes());
    zip64.extend((central as u64).to_le_bytes());
    zip64.extend(b"PK\x06\x07");
    zip64.extend([0; 4]);
    zip64.extend((end as u64).to_le_bytes());
    zip64.extend(1u32.to_le_bytes());
    archive.splice(end..end, zip64);

    let offset = 23;
    let mut embedded = vec![0x99; offset];
    embedded.extend(&archive);
    embedded.extend(b"suffix");
    let (work, report) = analyze(&embedded, Limits::default());
    assert_eq!(
        finding(&report, "zip").span,
        Some(Span {
            offset: offset as u64,
            length: archive.len() as u64
        })
    );
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);

    embedded[offset + end + 56 + 8] ^= 1;
    let (work, report) = analyze(&embedded, Limits::default());
    assert_eq!(finding(&report, "zip").status, Status::Rejected);
    assert!(
        report
            .findings
            .iter()
            .any(|item| item.format == "zip" && item.status == Status::Partial)
    );
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);
}

#[test]
fn identifies_zip_packages_by_internal_structure() {
    for (entries, profile) in [
        (
            [
                (b"AndroidManifest.xml".as_slice(), b"manifest".as_slice(), 8),
                (b"classes.dex".as_slice(), PAYLOAD, 0),
            ],
            Some("apk"),
        ),
        (
            [
                (b"[Content_Types].xml".as_slice(), b"types".as_slice(), 8),
                (b"word/document.xml".as_slice(), PAYLOAD, 8),
            ],
            Some("docx"),
        ),
        (
            [
                (
                    b"mimetype".as_slice(),
                    b"application/epub+zip".as_slice(),
                    0,
                ),
                (b"META-INF/container.xml".as_slice(), PAYLOAD, 8),
            ],
            Some("epub"),
        ),
        (
            [
                (
                    b"mimetype".as_slice(),
                    b"application/otherzip".as_slice(),
                    0,
                ),
                (b"META-INF/container.xml".as_slice(), PAYLOAD, 8),
            ],
            None,
        ),
        (
            [
                (
                    b"mimetype".as_slice(),
                    b"application/epub+zip".as_slice(),
                    8,
                ),
                (b"META-INF/container.xml".as_slice(), PAYLOAD, 8),
            ],
            None,
        ),
    ] {
        let (input, _) = zip(&entries);
        let (work, report) = analyze(&input, Limits::default());
        assert_eq!(finding(&report, "zip").profile, profile);
        let members: Vec<_> = report
            .findings
            .iter()
            .filter(|f| f.format == "zip-entry")
            .collect();
        assert_eq!(members.len(), 2);
        assert_eq!(
            artifact(&work, &report, members[1].output.unwrap()),
            PAYLOAD
        );
    }
}

#[test]
fn decodes_bzip2_and_zstd_zip_members() {
    let second = b"A different payload";
    let (archive, _) = zip(&[(b"bzip2", PAYLOAD, 12), (b"zstd", second, 93)]);
    let (work, report) = analyze(&archive, Limits::default());
    assert_eq!(finding(&report, "zip").status, Status::Complete);
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);
    assert_eq!(artifact(&work, &report, 2), second);
}

#[test]
fn safe_output_names_and_content_dedup_keep_both_origins() {
    let (archive, _) = zip(&[(b"../../outside", PAYLOAD, 0), (b"/etc/test", PAYLOAD, 8)]);
    let limits = Limits {
        max_outputs: 1,
        ..Limits::default()
    };
    let (work, report) = analyze(&archive, limits);
    assert_eq!(report.artifacts.len(), 2);
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);
    let entries: Vec<_> = report
        .findings
        .iter()
        .filter(|f| f.format == "zip-entry")
        .collect();
    assert_eq!(entries.len(), 2);
    assert!(entries.iter().all(|entry| entry.output == Some(1)));
    assert!(entries.iter().all(|entry| entry.status == Status::Complete));
    assert_eq!(fs::read_dir(work.path().join("out")).unwrap().count(), 2);
}

#[test]
fn zip_comment_is_a_readable_range_for_other_detectors() {
    let (mut archive, _) = zip(&[(b"note.txt", PAYLOAD, 8)]);
    let image = png(1, 1, &zlib(&[0, 0, 0, 0]));
    let offset = archive.len();
    archive[offset - 2..].copy_from_slice(&(image.len() as u16).to_le_bytes());
    archive.extend(&image);
    let (work, report) = analyze(&archive, Limits::default());
    let comment = finding(&report, "zip-comment");
    let carved = finding(&report, "png");
    let span = Span {
        offset: offset as u64,
        length: image.len() as u64,
    };
    assert_eq!(comment.span, Some(span));
    assert_eq!(comment.container_offset, Some(0));
    assert_eq!(carved.span, Some(span));
    assert_eq!(artifact(&work, &report, carved.output.unwrap()), image);
}

#[test]
fn finds_images_in_zip_entry_comments() {
    let name = b"note.txt";
    let (mut archive, directory) = zip(&[(name, PAYLOAD, 8)]);
    let image = png(1, 1, &zlib(&[0, 0, 0, 0]));
    let offset = archive.len() - 22;
    put16(&mut archive, directory + 32, image.len() as u16);
    put32(
        &mut archive,
        offset + 12,
        (46 + name.len() + image.len()) as u32,
    );
    archive.splice(offset..offset, image.iter().copied());
    let (work, report) = analyze(&archive, Limits::default());
    let span = Some(Span {
        offset: offset as u64,
        length: image.len() as u64,
    });
    let comment = finding(&report, "zip-entry-comment");
    assert_eq!(comment.name.as_deref(), Some("note.txt"));
    assert_eq!(comment.span, span);
    let carved = finding(&report, "png");
    assert_eq!(carved.span, span);
    assert_eq!(artifact(&work, &report, carved.output.unwrap()), image);
}

#[test]
fn validates_an_embedded_cabinet_and_its_declared_extent() {
    let mut archive = cabinet(b"config.txt\0", PAYLOAD);
    let length = archive.len() as u64;
    let mut input = b"carrier".to_vec();
    let start = input.len() as u64;
    input.extend_from_slice(&archive);
    input.extend_from_slice(b"unrelated suffix");
    let (work, report) = analyze(&input, Limits::default());
    assert_eq!(
        finding(&report, "cab").span,
        Some(Span {
            offset: start,
            length
        })
    );
    let member = finding(&report, "cab-entry");
    assert_eq!(member.name.as_deref(), Some("config.txt"));
    assert_eq!(member.status, Status::Complete);
    assert_eq!(artifact(&work, &report, member.output.unwrap()), PAYLOAD);

    let (_, report) = analyze(&archive[..archive.len() - 1], Limits::default());
    assert_eq!(finding(&report, "cab").status, Status::Rejected);
    put16(&mut archive, 30, 2);
    let (_, report) = analyze(&archive, Limits::default());
    assert_eq!(finding(&report, "cab").status, Status::Unsupported);
}

#[test]
fn extracts_named_files_from_fat12_fat16_and_fat32_partitions() {
    use std::io::Cursor;

    let start = 2048;
    for (kind, name, bytes) in [
        (fatfs::FatType::Fat12, "fat12", 2 * 1024 * 1024),
        (fatfs::FatType::Fat16, "fat16", 6 * 1024 * 1024),
        (fatfs::FatType::Fat32, "fat32", 35 * 1024 * 1024),
    ] {
        let mut disk = vec![0; bytes + start];
        disk[510..512].copy_from_slice(b"\x55\xaa");
        disk[450] = 0x0c;
        put32(&mut disk, 454, (start / 512) as u32);
        put32(&mut disk, 458, (bytes / 512) as u32);
        fatfs::format_volume(
            Cursor::new(&mut disk[start..]),
            fatfs::FormatVolumeOptions::new()
                .fat_type(kind)
                .bytes_per_cluster(512),
        )
        .unwrap();
        let fs = fatfs::FileSystem::new(Cursor::new(&mut disk[start..]), fatfs::FsOptions::new())
            .unwrap();
        fs.root_dir()
            .create_dir("Config")
            .unwrap()
            .create_file("Long payload.txt")
            .unwrap()
            .write_all(PAYLOAD)
            .unwrap();
        fs.unmount().unwrap();
        let (work, report) = analyze(&disk, Limits::default());
        let volume = finding(&report, "fat");
        assert_eq!(volume.status, Status::Complete);
        assert_eq!(volume.profile, Some(name));
        assert_eq!(
            volume.span,
            Some(Span {
                offset: start as u64,
                length: bytes as u64
            })
        );
        let file = finding(&report, "fat-entry");
        assert_eq!(file.name.as_deref(), Some("Config/Long payload.txt"));
        assert_eq!(file.container_offset, Some(start as u64));
        assert_eq!(artifact(&work, &report, file.output.unwrap()), PAYLOAD);
    }
}

#[test]
fn maps_mbr_and_uses_gpt_backup_when_the_primary_is_erased() {
    const SECTOR: usize = 512;
    let mut disk = vec![0; 128 * SECTOR];
    disk[510..512].copy_from_slice(b"\x55\xaa");
    disk[450] = 0x0c;
    put32(&mut disk, 454, 40);
    put32(&mut disk, 458, 16);
    let expected = Span {
        offset: 40 * SECTOR as u64,
        length: 16 * SECTOR as u64,
    };
    let (_, report) = analyze(&disk, Limits::default());
    assert_eq!(finding(&report, "mbr").status, Status::Complete);
    assert_eq!(finding(&report, "partition").span, Some(expected));

    disk[450] = 0xee;
    put32(&mut disk, 454, 1);
    put32(&mut disk, 458, 127);
    let mut entries = vec![0; 128 * 128];
    entries[0] = 1;
    entries[16] = 2;
    entries[32..40].copy_from_slice(&40u64.to_le_bytes());
    entries[40..48].copy_from_slice(&55u64.to_le_bytes());
    for (index, code) in "Data".encode_utf16().enumerate() {
        put16(&mut entries, 56 + 2 * index, code);
    }
    for (position, other, array) in [(1u64, 127u64, 2u64), (127, 1, 95)] {
        let start = array as usize * SECTOR;
        disk[start..start + entries.len()].copy_from_slice(&entries);
        let start = position as usize * SECTOR;
        let header = &mut disk[start..start + SECTOR];
        header[..8].copy_from_slice(b"EFI PART");
        put32(header, 8, 0x1_0000);
        put32(header, 12, 92);
        header[24..32].copy_from_slice(&position.to_le_bytes());
        header[32..40].copy_from_slice(&other.to_le_bytes());
        header[40..48].copy_from_slice(&34u64.to_le_bytes());
        header[48..56].copy_from_slice(&94u64.to_le_bytes());
        header[56] = 1;
        header[72..80].copy_from_slice(&array.to_le_bytes());
        put32(header, 80, 128);
        put32(header, 84, 128);
        put32(header, 88, crc32fast::hash(&entries));
        put32(header, 16, crc32fast::hash(&header[..92]));
    }
    for source in [1, 127] {
        let (_, report) = analyze(&disk, Limits::default());
        assert_eq!(finding(&report, "gpt").status, Status::Complete);
        assert_eq!(finding(&report, "gpt").offset, source * SECTOR as u64);
        assert_eq!(finding(&report, "partition").name.as_deref(), Some("Data"));
        assert_eq!(finding(&report, "partition").span, Some(expected));
        disk[source as usize * SECTOR] = 0;
    }
    let (_, report) = analyze(&disk, Limits::default());
    assert_eq!(finding(&report, "partition-table").status, Status::Rejected);
}

#[test]
#[ignore = "requires mkisofs to generate an ISO with Rock Ridge and Joliet"]
fn extracts_an_embedded_iso_and_follows_its_nested_archive() {
    let work = tempfile::tempdir().unwrap();
    let root = work.path().join("contents");
    fs::create_dir(&root).unwrap();
    let package = zip(&[(b"config.txt", PAYLOAD, 8)]).0;
    fs::write(root.join("nested archive.zip"), &package).unwrap();
    let output = Command::new("mkisofs")
        .current_dir(&root)
        .args(["-quiet", "-R", "-J", "-o", "../fixture.iso", "."])
        .output()
        .unwrap();
    assert!(output.status.success(), "{:?}", output.stderr);
    let iso = fs::read(work.path().join("fixture.iso")).unwrap();
    let mut input = b"carrier prefix".to_vec();
    let offset = input.len() as u64;
    input.extend_from_slice(&iso);
    input.extend_from_slice(b"carrier suffix");
    let (work, report) = analyze(&input, Limits::default());
    let volume = finding(&report, "iso9660");
    assert_eq!(volume.status, Status::Complete);
    assert_eq!(
        volume.span,
        Some(Span {
            offset,
            length: iso.len() as u64
        })
    );
    let member = report
        .findings
        .iter()
        .find(|f| f.format == "iso-entry" && f.output.is_some())
        .unwrap();
    assert_eq!(member.name.as_deref(), Some("nested archive.zip"));
    assert_eq!(artifact(&work, &report, member.output.unwrap()), package);
    let entry = finding(&report, "zip-entry");
    assert_eq!(Some(entry.source), member.output);
    assert_eq!(artifact(&work, &report, entry.output.unwrap()), PAYLOAD);
    let (_, report) = analyze(&iso[..iso.len() - 1], Limits::default());
    assert_eq!(finding(&report, "iso9660").status, Status::Rejected);
}

#[test]
#[ignore = "requires bsdtar with XAR writing support"]
fn xar_uses_its_toc_to_bound_an_embedded_package() {
    let build = tempfile::tempdir().unwrap();
    fs::write(build.path().join("config.txt"), PAYLOAD).unwrap();
    fs::write(build.path().join("empty"), []).unwrap();
    let output = Command::new("bsdtar")
        .current_dir(build.path())
        .args([
            "-cf",
            "fixture.xar",
            "--format",
            "xar",
            "--options",
            "xar:toc-checksum=none",
            "config.txt",
            "empty",
        ])
        .output()
        .unwrap();
    assert!(output.status.success(), "{:?}", output.stderr);
    let archive_bytes = fs::read(build.path().join("fixture.xar")).unwrap();
    let mut input = b"prefix".to_vec();
    let offset = input.len() as u64;
    input.extend_from_slice(&archive_bytes);
    input.extend_from_slice(b"suffix");
    let (work, report) = analyze(&input, Limits::default());
    let archive = finding(&report, "xar");
    assert_eq!(archive.status, Status::Complete);
    assert_eq!(
        archive.span,
        Some(Span {
            offset,
            length: archive_bytes.len() as u64
        })
    );
    let file = finding(&report, "xar-entry");
    assert_eq!(file.name.as_deref(), Some("config.txt"));
    assert_eq!(artifact(&work, &report, file.output.unwrap()), PAYLOAD);
    let (_, report) = analyze(&archive_bytes[..archive_bytes.len() - 1], Limits::default());
    assert_eq!(finding(&report, "xar").status, Status::Rejected);
}

#[test]
#[ignore = "requires RPM 6 rpmbuild to generate genuine v4 and v6 fixtures"]
fn rpm_v4_yields_cpio_entries_and_v6_reports_stripped_headers() {
    let build = tempfile::tempdir().unwrap();
    let spec = build.path().join("fixture.spec");
    fs::write(
        &spec,
        r#"Name: unpaxer-test
Version: 1.0
Release: 1
Summary: RPM fixture
License: MIT
BuildArch: noarch
%description
Locally generated archive.
%install
mkdir -p "%{buildroot}/usr/share/unpaxer"
printf 'verified RPM sample\n' > "%{buildroot}/usr/share/unpaxer/payload"
%files
/usr/share/unpaxer/payload
"#,
    )
    .unwrap();
    for version in [4, 6] {
        let top = build.path().join(format!("v{version}"));
        let output = Command::new("rpmbuild")
            .arg("-bb")
            .arg("--quiet")
            .arg("--define")
            .arg(format!("_topdir {}", top.display()))
            .arg("--define")
            .arg(format!("_rpmformat {version}"))
            .arg(&spec)
            .output()
            .unwrap();
        assert!(output.status.success(), "{:?}", output.stderr);
        let package = fs::read(top.join("RPMS/noarch/unpaxer-test-1.0-1.noarch.rpm")).unwrap();
        let mut input = b"prefix".to_vec();
        let offset = input.len() as u64;
        input.extend_from_slice(&package);
        input.extend_from_slice(b"suffix");
        let (work, report) = analyze(&input, Limits::default());
        let rpm = finding(&report, "rpm");
        assert_eq!(rpm.offset, offset);
        if version == 4 {
            assert_eq!(rpm.status, Status::Complete);
            assert_eq!(
                rpm.span,
                Some(Span {
                    offset,
                    length: package.len() as u64
                })
            );
            let file = finding(&report, "cpio-entry");
            assert_eq!(Some(file.source), rpm.output);
            assert_eq!(file.name.as_deref(), Some("./usr/share/unpaxer/payload"));
            assert_eq!(
                artifact(&work, &report, file.output.unwrap()),
                b"verified RPM sample\n"
            );
        } else {
            assert_eq!(rpm.status, Status::Unsupported);
            assert_eq!(
                rpm.detail.as_deref(),
                Some("RPM payload with stripped CPIO headers")
            );
        }
    }
}

#[test]
fn extracts_cfb_mini_streams_and_finds_a_cabinet_in_an_msi() {
    use std::io::Cursor;

    let mut compound = cfb::CompoundFile::create(Cursor::new(Vec::new())).unwrap();
    let member_name = format!(
        "/{}{}",
        char::from_u32(0x3800 + 12 + 10 * 64).unwrap(),
        char::from_u32(0x4800 + 11).unwrap()
    );
    let cab = cabinet(b"config.txt\0", PAYLOAD);
    compound
        .create_stream(&member_name)
        .unwrap()
        .write_all(&cab)
        .unwrap();
    compound
        .create_stream("/large")
        .unwrap()
        .write_all(&vec![b'l'; 5000])
        .unwrap();
    compound.flush().unwrap();
    let cfb = compound.into_inner().into_inner();
    let (work, report) = analyze(&cfb, Limits::default());
    assert_eq!(finding(&report, "cfb").status, Status::Complete);
    let stream = report
        .findings
        .iter()
        .find(|f| f.name.as_deref() == Some(member_name.as_str()))
        .unwrap();
    assert_eq!(artifact(&work, &report, stream.output.unwrap()), cab);

    let mut compound = cfb::CompoundFile::open(Cursor::new(cfb)).unwrap();
    compound
        .set_storage_clsid("/", "000c1084-0000-0000-c000-000000000046".parse().unwrap())
        .unwrap();
    compound.flush().unwrap();
    let msi = compound.into_inner().into_inner();
    let (work, report) = analyze(&msi, Limits::default());
    assert_eq!(finding(&report, "msi").status, Status::Partial);
    let stream = report
        .findings
        .iter()
        .find(|f| f.name.as_deref() == Some("/CAB"))
        .unwrap();
    assert_eq!(artifact(&work, &report, stream.output.unwrap()), cab);
    let member = report
        .findings
        .iter()
        .find(|f| f.format == "cab-entry" && Some(f.source) == stream.output)
        .unwrap();
    assert_eq!(member.name.as_deref(), Some("config.txt"));
    assert_eq!(artifact(&work, &report, member.output.unwrap()), PAYLOAD);

    let (_, limited) = analyze(
        &msi,
        Limits {
            max_decoder_input_bytes: 128,
            ..Limits::default()
        },
    );
    assert_eq!(finding(&limited, "cfb").status, Status::Limited);
}

fn cabinet(name: &[u8], payload: &[u8]) -> Vec<u8> {
    let records = 44 + 16 + name.len();
    let mut archive = vec![0; records + 8];
    archive[..4].copy_from_slice(b"MSCF");
    let length = (archive.len() + payload.len()) as u32;
    put32(&mut archive, 8, length);
    put32(&mut archive, 16, 44);
    archive[24..26].copy_from_slice(&[3, 1]);
    put16(&mut archive, 26, 1);
    put16(&mut archive, 28, 1);
    put32(&mut archive, 36, records as u32);
    put16(&mut archive, 40, 1);
    put32(&mut archive, 44, payload.len() as u32);
    archive[60..records].copy_from_slice(name);
    put16(&mut archive, records + 4, payload.len() as u16);
    put16(&mut archive, records + 6, payload.len() as u16);
    archive.extend_from_slice(payload);
    archive
}

#[test]
fn extracts_debian_ar_members_then_recurses_into_the_tar_payload() {
    let control = gzip(&tar(b"control", b"Package: fixture\n"));
    let data = xz(&tar(b"config.txt", PAYLOAD));
    let mut archive = b"!<arch>\n".to_vec();
    for (name, bytes) in [
        ("debian-binary", b"2.0\n".as_slice()),
        ("control.tar.gz", control.as_slice()),
        ("data.tar.xz", data.as_slice()),
    ] {
        archive.extend_from_slice(
            format!(
                "{name:<16}{:<12}{:<6}{:<6}{:<8}{:<10}\x60\n",
                0,
                0,
                0,
                "100644",
                bytes.len()
            )
            .as_bytes(),
        );
        archive.extend_from_slice(bytes);
        if bytes.len() % 2 != 0 {
            archive.push(b'\n');
        }
    }
    let prefix = b"carrier";
    let mut input = prefix.to_vec();
    input.extend_from_slice(&archive);
    input.extend_from_slice(b"trailing bytes");
    let (work, report) = analyze(&input, Limits::default());
    assert_eq!(
        finding(&report, "deb").span,
        Some(Span {
            offset: prefix.len() as u64,
            length: archive.len() as u64,
        })
    );
    assert_eq!(finding(&report, "deb").status, Status::Complete);
    let named = |name: &str| {
        report
            .findings
            .iter()
            .find(|f| f.name.as_deref() == Some(name))
            .unwrap()
    };
    assert_eq!(
        named("data.tar.xz").container_offset,
        Some(prefix.len() as u64)
    );
    let xz = finding(&report, "xz");
    assert_eq!(Some(xz.source), named("data.tar.xz").output);
    assert_eq!(Some(named("config.txt").source), xz.output);
    assert_eq!(
        artifact(&work, &report, named("config.txt").output.unwrap()),
        PAYLOAD
    );
}

#[test]
fn extracts_newc_initramfs_and_rejects_incorrect_cpio_checksums() {
    let mut archive = Vec::new();
    for (index, (name, data)) in [("config", PAYLOAD), ("TRAILER!!!", b"".as_slice())]
        .into_iter()
        .enumerate()
    {
        archive.extend_from_slice(b"070702");
        let checksum: u32 = data.iter().map(|&byte| u32::from(byte)).sum();
        for field in [
            index as u32 + 1,
            0o100644,
            0,
            0,
            1,
            0,
            data.len() as u32,
            0,
            0,
            0,
            0,
            name.len() as u32 + 1,
            checksum,
        ] {
            archive.extend_from_slice(format!("{field:08x}").as_bytes());
        }
        archive.extend_from_slice(name.as_bytes());
        archive.resize((archive.len() + 1).next_multiple_of(4), 0);
        archive.extend_from_slice(data);
        archive.resize(archive.len().next_multiple_of(4), 0);
    }
    let (work, report) = analyze(&gzip(&archive), Limits::default());
    let cpio = finding(&report, "cpio");
    assert_eq!(Some(cpio.source), finding(&report, "gzip").output);
    assert_eq!(
        cpio.span,
        Some(Span {
            offset: 0,
            length: archive.len() as u64
        })
    );
    assert_eq!(cpio.status, Status::Complete);
    let entry = finding(&report, "cpio-entry");
    assert_eq!(entry.name.as_deref(), Some("config"));
    assert_eq!(artifact(&work, &report, entry.output.unwrap()), PAYLOAD);

    let data_offset = (110usize + b"config\0".len()).next_multiple_of(4);
    archive[data_offset] ^= 1;
    let (_, report) = analyze(&archive, Limits::default());
    assert_eq!(finding(&report, "cpio").status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn pax_tar_uses_extended_names_and_sizes_inside_a_carrier() {
    let prefix = b"unrelated prefix";
    let path = "directory/".repeat(12) + "example.txt";
    let mut input = prefix.to_vec();
    let attributes =
        format!("{} path={path}\n", path.len() + 10) + &format!("11 size={}\n", PAYLOAD.len());
    let mut extended = tar(b"PaxHeader", attributes.as_bytes());
    extended.truncate(extended.len() - 1024);
    extended[156] = b'x';
    tar_checksum(&mut extended[..512]);
    input.extend_from_slice(&extended);
    let mut member = tar(b"placeholder", PAYLOAD);
    member[124..136].copy_from_slice(b"00000000000\0");
    tar_checksum(&mut member[..512]);
    input.extend_from_slice(&member);
    let end = input.len();
    input.extend_from_slice(b"unrelated suffix");

    let (work, report) = analyze(&input, Limits::default());
    let archive = finding(&report, "tar");
    assert_eq!(archive.status, Status::Complete);
    assert_eq!(
        archive.span,
        Some(Span {
            offset: prefix.len() as u64,
            length: (end - prefix.len()) as u64
        })
    );
    let entry = finding(&report, "tar-entry");
    assert_eq!(entry.name.as_deref(), Some(path.as_str()));
    assert_eq!(entry.container_offset, Some(prefix.len() as u64));
    assert_eq!(artifact(&work, &report, entry.output.unwrap()), PAYLOAD);
    let (_, truncated) = analyze(&input[..end - 1], Limits::default());
    assert_eq!(finding(&truncated, "tar").status, Status::Rejected);
}

#[cfg(unix)]
#[test]
#[ignore = "requires GNU tar to write legacy and PAX sparse archives"]
fn gnu_tar_restores_sparse_bytes_long_names_and_link_targets() {
    use std::io::{Seek, SeekFrom};
    use std::os::unix::fs::symlink;

    let work = tempfile::tempdir().unwrap();
    let path = "s".repeat(120);
    let mut sparse = fs::File::create(work.path().join(&path)).unwrap();
    let mut expected = vec![0; 768 * 1024];
    for offset in (0..expected.len()).step_by(24 * 1024) {
        sparse.seek(SeekFrom::Start(offset as u64)).unwrap();
        sparse.write_all(PAYLOAD).unwrap();
        expected[offset..offset + PAYLOAD.len()].copy_from_slice(PAYLOAD);
    }
    sparse.set_len(expected.len() as u64).unwrap();
    symlink(&path, work.path().join("long-link")).unwrap();
    fs::write(work.path().join("neighbor"), b"next file").unwrap();

    for flags in [
        vec!["--format=gnu"],
        vec!["--format=pax", "--sparse-version=0.0"],
        vec!["--format=pax", "--sparse-version=0.1"],
        vec!["--format=pax", "--sparse-version=1.0"],
    ] {
        let output = Command::new("tar")
            .current_dir(work.path())
            .args(flags)
            .args(["--sparse", "-cf", "-", &path, "long-link", "neighbor"])
            .output()
            .unwrap();
        assert!(output.status.success(), "{:?}", output.stderr);
        let (work, report) = analyze(&output.stdout, Limits::default());
        assert_eq!(finding(&report, "tar").status, Status::Complete);
        let named = |name: &str| {
            report
                .findings
                .iter()
                .find(|f| f.name.as_deref() == Some(name))
                .unwrap()
        };
        assert_eq!(
            artifact(&work, &report, named(&path).output.unwrap()),
            expected
        );
        assert_eq!(
            named("long-link").link_target.as_deref(),
            Some(path.as_str())
        );
        assert_eq!(
            artifact(&work, &report, named("neighbor").output.unwrap()),
            b"next file"
        );
    }
}

#[test]
fn stored_containers_recurse_from_the_outer_member_once() {
    let (inner_zip, _) = zip(&[(b"note.txt", PAYLOAD, 8)]);
    let inner_tar = tar(b"note.txt", PAYLOAD);
    let zip_payload_offset = 30 + b"note.txt".len();
    let zip_payload_length = u32::from_le_bytes(inner_zip[18..22].try_into().unwrap()) as usize;
    for (input, inner, outer_format, outer_name, outer_data, format, inner_data, inner_size) in [
        (
            tar(b"embedded.zip", &inner_zip),
            inner_zip,
            "tar-entry",
            "embedded.zip",
            512,
            "zip-entry",
            zip_payload_offset,
            zip_payload_length,
        ),
        (
            zip(&[(b"embedded.tar", &inner_tar, 0)]).0,
            inner_tar,
            "zip-entry",
            "embedded.tar",
            30 + b"embedded.tar".len(),
            "tar-entry",
            512,
            PAYLOAD.len(),
        ),
    ] {
        let expected = [
            (outer_format, outer_name, outer_data, inner.as_slice()),
            (format, "note.txt", inner_data, PAYLOAD),
        ];
        for max_depth in 0..=2 {
            let (work, report) = analyze(
                &input,
                Limits {
                    max_depth,
                    ..Limits::default()
                },
            );
            assert_eq!(report.artifacts.len(), max_depth + 1);
            let entries: Vec<_> = report
                .findings
                .iter()
                .filter(|entry| matches!(entry.format, "tar-entry" | "zip-entry"))
                .collect();
            assert_eq!(entries.len(), max_depth);
            for (source, (entry, &(format, name, offset, bytes))) in
                entries.iter().zip(&expected).enumerate()
            {
                let length = if source == 0 { bytes.len() } else { inner_size };
                assert_eq!(entry.format, format);
                assert_eq!(entry.name.as_deref(), Some(name));
                assert_eq!(entry.status, Status::Complete);
                assert_eq!(entry.source, source);
                assert_eq!(entry.container_offset, Some(0));
                assert_eq!(
                    entry.span,
                    Some(Span {
                        offset: offset as u64,
                        length: length as u64
                    })
                );
                assert_eq!(entry.output, Some(source + 1));
                assert_eq!(report.artifacts[source + 1].depth, source + 1);
                assert_eq!(artifact(&work, &report, source + 1), bytes);
            }
            assert_eq!(
                report.decoded_bytes,
                expected[..max_depth]
                    .iter()
                    .map(|entry| entry.3.len() as u64)
                    .sum::<u64>()
            );
            assert!(report.findings.iter().any(|entry| {
                entry.source == max_depth
                    && entry.status == Status::Limited
                    && entry.detail.as_deref() == Some("recursion depth budget")
            }));
        }
    }
}

#[test]
fn decompresses_gzip_before_searching_its_visible_zip_bytes() {
    let (zip, _) = zip(&[(b"note.txt", PAYLOAD, 8)]);
    let mut gzip = GzEncoder::new(Vec::new(), Compression::none());
    gzip.write_all(&zip).unwrap();
    let input = gzip.finish().unwrap();
    assert!(memchr::memmem::find(&input, &zip).is_some());
    let (work, report) = analyze(&input, Limits::default());
    assert_eq!(artifact(&work, &report, 1), zip);
    assert_eq!(artifact(&work, &report, 2), PAYLOAD);
    assert_eq!(finding(&report, "gzip").output, Some(1));
    assert_eq!(finding(&report, "zip-entry").source, 1);
    assert_eq!(
        report
            .findings
            .iter()
            .filter(|item| item.format == "zip-entry")
            .count(),
        1
    );
    assert_eq!(report.decoded_bytes, (zip.len() + PAYLOAD.len()) as u64);
    assert_eq!(report.artifacts[2].depth, 2);
}

#[test]
fn incomplete_zip_marker_leaves_the_candidate_budget_for_gzip() {
    let mut input = gzip(PAYLOAD);
    input.extend_from_slice(b"PK\x05\x06");
    let (work, report) = analyze(
        &input,
        Limits {
            max_candidates: 1,
            ..Limits::default()
        },
    );
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);
    assert!(report.findings.iter().all(|f| f.status != Status::Limited));
}

#[test]
fn invalid_full_zip_end_record_is_rejected_before_the_candidate_budget() {
    let mut input = gzip(PAYLOAD);
    let mut end = [0; 22];
    end[..4].copy_from_slice(b"PK\x05\x06");
    put16(&mut end, 8, 2);
    put16(&mut end, 10, 2);
    put32(&mut end, 12, 1);
    input.extend(end);
    let (work, report) = analyze(
        &input,
        Limits {
            max_candidates: 1,
            ..Limits::default()
        },
    );
    assert_eq!(finding(&report, "zip").status, Status::Rejected);
    assert_eq!(finding(&report, "gzip").status, Status::Complete);
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);
    assert!(
        report
            .findings
            .iter()
            .all(|item| item.status != Status::Limited)
    );
}

#[test]
fn discovers_gzip_across_scan_blocks_and_stops_at_member_boundary() {
    let blob = gzip(PAYLOAD);
    let offset = 64 * 1024 - 1;
    let mut input = vec![0xa5; offset];
    input.extend(&blob);
    input.extend_from_slice(b"trailing data");
    let (work, report) = analyze(&input, Limits::default());
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);
    assert_eq!(
        finding(&report, "gzip").span,
        Some(Span {
            offset: offset as u64,
            length: blob.len() as u64
        })
    );
}

#[test]
fn extracts_the_second_jpeg_after_the_first_image_end() {
    let first = jpeg(2, b"an early \xff\xd9 inside a comment");
    let second = jpeg(3, b"");
    let mut album = first.clone();
    album.extend(&second);
    album.extend(b"trailing bytes");

    let (work, report) = analyze(&album, Limits::default());
    let frames: Vec<_> = report
        .findings
        .iter()
        .filter(|f| f.source == 0 && f.format == "jpeg")
        .collect();
    assert_eq!(frames.len(), 2);
    assert_eq!(frames[0].status, Status::Complete);
    assert_eq!(
        frames[0].span,
        Some(Span {
            offset: 0,
            length: first.len() as u64
        })
    );
    assert_eq!(frames[0].output, None);
    assert_eq!(frames[1].status, Status::Complete);
    assert_eq!(
        frames[1].span,
        Some(Span {
            offset: first.len() as u64,
            length: second.len() as u64
        })
    );
    assert_eq!(frames[1].jpeg.as_ref().unwrap().width, 3);
    assert_eq!(report.artifacts[1].path.as_deref(), Some("000001.jpg"));
    assert_eq!(artifact(&work, &report, frames[1].output.unwrap()), second);
}

#[test]
fn extracts_embedded_jpeg_across_a_scan_boundary_and_honors_limits() {
    let image = jpeg(3, b"");
    let offset = 64 * 1024 - 1;
    let mut input = vec![0xa5; offset];
    input.extend(&image);
    let (work, report) = analyze(&input, Limits::default());
    assert_eq!(finding(&report, "jpeg").span.unwrap().offset, offset as u64);
    assert_eq!(artifact(&work, &report, 1), image);

    for limits in [
        Limits {
            max_decoder_input_bytes: image.len() as u64 - 1,
            ..Limits::default()
        },
        Limits {
            max_output_bytes: image.len() as u64 - 1,
            ..Limits::default()
        },
    ] {
        let (_, report) = analyze(&input, limits);
        assert_eq!(finding(&report, "jpeg").status, Status::Limited);
        assert_eq!(report.artifacts.len(), 1);
    }
}

#[test]
fn jpeg_scanning_ignores_suffixes_of_an_intact_image() {
    let primary = jpeg(3, b"");
    let tiny_exif = b"Exif\0\0II*\0\x08\0\0\0\0\0\0\0\0\0";
    let mut thumbnail = vec![0xff, 0xd8];
    jpeg_segment(&mut thumbnail, 0xe0, b"JFIF\0");
    thumbnail.extend_from_slice(&jpeg(2, b"")[2..]);
    let mut damaged = thumbnail.clone();
    damaged[..2].copy_from_slice(b"??");
    let mut input = vec![0xff, 0xd8];
    jpeg_segment(&mut input, 0xe0, b"JFIF\0");
    jpeg_segment(&mut input, 0xe1, tiny_exif);
    let offset = (input.len() + 4) as u64;
    jpeg_segment(&mut input, 0xe2, &damaged);
    jpeg_segment(&mut input, 0xe3, b"\xff\xd8");
    input.extend_from_slice(&primary[2..]);

    let (work, report) = analyze(&input, Limits::default());
    assert_eq!(report.artifacts.len(), 2);
    let recovered: Vec<_> = report
        .findings
        .iter()
        .filter(|f| f.format == "image-signature-repair")
        .collect();
    assert_eq!(recovered.len(), 1);
    assert_eq!(recovered[0].source, 0);
    assert_eq!(recovered[0].status, Status::Complete);
    assert_eq!(
        recovered[0].span,
        Some(Span {
            offset,
            length: thumbnail.len() as u64
        })
    );
    assert_eq!(
        artifact(&work, &report, recovered[0].output.unwrap()),
        thumbnail
    );
}

#[test]
fn rejects_truncated_jpegs_and_unframed_marker_pairs() {
    let image = jpeg(3, b"");
    for candidate in [&image[..image.len() - 2], b"\xff\xd8\xff\xd9".as_slice()] {
        let mut input = b"binary prefix".to_vec();
        input.extend(candidate);
        let (_, report) = analyze(&input, Limits::default());
        assert_eq!(finding(&report, "jpeg").status, Status::Rejected);
        assert_eq!(report.artifacts.len(), 1);
    }
}

#[test]
fn weak_image_signatures_do_not_use_the_candidate_budget_without_plausible_headers() {
    let mut icon_like = [0; 22];
    icon_like[2] = 1;
    icon_like[4] = 1;
    icon_like[10] = 67;
    icon_like[14] = 32;
    icon_like[18] = 22;
    let image = jpeg(3, b"");
    let mut input = b"BM".repeat(100);
    input.extend(icon_like);
    input.extend(&image);
    let (work, report) = analyze(
        &input,
        Limits {
            max_candidates: 2,
            ..Limits::default()
        },
    );
    assert!(
        report
            .findings
            .iter()
            .all(|finding| finding.format == "jpeg")
    );
    assert_eq!(artifact(&work, &report, 1), image);
}

#[test]
fn validates_exif_thumbnail_offsets_and_infers_supported_image_signatures() {
    let thumbnail = jpeg(2, b"thumbnail");
    let primary = jpeg(3, b"primary");
    let mut exif = b"Exif\0\0II*\0\x08\0\0\0\0\0\x0e\0\0\0\x02\0".to_vec();
    for (tag, value) in [(0x201u16, 44u32), (0x202, thumbnail.len() as u32)] {
        exif.extend(tag.to_le_bytes());
        exif.extend(4u16.to_le_bytes());
        exif.extend(1u32.to_le_bytes());
        exif.extend(value.to_le_bytes());
    }
    exif.extend([0; 4]);
    exif.extend(&thumbnail);
    let mut compound = vec![0xff, 0xd8, 0xff, 0xe1];
    compound.extend((exif.len() as u16 + 2).to_be_bytes());
    compound.extend(exif);
    compound.extend(&primary[2..]);
    let (work, report) = analyze(&compound, Limits::default());
    let extracted = finding(&report, "exif-thumbnail");
    assert_eq!(extracted.status, Status::Complete);
    assert_eq!(extracted.source, 0);
    assert_eq!(extracted.container_offset, Some(0));
    assert_eq!(
        extracted.span,
        Some(Span {
            offset: 6 + 6 + 44,
            length: thumbnail.len() as u64
        })
    );
    assert_eq!(
        artifact(&work, &report, extracted.output.unwrap()),
        thumbnail
    );

    let mut broken = compound.clone();
    broken[..2].copy_from_slice(b"??");
    let (work, report) = analyze(&broken, Limits::default());
    let repaired = self::finding(&report, "image-signature-repair");
    assert_eq!(repaired.status, Status::Complete);
    assert_eq!(artifact(&work, &report, repaired.output.unwrap()), compound);
}

#[test]
fn decodes_png_metadata_and_data_after_validated_scanlines() {
    let compressed = zlib(PAYLOAD);
    let mut metadata = b"payload\0\0".to_vec();
    metadata.extend(&compressed);
    let mut scanline = b"\0\x10\x20\x30".to_vec();
    let extra = b"decoded IDAT trailer";
    scanline.extend(extra);
    let mut idat = zlib(&scanline);
    let tail = b"raw IDAT trailer";
    idat.extend(tail);
    let mut input = png(1, 1, &idat);
    let mut chunk = Vec::new();
    png_chunk(&mut chunk, b"zTXt", &metadata);
    input.splice(33..33, chunk);

    let (work, report) = analyze_stego(&input);
    let meta = finding(&report, "png-metadata");
    assert_eq!(meta.status, Status::Complete);
    assert_eq!(meta.source, 0);
    assert_eq!(meta.container_offset, Some(0));
    assert_eq!(
        meta.span,
        Some(Span {
            offset: 33 + 8 + 9,
            length: compressed.len() as u64
        })
    );
    assert_eq!(artifact(&work, &report, meta.output.unwrap()), PAYLOAD);
    let tails = report
        .findings
        .iter()
        .filter(|item| item.format == "png-idat-extra")
        .collect::<Vec<_>>();
    assert_eq!(tails.len(), 2);
    assert_eq!(artifact(&work, &report, tails[0].output.unwrap()), extra);
    assert_eq!(artifact(&work, &report, tails[1].output.unwrap()), tail);

    let mut broken = input.clone();
    broken[..8].fill(b'?');
    let mut carrier = b"binary prefix".to_vec();
    let offset = carrier.len() as u64;
    carrier.extend(&broken);
    carrier.extend(b"unrelated suffix");
    let (work, report) = analyze(&carrier, Limits::default());
    let fixed = finding(&report, "image-signature-repair");
    assert_eq!(fixed.repair.as_ref().unwrap().offset, offset);
    assert_eq!(artifact(&work, &report, fixed.output.unwrap()), input);
    broken[29] ^= 1;
    let (_, report) = analyze(&broken, Limits::default());
    assert_eq!(
        finding(&report, "image-signature-repair").status,
        Status::Rejected
    );
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn validates_lsb_payloads_and_keeps_text_hints_out_of_artifacts() {
    let compressed = gzip(PAYLOAD);
    let (work, report) = analyze_stego(&lsb_png(&compressed));
    let payload = finding(&report, "stego-payload");
    assert_eq!(payload.status, Status::Complete);
    let transform = payload.stego.as_ref().unwrap();
    assert_eq!(
        (transform.channels, transform.order, transform.bit_plane),
        ("R", "rows", 0)
    );
    assert_eq!(
        artifact(&work, &report, payload.output.unwrap()),
        compressed
    );
    assert!(
        report
            .findings
            .iter()
            .any(|entry| entry.format == "gzip" && entry.output.is_some())
    );

    let (work, report) = analyze_stego(&lsb_png_after(3, &compressed));
    let shifted = finding(&report, "stego-payload");
    assert_eq!(shifted.stego.as_ref().unwrap().skip_bits, 3);
    assert_eq!(
        artifact(&work, &report, shifted.output.unwrap()),
        compressed
    );

    let text = b"This is a readable prefix without a verifiable file format.";
    let (_, report) = analyze_stego(&lsb_png(text));
    let hint = finding(&report, "stego-hint");
    assert_eq!(hint.status, Status::Heuristic);
    assert_eq!(
        hint.detail.as_deref(),
        Some(std::str::from_utf8(text).unwrap())
    );
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn clean_stego_projections_respect_scan_budget() {
    let input = png(256, 256, &zlib(&vec![0; 256 * (1 + 3 * 256)]));
    let (_, report) = analyze_stego(&input);
    assert_eq!(report.artifacts.len(), 1);
    assert!(report.scanned_bytes < 32 * 1024 * 1024);
}

#[test]
fn recovers_a_verified_stream_from_jpeg_ac_coefficients() {
    let compressed = gzip(PAYLOAD);
    let image = jpeg_ac_fixture(&compressed);
    let (work, report) = analyze_stego(&image);
    let found = finding(&report, "stego-payload");
    let transform = found.stego.as_ref().unwrap();
    assert_eq!(transform.method, "jpeg-nonzero-ac-lsb");
    assert_eq!(transform.channels, "component-1");
    assert_eq!(artifact(&work, &report, found.output.unwrap()), compressed);
}

#[test]
fn new_streams_preserve_exact_boundaries_and_enforce_budgets() {
    let first = PAYLOAD.repeat(5000);
    let second = b"a separate member";
    for (format, encode) in [
        ("xz", xz as fn(&[u8]) -> Vec<u8>),
        ("bzip2", bzip2),
        ("zstd", zstd),
        ("lz4", lz4),
    ] {
        let frame = encode(&first);
        let last = encode(second);
        let offset = 64 * 1024 - 1;
        let mut input = vec![0xa5; offset];
        input.extend(&frame);
        input.extend(&last);
        input.extend(b"trailing bytes");
        let (work, report) = analyze(&input, Limits::default());
        assert_eq!(artifact(&work, &report, 1), first, "{format}");
        assert_eq!(artifact(&work, &report, 2), second, "{format}");
        let spans: Vec<_> = report
            .findings
            .iter()
            .filter(|f| f.source == 0 && f.format == format)
            .filter_map(|f| f.span)
            .collect();
        assert_eq!(
            spans,
            [
                Span {
                    offset: offset as u64,
                    length: frame.len() as u64
                },
                Span {
                    offset: (offset + frame.len()) as u64,
                    length: last.len() as u64
                },
            ],
            "{format}"
        );
        let (_, report) = analyze(
            &frame,
            Limits {
                max_output_bytes: 4096,
                ..Limits::default()
            },
        );
        assert_eq!(finding(&report, format).status, Status::Limited, "{format}");
        assert_eq!(report.artifacts.len(), 1, "{format}");
    }
}

#[test]
fn new_streams_reject_truncation_and_checksum_corruption() {
    for (format, mut frame, checksum_from_end) in [
        ("xz", xz(PAYLOAD), 12),
        ("bzip2", bzip2(PAYLOAD), 2),
        ("zstd", zstd(PAYLOAD), 1),
        ("lz4", lz4(PAYLOAD), 1),
    ] {
        let (_, report) = analyze(&frame[..frame.len() - 5], Limits::default());
        assert_eq!(
            finding(&report, format).status,
            Status::Rejected,
            "{format}"
        );
        assert_eq!(report.artifacts.len(), 1, "{format}");
        let index = frame.len() - checksum_from_end;
        frame[index] ^= 1;
        let (_, report) = analyze(&frame, Limits::default());
        assert_eq!(
            finding(&report, format).status,
            Status::Rejected,
            "{format}"
        );
        assert_eq!(report.artifacts.len(), 1, "{format}");
    }
}

#[test]
fn inno_loader_checks_the_crc_and_extent_before_external_decoding() {
    let mut binary = pe();
    let optional = 0x98;
    let section = optional + 240;
    put32(&mut binary, section + 12, 0x1000);
    put32(&mut binary, optional + 108, 3);
    put32(&mut binary, optional + 128, 0x1000);
    put32(&mut binary, optional + 132, 256);
    let resources = &mut binary[512..];
    resources[0] = 0;
    for (node, id, destination) in [
        (0, 10, 0x8000_0018),
        (24, 11111, 0x8000_0030),
        (48, 1033, 72),
    ] {
        put16(resources, node + 14, 1);
        put32(resources, node + 16, id);
        put32(resources, node + 20, destination);
    }
    put32(resources, 72, 0x1080);
    put32(resources, 76, 44);
    let loader = &mut resources[128..172];
    loader[..12].copy_from_slice(b"nS5W7dT\x83\xaa\x1b\x0fj");
    put32(loader, 12, 1);
    put32(loader, 16, 1200);
    put32(loader, 20, 1064);
    put32(loader, 32, 1080);
    put32(loader, 36, 1024);
    let crc = crc32fast::hash(&loader[..40]);
    put32(loader, 40, crc);
    binary.resize(1300, 0);
    let setup = tempfile::tempdir().unwrap();
    let input = setup.path().join("input.exe");
    fs::write(&input, &binary).unwrap();
    let report = unpaxer::run_with_options(
        &input,
        &setup.path().join("out"),
        Limits::default(),
        Options { native_only: true },
    )
    .unwrap();
    let inno = finding(&report, "inno");
    assert_eq!(inno.status, Status::Unsupported);
    assert_eq!(
        inno.span,
        Some(Span {
            offset: 0,
            length: 1200
        })
    );
    binary[680] ^= 1;
    let (_, report) = analyze(&binary, Limits::default());
    assert_eq!(finding(&report, "inno").status, Status::Rejected);
    assert!(
        report
            .findings
            .iter()
            .all(|finding| finding.format != "inno-entry")
    );
}

#[test]
fn mime_parts_preserve_encoded_spans_and_decoded_bytes() {
    let first = b"Ynl0ZXMKAEE=";
    let second = b"test=00=FF=0A";
    let mut message = b"Subject: test\r\nMIME-Version: 1.0\r\nContent-Type: multipart/related;\r\n boundary=\"boundary\"\r\n\r\n--boundary\r\nContent-Type: application/octet-stream\r\nContent-Disposition: attachment; filename*=UTF-8''hello%20world.bin\r\nContent-Transfer-Encoding: base64\r\n\r\n".to_vec();
    let first_offset = message.len();
    message.extend_from_slice(first);
    message.extend_from_slice(b"\r\n--boundary\r\nContent-Type: application/octet-stream\r\nContent-Location: sample.dat\r\nContent-Transfer-Encoding: quoted-printable\r\n\r\n");
    let second_offset = message.len();
    message.extend_from_slice(second);
    message.extend_from_slice(b"\r\n--boundary--\r\n");
    let end = message.len();
    message.extend_from_slice(b"unrelated suffix");
    let (work, report) = analyze(&message, Limits::default());
    let parent = finding(&report, "mime");
    assert_eq!(parent.status, Status::Complete, "{:?}", report.findings);
    assert_eq!(
        parent.span,
        Some(Span {
            offset: 0,
            length: end as u64
        })
    );
    assert_eq!(
        report
            .findings
            .iter()
            .filter(|finding| finding.format == "mime")
            .count(),
        1
    );
    let actual: Vec<_> = report
        .findings
        .iter()
        .filter(|finding| finding.format == "mime-part")
        .collect();
    for (item, (name, offset, encoded, expected)) in actual.into_iter().zip([
        (
            "hello world.bin",
            first_offset,
            first.as_slice(),
            b"bytes\n\0A".as_slice(),
        ),
        (
            "sample.dat",
            second_offset,
            second.as_slice(),
            b"test\0\xff\n".as_slice(),
        ),
    ]) {
        assert_eq!(item.name.as_deref(), Some(name));
        assert_eq!(
            item.span,
            Some(Span {
                offset: offset as u64,
                length: encoded.len() as u64
            })
        );
        assert_eq!(item.container_offset, Some(0));
        assert_eq!(artifact(&work, &report, item.output.unwrap()), expected);
    }
    assert_eq!(report.artifacts.len(), 3);
    message[first_offset] = b'?';
    let (_, report) = analyze(&message, Limits::default());
    assert_eq!(finding(&report, "mime").status, Status::Partial);
    assert_eq!(finding(&report, "mime-part").status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 2);
    let (_, report) = analyze(&message[..end - 4], Limits::default());
    assert_eq!(finding(&report, "mime").status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
#[ignore = "requires the reference lzop encoder"]
fn lzop_checks_blocks_and_extracts_embedded_members() {
    let setup = tempfile::tempdir().unwrap();
    let original = setup.path().join("payload");
    let payload = PAYLOAD.repeat(27_500);
    fs::write(&original, &payload).unwrap();
    for method in ["-1", "-9"] {
        let encoded = Command::new("lzop")
            .args([method, "-c"])
            .arg(&original)
            .output()
            .unwrap();
        assert!(encoded.status.success(), "{:?}", encoded.stderr);
        let mut carrier = b"prefix".to_vec();
        carrier.extend_from_slice(&encoded.stdout);
        carrier.extend_from_slice(b"suffix");
        let (work, report) = analyze(&carrier, Limits::default());
        let found = finding(&report, "lzop");
        assert_eq!(found.status, Status::Complete, "{:?}", found.detail);
        assert_eq!(
            found.span,
            Some(Span {
                offset: 6,
                length: encoded.stdout.len() as u64
            })
        );
        assert_eq!(artifact(&work, &report, found.output.unwrap()), payload);
        carrier[6 + encoded.stdout.len() - 5] ^= 1;
        let (_, report) = analyze(&carrier, Limits::default());
        assert_eq!(finding(&report, "lzop").status, Status::Rejected);
    }
}

#[test]
fn zstd_seek_table_joins_verified_frames_and_falls_back_on_bad_checksums() {
    let mut input = b"prefix".to_vec();
    let offset = input.len() as u64;
    let chunks = [
        PAYLOAD,
        &[][..],
        b"additional uncompressed content".as_slice(),
    ];
    let mut records = Vec::new();
    let hashes = chunks.map(|data| twox_hash::XxHash64::oneshot(0, data) as u32);
    for (index, data) in chunks.into_iter().enumerate() {
        let frame = if index == 1 {
            b"\x50\x2a\x4d\x18\x04\0\0\0skip".to_vec()
        } else {
            zstd(data)
        };
        records.push((frame.len() as u32, data.len() as u32));
        input.extend(frame);
    }
    let index = input.len();
    input.extend_from_slice(b"\x5e\x2a\x4d\x18");
    input.extend_from_slice(&(records.len() as u32 * 12 + 9).to_le_bytes());
    for ((length, size), hash) in records.into_iter().zip(hashes) {
        input.extend(length.to_le_bytes());
        input.extend(size.to_le_bytes());
        input.extend(hash.to_le_bytes());
    }
    input.extend_from_slice(b"\x03\0\0\0\x80\xb1\xea\x92\x8f");
    let length = input.len() as u64 - offset;
    input.extend_from_slice(b"suffix");
    let (work, report) = analyze(&input, Limits::default());
    let found = finding(&report, "zstd-seekable");
    assert_eq!(found.span, Some(Span { offset, length }));
    assert_eq!(
        artifact(&work, &report, found.output.unwrap()),
        chunks.concat()
    );
    assert_eq!(report.artifacts.len(), 2);
    input[index + 16] ^= 1;
    let (work, report) = analyze(&input, Limits::default());
    assert_eq!(finding(&report, "zstd-seekable").status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 3);
    for (index, data) in chunks
        .into_iter()
        .filter(|data| !data.is_empty())
        .enumerate()
    {
        assert_eq!(artifact(&work, &report, index + 1), data);
    }
}

#[test]
fn photoshop_carves_raw_rle_and_zip_composites_and_checks_truncation() {
    let pixels = b"abcd";
    for (large, method) in [(false, 0u16), (false, 1), (true, 1), (false, 2), (true, 3)] {
        let mut image = b"8BPS\0\x01\0\0\0\0\0\0\0\x01".to_vec();
        if large {
            image[5] = 2;
        }
        image.extend_from_slice(&1u32.to_be_bytes());
        image.extend_from_slice(&4u32.to_be_bytes());
        image.extend_from_slice(b"\0\x08\0\x01");
        image.extend_from_slice(if large { &[0; 16][..] } else { &[0; 12][..] });
        image.extend_from_slice(&method.to_be_bytes());
        match method {
            0 => image.extend_from_slice(pixels),
            1 => {
                image.extend_from_slice(if large { b"\0\0\0\x05" } else { b"\0\x05" });
                image.push(3);
                image.extend_from_slice(pixels);
            }
            _ => image.extend(zlib(pixels)),
        }
        let mut carrier = b"prefix".to_vec();
        carrier.extend_from_slice(&image);
        carrier.extend_from_slice(b"suffix");
        let format = if large { "psb" } else { "psd" };
        let (work, report) = analyze(&carrier, Limits::default());
        let found = finding(&report, format);
        assert_eq!(
            found.span,
            Some(Span {
                offset: 6,
                length: image.len() as u64
            })
        );
        assert_eq!(artifact(&work, &report, found.output.unwrap()), image);
        let (_, report) = analyze(&image[..image.len() - 1], Limits::default());
        assert_eq!(finding(&report, "psd").status, Status::Rejected);
    }
}

#[test]
#[ignore = "requires cjxl to build independent JPEG XL fixtures"]
fn jpegxl_checks_raw_boxed_and_split_codestream_extents() {
    let setup = tempfile::tempdir().unwrap();
    let mut pgm = b"P5\n64 64\n255\n".to_vec();
    pgm.extend((0..4096).map(|index| (index ^ (index >> 6)) as u8));
    fs::write(setup.path().join("image.pgm"), pgm).unwrap();
    for (name, container) in [("raw.jxl", "--container=0"), ("boxed.jxl", "--container=1")] {
        let command = Command::new("cjxl")
            .current_dir(setup.path())
            .args([
                "image.pgm",
                name,
                container,
                "-d",
                "0",
                "-e",
                "2",
                "--num_threads=1",
            ])
            .output()
            .unwrap();
        assert!(command.status.success(), "{:?}", command.stderr);
    }
    let raw = fs::read(setup.path().join("raw.jxl")).unwrap();
    let boxed = fs::read(setup.path().join("boxed.jxl")).unwrap();
    assert_eq!(&raw[..2], b"\xff\x0a");
    let mut split = boxed[..32].to_vec();
    for (index, part) in [(0u32, &raw[..20]), (1 | 0x8000_0000, &raw[20..])] {
        split.extend_from_slice(&(part.len() as u32 + 12).to_be_bytes());
        split.extend_from_slice(b"jxlp");
        split.extend_from_slice(&index.to_be_bytes());
        split.extend_from_slice(part);
    }
    for (image, offset) in [(raw, 0), (boxed, 6), (split, 6)] {
        let mut input = b"prefix"[..offset].to_vec();
        input.extend_from_slice(&image);
        input.extend_from_slice(b"suffix data");
        let (work, report) = analyze(&input, Limits::default());
        let found = finding(&report, "jxl");
        assert_eq!(found.status, Status::Complete, "{:?}", found.detail);
        assert_eq!(
            found.span,
            Some(Span {
                offset: offset as u64,
                length: image.len() as u64
            })
        );
        if offset != 0 {
            assert_eq!(artifact(&work, &report, found.output.unwrap()), image);
        }
        let (_, report) = analyze(&image[..image.len() - 1], Limits::default());
        assert_eq!(finding(&report, "jxl").status, Status::Rejected);
    }
}

#[test]
#[ignore = "requires OpenJPEG to generate independent JP2 and J2K fixtures"]
fn jpeg2000_carves_boxed_and_multitile_codestreams() {
    let setup = tempfile::tempdir().unwrap();
    let mut pgm = b"P5\n64 64\n255\n".to_vec();
    pgm.extend((0..4096).map(|index| (index ^ (index >> 6)) as u8));
    fs::write(setup.path().join("image.pgm"), pgm).unwrap();
    for (name, kind) in [("image.jp2", "jp2"), ("image.j2k", "j2k")] {
        let command = Command::new("opj_compress")
            .current_dir(setup.path())
            .args(["-i", "image.pgm", "-o", name, "-n", "4", "-t", "32,32"])
            .output()
            .unwrap();
        assert!(command.status.success(), "{:?}", command.stderr);
        let image = fs::read(setup.path().join(name)).unwrap();
        let mut input = b"prefix".to_vec();
        input.extend_from_slice(&image);
        input.extend_from_slice(b"suffix");
        let (work, report) = analyze(&input, Limits::default());
        let item = finding(&report, kind);
        assert_eq!(item.status, Status::Complete, "{:?}", item.detail);
        assert_eq!(
            item.span,
            Some(Span {
                offset: 6,
                length: image.len() as u64
            })
        );
        assert_eq!(artifact(&work, &report, item.output.unwrap()), image);
        let (_, report) = analyze(&image[..image.len() - 1], Limits::default());
        assert_eq!(finding(&report, kind).status, Status::Rejected);
    }
}

#[test]
fn bigtiff_and_dng_use_verified_64_bit_image_ranges() {
    for dng in [false, true] {
        let count = if dng { 5 } else { 4 };
        let mut image = vec![0; 140];
        image[..8].copy_from_slice(b"II+\0\x08\0\0\0");
        image[8..16].copy_from_slice(&16u64.to_le_bytes());
        image[16..24].copy_from_slice(&(count as u64).to_le_bytes());
        for (index, (tag, kind, value)) in
            [(256, 4, 2u64), (257, 4, 2), (273, 16, 136), (279, 16, 4)]
                .into_iter()
                .enumerate()
        {
            let position = 24 + index * 20;
            put16(&mut image, position, tag);
            put16(&mut image, position + 2, kind);
            image[position + 4..position + 12].copy_from_slice(&1u64.to_le_bytes());
            image[position + 12..position + 20].copy_from_slice(&value.to_le_bytes());
        }
        if dng {
            put16(&mut image, 104, 50706);
            put16(&mut image, 106, 1);
            image[108..116].copy_from_slice(&4u64.to_le_bytes());
            image[116..120].copy_from_slice(&[1, 7, 1, 0]);
        }
        image[136..].copy_from_slice(&[0x20, 0x40, 0x60, 0x80]);
        let mut input = b"prefix".to_vec();
        let offset = input.len() as u64;
        input.extend_from_slice(&image);
        input.extend_from_slice(b"suffix");
        let (work, report) = analyze(&input, Limits::default());
        let format = if dng { "dng" } else { "bigtiff" };
        let recovered = finding(&report, format);
        assert_eq!(
            recovered.span,
            Some(Span {
                offset,
                length: image.len() as u64
            })
        );
        assert_eq!(artifact(&work, &report, recovered.output.unwrap()), image);
        let end = image.len();
        image[76..84].copy_from_slice(&u64::MAX.to_le_bytes());
        let (_, report) = analyze(&image[..end], Limits::default());
        assert_eq!(finding(&report, "bigtiff").status, Status::Rejected);
    }
}

#[test]
#[ignore = "requires Clang and llvm-lipo to produce independent Mach-O binaries"]
fn macho_universal_extracts_exact_architecture_slices_in_order() {
    let setup = tempfile::tempdir().unwrap();
    fs::write(
        setup.path().join("example.c"),
        b"int sample(void) { return 42; }\n",
    )
    .unwrap();
    let tool = |program, args: &[&str]| {
        let command = Command::new(program)
            .current_dir(setup.path())
            .args(args)
            .output()
            .unwrap();
        assert!(command.status.success(), "{program}: {:?}", command.stderr);
    };
    tool(
        "clang",
        &[
            "--target=x86_64-apple-macos11",
            "-c",
            "example.c",
            "-o",
            "x64.o",
        ],
    );
    tool(
        "clang",
        &[
            "--target=arm64-apple-macos11",
            "-c",
            "example.c",
            "-o",
            "arm.o",
        ],
    );
    tool(
        "llvm-lipo",
        &["-create", "x64.o", "arm.o", "-output", "universal.o"],
    );
    let data = fs::read(setup.path().join("universal.o")).unwrap();
    let mut input = b"prefix".to_vec();
    input.extend_from_slice(&data);
    input.extend_from_slice(b"suffix");
    let (work, report) = analyze(&input, Limits::default());
    let parent = finding(&report, "macho-fat");
    assert_eq!(parent.status, Status::Complete, "{:?}", report.findings);
    assert_eq!(
        parent.span,
        Some(Span {
            offset: 6,
            length: data.len() as u64
        })
    );
    let slices: Vec<_> = report
        .findings
        .iter()
        .filter(|finding| finding.format == "macho-slice")
        .collect();
    assert_eq!(slices.len(), 2);
    assert_eq!(report.artifacts.len(), 3);
    for (slice, file) in slices.iter().zip(["x64.o", "arm.o"]) {
        let expected = fs::read(setup.path().join(file)).unwrap();
        assert_eq!(slice.container_offset, Some(6));
        assert_eq!(slice.span.unwrap().length, expected.len() as u64);
        assert_eq!(artifact(&work, &report, slice.output.unwrap()), expected);
    }
    let second_offset = input[42..46].to_vec();
    input[22..26].copy_from_slice(&second_offset);
    let (_, report) = analyze(&input, Limits::default());
    assert_eq!(finding(&report, "macho-fat").status, Status::Rejected);
}

#[test]
fn embedded_pe_and_elf_are_carved_at_validated_file_boundaries() {
    let mut pe = pe();
    put32(&mut pe, 0x98 + 108, 5);
    put32(&mut pe, 0x98 + 144, 1024);
    put32(&mut pe, 0x98 + 148, 16);
    pe.extend_from_slice(b"\x10\0\0\0\0\x02\x02\0testcert");

    let mut elf = vec![0; 360];
    elf[..7].copy_from_slice(b"\x7fELF\x02\x01\x01");
    put16(&mut elf, 16, 2);
    put16(&mut elf, 18, 62);
    put32(&mut elf, 20, 1);
    put32(&mut elf, 32, 64);
    put32(&mut elf, 40, 224);
    put16(&mut elf, 52, 64);
    put16(&mut elf, 54, 56);
    put16(&mut elf, 56, 1);
    put16(&mut elf, 58, 64);
    put16(&mut elf, 60, 2);
    put32(&mut elf, 64, 1);
    put32(&mut elf, 96, 160);
    put32(&mut elf, 104, 160);
    put32(&mut elf, 224 + 64 + 4, 1);
    put32(&mut elf, 224 + 64 + 24, 352);
    put32(&mut elf, 224 + 64 + 32, 8);
    elf[352..].copy_from_slice(b"sectdata");

    for (format, binary) in [("embedded-pe", pe), ("embedded-elf", elf)] {
        let mut input = b"some unaligned prefix".to_vec();
        let offset = input.len() as u64;
        input.extend_from_slice(&binary);
        input.extend_from_slice(b"unrelated trailer");
        let (work, report) = analyze(&input, Limits::default());
        let found = finding(&report, format);
        assert_eq!(found.status, Status::Complete, "{:?}", found.detail);
        assert_eq!(
            found.span,
            Some(Span {
                offset,
                length: binary.len() as u64
            })
        );
        assert_eq!(artifact(&work, &report, found.output.unwrap()), binary);
        assert_eq!(
            report
                .findings
                .iter()
                .filter(|finding| finding.format == format)
                .count(),
            1
        );
        let (_, report) = analyze(
            &input[..offset as usize + binary.len() - 9],
            Limits::default(),
        );
        assert_eq!(finding(&report, format).status, Status::Rejected);
        assert_eq!(report.artifacts.len(), 1);
    }
}

#[test]
fn pe_resources_preserve_names_languages_and_payload_ranges() {
    let mut binary = pe();
    let optional = 0x98;
    let section = optional + 240;
    binary[section..section + 5].copy_from_slice(b".rsrc");
    put32(&mut binary, section + 12, 0x1000);
    put32(&mut binary, optional + 108, 3);
    put32(&mut binary, optional + 128, 0x1000);
    put32(&mut binary, optional + 132, 256);
    let resources = &mut binary[512..];
    resources[0] = 0;
    put16(resources, 14, 1);
    put32(resources, 16, 10);
    put32(resources, 20, 0x8000_0018);
    put16(resources, 36, 1);
    put32(resources, 40, 0x8000_0058);
    put32(resources, 44, 0x8000_0030);
    put16(resources, 62, 1);
    put32(resources, 64, 1033);
    put32(resources, 68, 72);
    put32(resources, 72, 0x1080);
    put32(resources, 76, PAYLOAD.len() as u32);
    put16(resources, 88, 4);
    for (index, unit) in "Test".encode_utf16().enumerate() {
        put16(resources, 90 + index * 2, unit);
    }
    resources[128..128 + PAYLOAD.len()].copy_from_slice(PAYLOAD);
    let (work, report) = analyze(&binary, Limits::default());
    assert_eq!(finding(&report, "pe-resources").status, Status::Complete);
    let found = finding(&report, "pe-resource");
    assert_eq!(found.name.as_deref(), Some("10/Test/1033"));
    assert_eq!(found.container_offset, Some(512));
    assert_eq!(
        found.span,
        Some(Span {
            offset: 640,
            length: PAYLOAD.len() as u64
        })
    );
    assert_eq!(artifact(&work, &report, found.output.unwrap()), PAYLOAD);
    let mut invalid = binary.clone();
    put32(&mut invalid, 512 + 72, 0x1200);
    let (_, report) = analyze(&invalid, Limits::default());
    assert_eq!(finding(&report, "pe-resources").status, Status::Partial);
    assert_eq!(finding(&report, "pe-resource").status, Status::Rejected);
    put32(&mut binary, 512 + 20, 0x8000_0000);
    let (_, report) = analyze(&binary, Limits::default());
    assert_eq!(finding(&report, "pe-resources").status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
#[cfg(target_os = "linux")]
#[ignore = "requires makensis, 7-Zip and Bubblewrap"]
fn nsis_extracts_solid_and_non_solid_archives_from_the_embedded_header() {
    let setup = tempfile::tempdir().unwrap();
    fs::write(setup.path().join("payload.txt"), PAYLOAD).unwrap();
    for (name, compressor) in [
        ("solid", "/SOLID lzma"),
        ("deflate", "zlib"),
        ("bz", "bzip2"),
    ] {
        let script = format!(
            r#"OutFile "{name}.exe"
Name "UNpaXer test"
SilentInstall silent
SetCompressor {compressor}
Section
SetOutPath "$INSTDIR\test"
File "payload.txt"
SectionEnd
"#
        );
        fs::write(setup.path().join("sample.nsi"), script).unwrap();
        let command = Command::new("makensis")
            .current_dir(setup.path())
            .args(["-V2", "sample.nsi"])
            .output()
            .unwrap();
        assert!(command.status.success(), "{name}: {:?}", command.stderr);
        let sample = fs::read(setup.path().join(format!("{name}.exe"))).unwrap();
        let marker = b"\xef\xbe\xad\xdeNullsoftInst";
        let archive = sample
            .windows(marker.len())
            .position(|bytes| bytes == marker)
            .unwrap()
            - 4;
        let length = u64::from(u32::from_le_bytes(
            sample[archive + 24..archive + 28].try_into().unwrap(),
        ));
        let mut input = b"prefix".to_vec();
        input.extend(&sample);
        input.extend(b"trailer");
        let (work, report) = analyze(&input, Limits::default());
        let container = report
            .findings
            .iter()
            .find(|finding| finding.format == "nsis" && finding.source == 0)
            .unwrap();
        assert_eq!(
            container.status,
            Status::Complete,
            "{name}: {:?}",
            report.findings
        );
        assert_eq!(
            container.span,
            Some(Span {
                offset: 6 + archive as u64,
                length
            })
        );
        let entry = report
            .findings
            .iter()
            .find(|finding| finding.format == "nsis-entry" && finding.source == 0)
            .unwrap();
        assert_eq!(entry.name.as_deref(), Some("test/payload.txt"));
        assert_eq!(artifact(&work, &report, entry.output.unwrap()), PAYLOAD);
        let (_, truncated) = analyze(&sample[..archive + length as usize - 1], Limits::default());
        assert_eq!(finding(&truncated, "nsis").status, Status::Rejected);
    }
}

#[test]
#[cfg(target_os = "linux")]
#[ignore = "requires dtc to build test trees"]
fn fit_verifies_inline_and_external_components_at_arbitrary_offsets() {
    use sha2::{Digest, Sha256};

    let setup = tempfile::tempdir().unwrap();
    fs::write(setup.path().join("payload"), PAYLOAD).unwrap();
    let compile = |source: &str| {
        fs::write(setup.path().join("tree.dts"), source).unwrap();
        let command = Command::new("dtc")
            .current_dir(setup.path())
            .args(["-q", "-I", "dts", "-O", "dtb", "tree.dts"])
            .output()
            .unwrap();
        assert!(command.status.success(), "{:?}", command.stderr);
        command.stdout
    };
    let digest = Sha256::digest(PAYLOAD)
        .iter()
        .map(|byte| format!("{byte:02x}"))
        .collect::<Vec<_>>()
        .join(" ");
    for (property, external) in [
        (r#"data = /incbin/("payload");"#.to_owned(), None),
        (
            format!("data-size = <{}>; data-position = <2048>;", PAYLOAD.len()),
            Some((true, 2048)),
        ),
        (
            format!("data-size = <{}>; data-offset = <32>;", PAYLOAD.len()),
            Some((false, 32)),
        ),
    ] {
        let source = format!(
            r#"/dts-v1/; / {{ images {{ payload {{ {property} hash-1 {{ algo = "sha256"; value = [{digest}]; }}; }}; }}; }};"#
        );
        let mut tree = compile(&source);
        let start = match external {
            Some((absolute, position)) => {
                let start = if absolute {
                    position
                } else {
                    tree.len().next_multiple_of(4) + position
                };
                tree.resize(start, 0);
                tree.extend_from_slice(PAYLOAD);
                start
            }
            None => tree
                .windows(PAYLOAD.len())
                .position(|bytes| bytes == PAYLOAD)
                .unwrap(),
        };
        let mut container = b"before".to_vec();
        let offset = container.len() as u64;
        container.extend(&tree);
        container.extend(b"after");
        let (work, report) = analyze(&container, Limits::default());
        let fit = finding(&report, "fit");
        assert_eq!(fit.status, Status::Complete, "{:?}", report.findings);
        assert_eq!(
            fit.span,
            Some(Span {
                offset,
                length: tree.len() as u64
            })
        );
        let image = finding(&report, "fit-image");
        assert_eq!(image.container_offset, Some(offset));
        assert_eq!(
            image.span,
            Some(Span {
                offset: offset + start as u64,
                length: PAYLOAD.len() as u64
            })
        );
        assert_eq!(artifact(&work, &report, image.output.unwrap()), PAYLOAD);
        container[offset as usize + start] ^= 1;
        let (_, broken) = analyze(&container, Limits::default());
        assert_eq!(finding(&broken, "fit").status, Status::Partial);
        assert_eq!(finding(&broken, "fit-image").status, Status::Rejected);
        assert_eq!(broken.artifacts.len(), 1);
    }
    let (_, report) = analyze(
        &compile(r#"/dts-v1/; / { compatible = "test,board"; };"#),
        Limits::default(),
    );
    assert!(
        report
            .findings
            .iter()
            .all(|finding| finding.format != "fit")
    );
}

#[test]
#[cfg(target_os = "linux")]
#[ignore = "requires mksquashfs, 7-Zip and Bubblewrap"]
fn squashfs_extracts_only_regular_files_from_its_declared_extent() {
    let setup = tempfile::tempdir().unwrap();
    let tree = setup.path().join("tree");
    fs::create_dir_all(tree.join("sub")).unwrap();
    fs::write(tree.join("empty"), []).unwrap();
    fs::write(tree.join("sub/payload"), PAYLOAD).unwrap();
    std::os::unix::fs::symlink("sub/payload", tree.join("link")).unwrap();
    let output = Command::new("mksquashfs")
        .current_dir(setup.path())
        .args(["tree", "test.sqsh", "-no-progress", "-processors", "1"])
        .output()
        .unwrap();
    assert!(output.status.success(), "{:?}", output.stderr);
    let image = fs::read(setup.path().join("test.sqsh")).unwrap();
    let length = u64::from_le_bytes(image[40..48].try_into().unwrap());
    let mut input = b"prefix".to_vec();
    let offset = input.len() as u64;
    input.extend_from_slice(&image);
    input.extend_from_slice(b"suffix");
    let (work, report) = analyze(&input, Limits::default());
    let volume = finding(&report, "squashfs");
    assert_eq!(volume.status, Status::Complete, "{:?}", report.findings);
    assert_eq!(volume.span, Some(Span { offset, length }));
    let files: Vec<_> = report
        .findings
        .iter()
        .filter(|finding| finding.format == "squashfs-entry")
        .collect();
    assert_eq!(files.len(), 2);
    for file in files {
        assert_eq!(file.container_offset, Some(offset));
        let expected = match file.name.as_deref().unwrap() {
            "sub/payload" => PAYLOAD,
            "empty" => &[],
            name => panic!("unexpected entry {name}"),
        };
        assert_eq!(artifact(&work, &report, file.output.unwrap()), expected);
    }
    let (_, truncated) = analyze(&image[..length as usize - 1], Limits::default());
    assert_eq!(finding(&truncated, "squashfs").status, Status::Rejected);
}

#[test]
#[cfg(target_os = "linux")]
#[ignore = "requires e2fsprogs, ntfs-3g, Sleuth Kit, tar and Bubblewrap"]
fn disk_partition_files_are_read_with_verified_volume_geometry() {
    let setup = tempfile::tempdir().unwrap();
    fs::create_dir(setup.path().join("files")).unwrap();
    let payload = setup.path().join("files/payload.txt");
    fs::write(&payload, PAYLOAD).unwrap();
    for number in 0..8u8 {
        fs::write(setup.path().join(format!("files/other-{number}")), [number]).unwrap();
    }
    fs::write(setup.path().join("files/empty"), []).unwrap();
    let command = |program, arguments: &[&str]| {
        let result = Command::new(program)
            .current_dir(setup.path())
            .args(arguments)
            .output()
            .unwrap();
        assert!(result.status.success(), "{program}: {:?}", result.stderr);
    };
    let size = 8 * 1024 * 1024;
    let offset = 2048;
    for (kind, partition_type) in [("ext", 0x83), ("ntfs", 0x07)] {
        fs::File::create(setup.path().join(kind))
            .unwrap()
            .set_len(size as u64)
            .unwrap();
        if kind == "ext" {
            command("mkfs.ext4", &["-q", "-d", "files", "ext"]);
        } else {
            command("mkfs.ntfs", &["-Q", "-F", "ntfs"]);
            command("ntfscp", &["ntfs", "files/payload.txt", "/payload.txt"]);
        }
        let filesystem = fs::read(setup.path().join(kind)).unwrap();
        let mut disk = vec![0; offset];
        disk[450] = partition_type;
        put32(&mut disk, 454, (offset / 512) as u32);
        put32(&mut disk, 458, (size / 512) as u32);
        disk[510..512].copy_from_slice(b"\x55\xaa");
        disk.extend_from_slice(&filesystem);
        let limits = Limits {
            max_scan_bytes: 64 * 1024,
            max_decoder_input_bytes: 4 * size as u64,
            ..Limits::default()
        };
        let (work, report) = analyze(&disk, limits);
        let volume = finding(&report, kind);
        assert_eq!(
            volume.status,
            Status::Complete,
            "{kind}: {:?}",
            report.findings
        );
        assert_eq!(volume.container_offset, Some(0));
        assert_eq!(
            volume.span,
            Some(Span {
                offset: offset as u64,
                length: size as u64
            })
        );
        let entry = report
            .findings
            .iter()
            .find(|finding| {
                finding.format == "filesystem-entry"
                    && finding.name.as_deref() == Some("payload.txt")
            })
            .unwrap();
        assert_eq!(entry.container_offset, Some(offset as u64));
        assert_eq!(artifact(&work, &report, entry.output.unwrap()), PAYLOAD);
        if kind == "ext" {
            let files = report
                .findings
                .iter()
                .filter(|finding| finding.format == "filesystem-entry")
                .collect::<Vec<_>>();
            assert_eq!(files.len(), 10);
            for item in files {
                assert_eq!(item.container_offset, Some(offset as u64));
                let path = setup
                    .path()
                    .join("files")
                    .join(item.name.as_deref().unwrap());
                assert_eq!(
                    artifact(&work, &report, item.output.unwrap()),
                    fs::read(path).unwrap()
                );
            }
        }
        let (_, report) = analyze(&filesystem[..4096], limits);
        assert_eq!(finding(&report, kind).status, Status::Rejected);
    }
}

#[test]
#[cfg(target_os = "linux")]
#[ignore = "requires FFmpeg, FFprobe and Bubblewrap"]
fn media_tracks_are_extracted_from_bounded_containers_without_reencoding() {
    let setup = tempfile::tempdir().unwrap();
    for (name, codec, format) in [
        ("sample.avi", "mp3", "avi"),
        ("sample.ogg", "libopus", "ogg"),
        ("sample.mp4", "aac", "iso-bmff"),
        ("sample.mka", "flac", "matroska"),
    ] {
        let fixture = setup.path().join(name);
        let output = Command::new("ffmpeg")
            .args([
                "-v",
                "error",
                "-f",
                "lavfi",
                "-i",
                "sine=duration=0.15",
                "-c:a",
                codec,
            ])
            .arg(&fixture)
            .output()
            .unwrap();
        assert!(
            output.status.success(),
            "{name}: {}",
            String::from_utf8_lossy(&output.stderr)
        );
        let content = fs::read(&fixture).unwrap();
        let mut carrier = b"prefix".to_vec();
        let offset = carrier.len() as u64;
        carrier.extend_from_slice(&content);
        carrier.extend_from_slice(b"suffix");
        let (work, report) = analyze(&carrier, Limits::default());
        let container = finding(&report, format);
        assert_eq!(
            container.span,
            Some(Span {
                offset,
                length: content.len() as u64
            }),
            "{name}: {:?}",
            container.detail
        );
        assert_eq!(
            container.status,
            Status::Complete,
            "{name}: {:?}",
            report.findings
        );
        let track = finding(&report, "media-track");
        assert_eq!(track.container_offset, Some(offset));
        assert_eq!(report.artifacts.len(), 2, "{name}");
        let recovered = setup.path().join("recovered.mka");
        fs::write(&recovered, artifact(&work, &report, track.output.unwrap())).unwrap();
        let packets = |path: &Path| {
            let output = Command::new("ffprobe")
                .args([
                    "-v",
                    "error",
                    "-select_streams",
                    "a:0",
                    "-show_packets",
                    "-show_data_hash",
                    "sha256",
                    "-show_entries",
                    "packet=data_hash",
                    "-of",
                    "json",
                ])
                .arg(path)
                .output()
                .unwrap();
            assert!(output.status.success(), "{path:?}: {:?}", output.stderr);
            let manifest: serde_json::Value = serde_json::from_slice(&output.stdout).unwrap();
            manifest["packets"]
                .as_array()
                .unwrap()
                .iter()
                .map(|packet| packet["data_hash"].as_str().unwrap().to_owned())
                .collect::<Vec<_>>()
        };
        assert_eq!(packets(&fixture), packets(&recovered), "{name}");
        if format == "ogg" {
            carrier[offset as usize + 22] ^= 1;
            let (_, report) = analyze(&carrier, Limits::default());
            assert_eq!(finding(&report, format).status, Status::Rejected);
            assert_eq!(report.artifacts.len(), 1);
        }
    }
}

#[test]
#[cfg(target_os = "linux")]
#[ignore = "requires qpdf and Bubblewrap for external attachment extraction"]
fn pdf_attachments_are_extracted_from_an_exact_sandboxed_range() {
    let setup = tempfile::tempdir().unwrap();
    fs::write(setup.path().join("metadata.txt"), PAYLOAD).unwrap();
    let output = Command::new("qpdf")
        .current_dir(setup.path())
        .args([
            "--empty",
            "--add-attachment",
            "metadata.txt",
            "--key=payload",
            "--",
            "fixture.pdf",
        ])
        .output()
        .unwrap();
    assert!(output.status.success(), "{:?}", output.stderr);
    let pdf = fs::read(setup.path().join("fixture.pdf")).unwrap();
    let mut carrier = b"prefix".to_vec();
    let offset = carrier.len() as u64;
    carrier.extend_from_slice(&pdf);
    carrier.extend_from_slice(b"suffix");
    let (work, report) = analyze(&carrier, Limits::default());
    let document = finding(&report, "pdf");
    assert_eq!(document.status, Status::Complete, "{:?}", document.detail);
    assert_eq!(
        document.span,
        Some(Span {
            offset,
            length: pdf.len() as u64
        })
    );
    let attachment = finding(&report, "pdf-attachment");
    assert_eq!(attachment.container_offset, Some(offset));
    assert_eq!(attachment.name.as_deref(), Some("metadata.txt"));
    assert_eq!(
        artifact(&work, &report, attachment.output.unwrap()),
        PAYLOAD
    );
    let (_, report) = analyze(&pdf[..pdf.len() - 4], Limits::default());
    assert_eq!(finding(&report, "pdf").status, Status::Rejected);
}

#[test]
fn android_sparse_checks_ranges_and_expands_known_and_unknown_blocks() {
    let mut expected = b"raw!!!!!fillfill".to_vec();
    expected.extend([0; 8]);
    let checksum = crc32fast::hash(&expected);
    let mut sparse = b"\x3a\xff\x26\xed\x01\0\0\0\x1c\0\x0c\0".to_vec();
    for field in [4, 6, 4, checksum] {
        sparse.extend_from_slice(&field.to_le_bytes());
    }
    for (kind, blocks, payload) in [
        (0xcac1u16, 2u32, b"raw!!!!!".as_slice()),
        (0xcac2, 2, b"fill".as_slice()),
        (0xcac3, 2, b"".as_slice()),
        (0xcac4, 0, checksum.to_le_bytes().as_slice()),
    ] {
        sparse.extend_from_slice(&kind.to_le_bytes());
        sparse.extend_from_slice(&[0; 2]);
        sparse.extend_from_slice(&blocks.to_le_bytes());
        sparse.extend_from_slice(&((12 + payload.len()) as u32).to_le_bytes());
        sparse.extend_from_slice(payload);
    }
    let mut input = b"prefix".to_vec();
    input.extend_from_slice(&sparse);
    input.extend_from_slice(b"suffix");
    let (work, report) = analyze(&input, Limits::default());
    let finding = finding(&report, "android-sparse");
    assert_eq!(
        finding.span,
        Some(Span {
            offset: 6,
            length: sparse.len() as u64
        })
    );
    assert_eq!(artifact(&work, &report, finding.output.unwrap()), expected);
    assert!(
        finding
            .evidence
            .contains(&"declared don't-care blocks expanded as zeroes")
    );
    let last = sparse.len() - 1;
    sparse[last] ^= 1;
    let (_, report) = analyze(&sparse, Limits::default());
    assert_eq!(report.artifacts.len(), 1);
    assert_eq!(
        self::finding(&report, "android-sparse").status,
        Status::Rejected
    );
}

#[test]
fn restores_missing_gzip_magic_without_claiming_bytes_outside_the_input() {
    let mut encoder = GzBuilder::new()
        .filename("payload.txt")
        .mtime(12345)
        .write(Vec::new(), Compression::default());
    encoder.write_all(PAYLOAD).unwrap();
    let full = encoder.finish().unwrap();
    let mut input = full[2..].to_vec();
    let length = input.len() as u64;
    input.extend_from_slice(b"unrelated suffix");
    let (work, report) = analyze(&input, Limits::default());
    let gzip = finding(&report, "gzip");
    assert_eq!(gzip.status, Status::Complete);
    assert_eq!(gzip.span, Some(Span { offset: 0, length }));
    let repair = gzip.repair.as_ref().unwrap();
    assert_eq!(repair.offset, 0);
    assert_eq!(repair.before_hex, "");
    assert_eq!(repair.after_hex, "1f8b");
    assert_eq!(artifact(&work, &report, gzip.output.unwrap()), PAYLOAD);
    input[length as usize - 8] ^= 1;
    let (_, report) = analyze(&input, Limits::default());
    assert_eq!(finding(&report, "gzip").status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn legacy_lz4_stops_at_skippable_frames_and_preserves_their_payload_search() {
    let block = lz4_flex::block::compress(PAYLOAD);
    let mut stream = b"\x02\x21\x4c\x18".to_vec();
    stream.extend_from_slice(&(block.len() as u32).to_le_bytes());
    stream.extend_from_slice(&block);
    let frame_size = stream.len() as u64;
    let hidden = gzip(b"opaque skippable payload");
    stream.extend_from_slice(b"\x5e\x2a\x4d\x18");
    stream.extend_from_slice(&(hidden.len() as u32).to_le_bytes());
    stream.extend_from_slice(&hidden);
    let (work, report) = analyze(&stream, Limits::default());
    let legacy = finding(&report, "lz4-legacy");
    assert_eq!(
        legacy.span,
        Some(Span {
            offset: 0,
            length: frame_size
        })
    );
    assert_eq!(artifact(&work, &report, legacy.output.unwrap()), PAYLOAD);
    let metadata = finding(&report, "skippable-frame");
    assert_eq!(
        metadata.span,
        Some(Span {
            offset: frame_size,
            length: 8 + hidden.len() as u64
        })
    );
    assert_eq!(
        artifact(&work, &report, finding(&report, "gzip").output.unwrap()),
        b"opaque skippable payload"
    );
    let (_, report) = analyze(&stream[..frame_size as usize - 1], Limits::default());
    assert_eq!(finding(&report, "lz4-legacy").status, Status::Rejected);
}

#[test]
fn base64_decodes_into_svg_and_preserves_recipe_provenance() {
    let svg = br#"<?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg">
        <title>ignored</title><text><tspan>case </tspan><tspan>{ o k _ 4 2 }</tspan></text>
        </svg>"#;
    let encoded = general_purpose::STANDARD.encode(svg);
    let (work, report) = analyze(&gzip(encoded.as_bytes()), Limits::default());
    let wrapped = finding(&report, "gzip");
    let decoded = finding(&report, "base64");
    let extracted = finding(&report, "svg-text");
    assert_eq!(Some(decoded.source), wrapped.output);
    assert_eq!(Some(extracted.source), decoded.output);
    assert_eq!(
        artifact(&work, &report, extracted.output.unwrap()),
        b"case{ok_42}"
    );
    assert_eq!(extracted.profile, Some("compact-token"));

    let (_, report) = analyze(b"ordinary words in an ordinary sentence", Limits::default());
    assert!(
        !report
            .findings
            .iter()
            .any(|finding| finding.format == "base64")
    );

    let (_, report) = analyze(b"Y2FzZXtvax9=", Limits::default());
    assert!(
        !report
            .findings
            .iter()
            .any(|finding| finding.format == "base64")
    );
}

#[test]
fn wave_lsb_uses_pcm_sample_width_and_tracks_channel_and_bit_order() {
    let token = b"case{pcm_stereo_LSB}";
    for (width, lsb_first, channel) in (1u16..=4).flat_map(|width| {
        [true, false].into_iter().flat_map(move |order| {
            [None, Some(1)]
                .into_iter()
                .map(move |channel| (width, order, channel))
        })
    }) {
        let mut samples = Vec::new();
        let bits = token.iter().flat_map(|byte| {
            (0..8).map(move |bit| byte >> if lsb_first { bit } else { 7 - bit } & 1)
        });
        for bit in bits {
            if channel.is_some() {
                samples.extend_from_slice(&[0x60; 4][..usize::from(width)]);
            }
            let mut sample = [0x60; 4];
            sample[0] |= bit;
            samples.extend_from_slice(&sample[..usize::from(width)]);
        }
        let mut wave = b"RIFF\0\0\0\0WAVEfmt \x10\0\0\0\x01\0\x02\0".to_vec();
        wave.extend_from_slice(&48000u32.to_le_bytes());
        wave.extend_from_slice(&(48000u32 * u32::from(width) * 2).to_le_bytes());
        wave.extend_from_slice(&(width * 2).to_le_bytes());
        wave.extend_from_slice(&(width * 8).to_le_bytes());
        wave.extend_from_slice(b"data");
        wave.extend_from_slice(&(samples.len() as u32).to_le_bytes());
        wave.extend_from_slice(&samples);
        let len = wave.len() as u32 - 8;
        put32(&mut wave, 4, len);
        let (_, default) = analyze(&wave, Limits::default());
        assert!(
            !default
                .findings
                .iter()
                .any(|finding| finding.format == "wave-lsb")
        );

        let (work, report) = analyze_stego(&wave);
        let finding = finding(&report, "wave-lsb");
        assert_eq!(
            finding.span,
            Some(Span {
                offset: 44,
                length: samples.len() as u64
            })
        );
        assert_eq!(artifact(&work, &report, finding.output.unwrap()), token);
        let transform = finding.stego.unwrap();
        assert_eq!(transform.lsb_first, lsb_first);
        assert_eq!(
            transform.channels,
            if channel.is_some() {
                "channel-2"
            } else {
                "interleaved"
            }
        );
    }
}

#[test]
fn extracts_riff_and_rf64_wave_samples_with_exact_boundaries() {
    for rf64 in [false, true] {
        let mut wave = if rf64 {
            b"RF64".to_vec()
        } else {
            b"RIFF".to_vec()
        };
        wave.extend_from_slice(&[0; 4]);
        wave.extend_from_slice(b"WAVE");
        if rf64 {
            put32(&mut wave, 4, u32::MAX);
            wave.extend_from_slice(b"ds64");
            wave.extend_from_slice(&28u32.to_le_bytes());
            wave.extend_from_slice(&0u64.to_le_bytes());
            wave.extend_from_slice(&(PAYLOAD.len() as u64).to_le_bytes());
            wave.extend_from_slice(&(PAYLOAD.len() as u64).to_le_bytes());
            wave.extend_from_slice(&0u32.to_le_bytes());
        }
        wave.extend_from_slice(b"fmt \x10\0\0\0");
        wave.extend_from_slice(&1u16.to_le_bytes());
        wave.extend_from_slice(&1u16.to_le_bytes());
        wave.extend_from_slice(&8000u32.to_le_bytes());
        wave.extend_from_slice(&8000u32.to_le_bytes());
        wave.extend_from_slice(&1u16.to_le_bytes());
        wave.extend_from_slice(&8u16.to_le_bytes());
        wave.extend_from_slice(b"data");
        let data_size = if rf64 { u32::MAX } else { PAYLOAD.len() as u32 };
        wave.extend_from_slice(&data_size.to_le_bytes());
        let start = wave.len();
        wave.extend_from_slice(PAYLOAD);
        wave.resize(wave.len().next_multiple_of(2), 0);
        let length = (wave.len() - 8) as u64;
        if rf64 {
            wave[20..28].copy_from_slice(&length.to_le_bytes());
        } else {
            put32(&mut wave, 4, length as u32);
        }
        let mut input = b"prefix".to_vec();
        let offset = input.len() as u64;
        input.extend_from_slice(&wave);
        input.extend_from_slice(b"suffix");
        let (work, report) = analyze(&input, Limits::default());
        assert_eq!(
            finding(&report, "wave").span,
            Some(Span {
                offset,
                length: wave.len() as u64
            })
        );
        let samples = finding(&report, "wave-data");
        assert_eq!(
            samples.span,
            Some(Span {
                offset: offset + start as u64,
                length: PAYLOAD.len() as u64,
            })
        );
        assert_eq!(artifact(&work, &report, samples.output.unwrap()), PAYLOAD);
        let (_, report) = analyze(&wave[..wave.len() - 1], Limits::default());
        assert_eq!(finding(&report, "wave").status, Status::Rejected);
    }
}

#[test]
fn reports_exact_cover_art_ranges_in_id3_and_flac() {
    let picture = png(1, 1, &zlib(&[0, 1, 2, 3]));
    let mut apic = b"\x03image/png\0\x03front\0".to_vec();
    apic.extend_from_slice(&picture);
    let mut id3 = b"ID3\x03\0\0".to_vec();
    let id3_size = apic.len() + 10;
    id3.extend_from_slice(&[0, 0, (id3_size >> 7) as u8, (id3_size & 127) as u8]);
    id3.extend_from_slice(b"APIC");
    id3.extend_from_slice(&(apic.len() as u32).to_be_bytes());
    id3.extend_from_slice(&[0, 0]);
    id3.extend_from_slice(&apic);

    let mut block = Vec::new();
    for (index, value) in [3u32, 9, 0, 1, 1, 24, 0, picture.len() as u32]
        .into_iter()
        .enumerate()
    {
        block.extend_from_slice(&value.to_be_bytes());
        if index == 1 {
            block.extend_from_slice(b"image/png");
        }
    }
    block.extend_from_slice(&picture);
    let mut flac = b"fLaC\0\0\0\x22".to_vec();
    flac.extend_from_slice(&[0; 34]);
    flac.push(0x86);
    flac.extend_from_slice(&(block.len() as u32).to_be_bytes()[1..]);
    flac.extend_from_slice(&block);

    for (data, format) in [(id3, "id3"), (flac, "flac-metadata")] {
        let mut input = b"prefix".to_vec();
        let offset = input.len() as u64;
        input.extend_from_slice(&data);
        input.extend_from_slice(b"audio bytes");
        let (work, report) = analyze(&input, Limits::default());
        assert_eq!(
            finding(&report, format).span,
            Some(Span {
                offset,
                length: data.len() as u64
            })
        );
        let cover = finding(&report, "cover-art");
        assert_eq!(cover.container_offset, Some(offset));
        assert_eq!(
            cover.span,
            Some(Span {
                offset: offset + (data.len() - picture.len()) as u64,
                length: picture.len() as u64,
            })
        );
        assert_eq!(artifact(&work, &report, cover.output.unwrap()), picture);
        assert_eq!(report.artifacts.len(), 2);
        assert!(
            report
                .findings
                .iter()
                .all(|f| f.format != "png" || f.source != 0)
        );
    }
}

#[test]
fn decodes_unix_compress_in_a_bounded_layer() {
    let mut encoded = vec![0x1f, 0x9d, 0x89];
    let mut accumulator = 0u32;
    let mut bits = 0;
    for &literal in PAYLOAD {
        accumulator |= u32::from(literal) << bits;
        bits += 9;
        while bits >= 8 {
            encoded.push(accumulator as u8);
            accumulator >>= 8;
            bits -= 8;
        }
    }
    if bits != 0 {
        encoded.push(accumulator as u8);
    }
    let (work, report) = analyze(&gzip(&encoded), Limits::default());
    let hit = finding(&report, "compress");
    assert_eq!(hit.status, Status::Complete);
    assert_eq!(Some(hit.source), finding(&report, "gzip").output);
    let output = finding(&report, "compress-data").output.unwrap();
    assert_eq!(artifact(&work, &report, output), PAYLOAD);
    encoded[2] = 0xff;
    let (_, report) = analyze(&encoded, Limits::default());
    assert_eq!(finding(&report, "compress").status, Status::Rejected);
}

#[test]
fn verifies_framed_snappy_and_rejects_missing_or_corrupt_chunk_data() {
    let mut writer = snap::write::FrameEncoder::new(Vec::new());
    writer.write_all(PAYLOAD).unwrap();
    let frame = writer.into_inner().unwrap();
    let mut input = b"carrier".to_vec();
    let offset = input.len() as u64;
    input.extend_from_slice(&frame);
    let (work, report) = analyze(&input, Limits::default());
    let hit = finding(&report, "snappy");
    assert_eq!(hit.status, Status::Complete);
    assert_eq!(
        hit.span,
        Some(Span {
            offset,
            length: frame.len() as u64
        })
    );
    assert_eq!(artifact(&work, &report, hit.output.unwrap()), PAYLOAD);
    let (_, report) = analyze(&frame[..frame.len() - 1], Limits::default());
    assert_eq!(finding(&report, "snappy").status, Status::Rejected);
    input[offset as usize + 14] ^= 1;
    let (_, report) = analyze(&input, Limits::default());
    assert_eq!(finding(&report, "snappy").status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn lzip_carves_verified_members_without_consuming_the_carrier_tail() {
    use xz2::stream::{LzmaOptions, Stream};

    for version in [0, 1] {
        let mut options = LzmaOptions::new_preset(3).unwrap();
        options.dict_size(1 << 20);
        let stream = Stream::new_lzma_encoder(&options).unwrap();
        let mut encoder = xz2::write::XzEncoder::new_stream(Vec::new(), stream);
        encoder.write_all(PAYLOAD).unwrap();
        let encoded = encoder.finish().unwrap();
        let mut member = b"LZIP".to_vec();
        member.extend_from_slice(&[version, 20]);
        member.extend_from_slice(&encoded[13..]);
        member.extend_from_slice(&crc32fast::hash(PAYLOAD).to_le_bytes());
        member.extend_from_slice(&(PAYLOAD.len() as u64).to_le_bytes());
        if version == 1 {
            member.extend_from_slice(&((member.len() + 8) as u64).to_le_bytes());
        }
        let mut input = b"prefix".to_vec();
        let offset = input.len() as u64;
        input.extend_from_slice(&member);
        input.extend_from_slice(b"unrelated");
        let (work, report) = analyze(&input, Limits::default());
        let result = finding(&report, "lzip");
        assert_eq!(result.status, Status::Complete);
        assert_eq!(
            result.span,
            Some(Span {
                offset,
                length: member.len() as u64
            })
        );
        assert_eq!(artifact(&work, &report, result.output.unwrap()), PAYLOAD);
        let checksum = offset as usize + 6 + encoded.len() - 13;
        input[checksum] ^= 1;
        let (_, rejected) = analyze(&input, Limits::default());
        assert_eq!(finding(&rejected, "lzip").status, Status::Rejected);
        assert_eq!(rejected.artifacts.len(), 1);
    }
}

#[test]
fn repairs_embedded_gzip_only_after_checking_its_trailer() {
    let mut stream = gzip(PAYLOAD);
    stream[..2].copy_from_slice(b"??");
    let offset = 1024 * 1024 - 5;
    let mut input = vec![0xa5; offset];
    input.extend_from_slice(&stream);
    let (work, report) = analyze(&input, Limits::default());
    let recovered = finding(&report, "gzip");
    assert_eq!(recovered.status, Status::Complete);
    assert_eq!(
        recovered.span,
        Some(Span {
            offset: offset as u64,
            length: stream.len() as u64
        })
    );
    assert_eq!(recovered.repair.as_ref().unwrap().before_hex, "3f3f");
    assert_eq!(artifact(&work, &report, recovered.output.unwrap()), PAYLOAD);

    let crc = input.len() - 8;
    input[crc] ^= 1;
    let (_, report) = analyze(&input, Limits::default());
    assert_eq!(finding(&report, "gzip").status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn embedded_gzip_guesses_leave_budget_for_strong_signatures() {
    let mut input = b"prefix".to_vec();
    input.extend_from_slice(&b"??\x08\0\0\0\0\0\x02\xff\x01".repeat(70));
    input.extend_from_slice(&gzip(PAYLOAD));
    let (work, report) = analyze(
        &input,
        Limits {
            max_candidates: 1,
            ..Limits::default()
        },
    );
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);
    assert_eq!(finding(&report, "gzip").status, Status::Complete);
    assert!(finding(&report, "gzip").repair.is_none());
}

#[test]
fn repairs_embedded_xz_magic_across_a_scan_block() {
    let mut stream = xz(PAYLOAD);
    stream[..6].copy_from_slice(b"erased");
    let offset = 1024 * 1024 - 8;
    let mut input = vec![0x91; offset];
    input.extend_from_slice(&stream);
    input.extend_from_slice(b"carrier suffix");
    let (work, report) = analyze(&input, Limits::default());
    let xz = finding(&report, "xz");
    assert_eq!(xz.status, Status::Complete);
    assert_eq!(
        xz.span,
        Some(Span {
            offset: offset as u64,
            length: stream.len() as u64
        })
    );
    let repair = xz.repair.as_ref().unwrap();
    assert_eq!(repair.offset, offset as u64);
    assert_eq!(repair.before_hex, "657261736564");
    assert_eq!(artifact(&work, &report, xz.output.unwrap()), PAYLOAD);

    input[offset + stream.len() - 1] ^= 1;
    let (_, report) = analyze(&input, Limits::default());
    assert_eq!(finding(&report, "xz").status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn repairs_xz_magic_only_with_a_valid_stream() {
    let mut frame = xz(PAYLOAD);
    frame[..6].copy_from_slice(b"broken");
    let (work, report) = analyze(&frame, Limits::default());
    let finding = finding(&report, "xz");
    assert_eq!(finding.repair.as_ref().unwrap().before_hex, "62726f6b656e");
    assert_eq!(finding.span.unwrap().length, frame.len() as u64);
    assert_eq!(artifact(&work, &report, finding.output.unwrap()), PAYLOAD);

    let footer = frame.len() - 3;
    frame[footer] ^= 1;
    let (_, report) = analyze(&frame, Limits::default());
    let finding = self::finding(&report, "xz");
    assert_eq!(finding.status, Status::Rejected);
    assert!(finding.repair.is_none());
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn lz4_accepts_empty_blocks_and_requires_an_end_mark() {
    let mut encoder = lz4_flex::frame::FrameEncoder::new(Vec::new());
    encoder.write_all(PAYLOAD).unwrap();
    let mut frame = encoder.finish().unwrap();
    assert_eq!(frame[4] & (8 | 16 | 4 | 1), 0);
    frame.splice(7..7, 0x8000_0000u32.to_le_bytes());
    let (work, report) = analyze(&frame, Limits::default());
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);

    frame.truncate(frame.len() - 4);
    let (_, report) = analyze(&frame, Limits::default());
    assert_eq!(finding(&report, "lz4").status, Status::Rejected);
    assert_eq!(report.artifacts.len(), 1);
}

#[test]
fn gzip_header_fields_and_header_crc_are_checked() {
    let mut encoder = GzBuilder::new()
        .extra(vec![1, 2, 3])
        .filename("config")
        .comment("test")
        .write(Vec::new(), Compression::default());
    encoder.write_all(PAYLOAD).unwrap();
    let mut input = encoder.finish().unwrap();
    input[3] |= 2;
    let header_end = 10 + 2 + 3 + b"config\0".len() + b"test\0".len();
    let crc = crc32fast::hash(&input[..header_end]) as u16;
    input.splice(header_end..header_end, crc.to_le_bytes());

    let (work, report) = analyze(&input, Limits::default());
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);

    input[header_end] ^= 1;
    let (_, report) = analyze(&input, Limits::default());
    assert_eq!(report.artifacts.len(), 1);
    assert_eq!(finding(&report, "gzip").status, Status::Rejected);
}

#[test]
fn bogus_signatures_and_corrupted_or_truncated_streams_do_not_export() {
    for input in [
        b"garbagePK\x05\x06".to_vec(),
        b"\x1f\x8b\x08\xff extra noise".to_vec(),
        {
            let mut blob = gzip(PAYLOAD);
            let crc = blob.len() - 8;
            blob[crc] ^= 1;
            blob
        },
        {
            let mut blob = gzip(PAYLOAD);
            blob.truncate(blob.len() - 3);
            blob
        },
        {
            let mut blob = zlib(PAYLOAD);
            blob.pop();
            blob
        },
        {
            let mut blob = zlib(PAYLOAD);
            *blob.last_mut().unwrap() ^= 1;
            blob
        },
    ] {
        let (work, report) = analyze(&input, Limits::default());
        assert_eq!(report.artifacts.len(), 1);
        assert!(
            report
                .findings
                .iter()
                .any(|item| item.status == Status::Rejected)
        );
        assert_eq!(fs::read_dir(work.path().join("out")).unwrap().count(), 1);
    }
}

#[test]
fn zlib_requires_a_verified_end_and_reports_preset_dictionary() {
    let (work, report) = analyze(&zlib(PAYLOAD), Limits::default());
    assert_eq!(artifact(&work, &report, 1), PAYLOAD);
    assert_eq!(finding(&report, "zlib").status, Status::Complete);

    let (_, report) = analyze(b"\x78\x20\x01\x02\x03\x04", Limits::default());
    let zlib = finding(&report, "zlib");
    assert_eq!(zlib.status, Status::Unsupported);
    assert!(zlib.detail.as_deref().unwrap().contains("0x01020304"));
}

#[test]
fn engine_accounts_for_input_output_candidate_and_depth_limits() {
    let blob = gzip(&vec![0x31; 96 * 1024]);
    for (limits, format, reason) in [
        (
            Limits {
                max_output_bytes: 40,
                ..Limits::default()
            },
            "gzip",
            "decompressed byte budget",
        ),
        (
            Limits {
                max_decoder_input_bytes: 12,
                ..Limits::default()
            },
            "gzip",
            "decoder input byte budget",
        ),
        (
            Limits {
                max_candidates: 0,
                ..Limits::default()
            },
            "scan",
            "candidate count budget",
        ),
        (
            Limits {
                max_scan_bytes: 2,
                ..Limits::default()
            },
            "scan",
            "scan byte budget",
        ),
        (
            Limits {
                max_outputs: 0,
                ..Limits::default()
            },
            "gzip",
            "output file count budget",
        ),
        (
            Limits {
                max_depth: 0,
                ..Limits::default()
            },
            "scan",
            "recursion depth budget",
        ),
        (
            Limits {
                max_seconds: 0,
                ..Limits::default()
            },
            "scan",
            "time budget",
        ),
    ] {
        let (_, report) = analyze(&blob, limits);
        let found = finding(&report, format);
        assert_eq!(found.status, Status::Limited);
        assert_eq!(found.detail.as_deref(), Some(reason));
        assert_eq!(report.artifacts.len(), 1);
    }
}

#[test]
fn does_not_replace_an_existing_destination() {
    let work = tempfile::tempdir().unwrap();
    let root = work.path().join("sample.gz");
    fs::write(&root, gzip(PAYLOAD)).unwrap();
    let existing = work.path().join("existing");
    fs::create_dir(&existing).unwrap();
    fs::write(existing.join("report.json"), b"original").unwrap();
    let error = run(&root, &existing, Limits::default()).unwrap_err();
    assert_eq!(error.kind(), std::io::ErrorKind::AlreadyExists);
    assert_eq!(fs::read(existing.join("report.json")).unwrap(), b"original");
}

fn analyze(input: &[u8], limits: Limits) -> (TempDir, Report) {
    let work = tempfile::tempdir().unwrap();
    let path = work.path().join("input");
    fs::write(&path, input).unwrap();
    let report = run(&path, &work.path().join("out"), limits).unwrap();
    (work, report)
}

fn analyze_stego(input: &[u8]) -> (TempDir, Report) {
    let work = tempfile::tempdir().unwrap();
    let path = work.path().join("input");
    fs::write(&path, input).unwrap();
    let report = run_with_stego(
        &path,
        &work.path().join("out"),
        Limits::default(),
        Options::default(),
        true,
    )
    .unwrap();
    (work, report)
}

fn artifact(work: &TempDir, report: &Report, id: usize) -> Vec<u8> {
    let dir = work.path().join("out");
    fs::read(dir.join(Path::new(report.artifacts[id].path.as_ref().unwrap()))).unwrap()
}

fn finding<'a>(report: &'a Report, format: &str) -> &'a Finding {
    report
        .findings
        .iter()
        .find(|item| item.format == format)
        .unwrap()
}

fn gzip(data: &[u8]) -> Vec<u8> {
    let mut encoder = GzEncoder::new(Vec::new(), Compression::default());
    encoder.write_all(data).unwrap();
    encoder.finish().unwrap()
}

fn jpeg_segment(image: &mut Vec<u8>, marker: u8, bytes: &[u8]) {
    image.extend([0xff, marker]);
    image.extend((bytes.len() as u16 + 2).to_be_bytes());
    image.extend(bytes);
}

fn jpeg(width: u8, comment: &[u8]) -> Vec<u8> {
    let mut image = vec![0xff, 0xd8];
    jpeg_segment(&mut image, 0xfe, comment);
    let mut quantization = [1; 65];
    quantization[0] = 0;
    jpeg_segment(&mut image, 0xdb, &quantization);
    jpeg_segment(&mut image, 0xc0, &[8, 0, 1, 0, width, 1, 1, 0x11, 0]);
    for table in [0, 0x10] {
        let mut huffman = [0; 18];
        huffman[0] = table;
        huffman[1] = 1;
        jpeg_segment(&mut image, 0xc4, &huffman);
    }
    jpeg_segment(&mut image, 0xda, &[1, 1, 0, 0, 63, 0]);
    image.extend([0x3f, 0xff, 0xd9]);
    image
}

fn jpeg_ac_fixture(hidden: &[u8]) -> Vec<u8> {
    let width = ((hidden.len() + 1) * 8 * 8) as u16;
    let mut image = vec![0xff, 0xd8];
    let mut quantization = [1; 65];
    quantization[0] = 0;
    jpeg_segment(&mut image, 0xdb, &quantization);
    let [hi, lo] = width.to_be_bytes();
    jpeg_segment(&mut image, 0xc0, &[8, 0, 8, hi, lo, 1, 1, 0x11, 0]);
    let mut dc_table = [0; 18];
    dc_table[1] = 1;
    jpeg_segment(&mut image, 0xc4, &dc_table);
    let mut ac_table = [0; 20];
    ac_table[0] = 0x10;
    ac_table[1..4].fill(1);
    ac_table[17..20].copy_from_slice(&[0, 1, 2]);
    jpeg_segment(&mut image, 0xc4, &ac_table);
    jpeg_segment(&mut image, 0xda, &[1, 1, 0, 0, 63, 0]);
    let mut entropy = Vec::new();
    for &byte in hidden.iter().chain(&[0]) {
        for bit in (0..8).rev() {
            let block: &[u8] = if byte & (1 << bit) == 0 {
                b"0110100"
            } else {
                b"01010"
            };
            entropy.extend_from_slice(block);
        }
    }
    entropy.resize(entropy.len().next_multiple_of(8), b'1');
    for bits in entropy.as_chunks::<8>().0 {
        let byte = bits
            .iter()
            .fold(0u8, |byte, bit| (byte << 1) | (bit - b'0'));
        image.push(byte);
        if byte == 0xff {
            image.push(0);
        }
    }
    image.extend([0xff, 0xd9]);
    image
}

fn png(width: u32, height: u32, idat: &[u8]) -> Vec<u8> {
    let mut image = b"\x89PNG\r\n\x1a\n".to_vec();
    let mut header = Vec::new();
    header.extend(width.to_be_bytes());
    header.extend(height.to_be_bytes());
    header.extend([8, 2, 0, 0, 0]);
    png_chunk(&mut image, b"IHDR", &header);
    png_chunk(&mut image, b"IDAT", idat);
    png_chunk(&mut image, b"IEND", &[]);
    image
}

fn png_chunk(out: &mut Vec<u8>, kind: &[u8; 4], bytes: &[u8]) {
    out.extend((bytes.len() as u32).to_be_bytes());
    let start = out.len();
    out.extend(kind);
    out.extend(bytes);
    out.extend(crc32fast::hash(&out[start..]).to_be_bytes());
}

fn lsb_png(hidden: &[u8]) -> Vec<u8> {
    lsb_png_after(0, hidden)
}

fn lsb_png_after(skip: usize, hidden: &[u8]) -> Vec<u8> {
    const WIDTH: usize = 37;
    let height = (skip + hidden.len() * 8 + 8).div_ceil(WIDTH);
    let mut pixels = vec![0; height * (1 + WIDTH * 3)];
    let mut hidden_bits = std::iter::repeat_n(0, skip).chain(
        hidden
            .iter()
            .flat_map(|byte| (0..8).rev().map(move |bit| (byte >> bit) & 1)),
    );
    for row in pixels.as_chunks_mut::<{ 1 + WIDTH * 3 }>().0 {
        for pixel in row[1..].as_chunks_mut::<3>().0 {
            pixel.copy_from_slice(&[100 | hidden_bits.next().unwrap_or(0), 120, 140]);
        }
    }
    png(WIDTH as u32, height as u32, &zlib(&pixels))
}

fn zlib(data: &[u8]) -> Vec<u8> {
    let mut encoder = ZlibEncoder::new(Vec::new(), Compression::default());
    encoder.write_all(data).unwrap();
    encoder.finish().unwrap()
}

fn xz(data: &[u8]) -> Vec<u8> {
    let mut encoder = xz2::write::XzEncoder::new(Vec::new(), 4);
    encoder.write_all(data).unwrap();
    encoder.finish().unwrap()
}

fn bzip2(data: &[u8]) -> Vec<u8> {
    let mut encoder = bzip2::write::BzEncoder::new(Vec::new(), bzip2::Compression::default());
    encoder.write_all(data).unwrap();
    encoder.finish().unwrap()
}

fn zstd(data: &[u8]) -> Vec<u8> {
    let mut encoder = zstd::stream::Encoder::new(Vec::new(), 1).unwrap();
    encoder.include_checksum(true).unwrap();
    encoder.write_all(data).unwrap();
    encoder.finish().unwrap()
}

fn lz4(data: &[u8]) -> Vec<u8> {
    use lz4_flex::frame::{FrameEncoder, FrameInfo};
    let info = FrameInfo::new()
        .content_size(Some(data.len() as u64))
        .block_checksums(true)
        .content_checksum(true);
    let mut encoder = FrameEncoder::with_frame_info(info, Vec::new());
    encoder.write_all(data).unwrap();
    encoder.finish().unwrap()
}

fn pe() -> Vec<u8> {
    let mut pe = vec![0; 1024];
    pe[..2].copy_from_slice(b"MZ");
    put32(&mut pe, 60, 0x80);
    pe[0x80..0x84].copy_from_slice(b"PE\0\0");
    put16(&mut pe, 0x84, 0x8664);
    put16(&mut pe, 0x86, 1);
    put16(&mut pe, 0x94, 240);
    put16(&mut pe, 0x98, 0x20b);
    put32(&mut pe, 0x98 + 60, 512);
    let section = 0x98 + 240;
    pe[section..section + 5].copy_from_slice(b".text");
    put32(&mut pe, section + 16, 512);
    put32(&mut pe, section + 20, 512);
    pe[512] = 0xc3;
    pe
}

fn zip(entries: &[(&[u8], &[u8], u16)]) -> (Vec<u8>, usize) {
    let mut local = Vec::new();
    let mut central = Vec::new();
    for &(name, data, method) in entries {
        let source = match method {
            8 => {
                let mut encoder = DeflateEncoder::new(Vec::new(), Compression::default());
                encoder.write_all(data).unwrap();
                encoder.finish().unwrap()
            }
            12 => bzip2(data),
            20 | 93 => zstd(data),
            _ => data.to_vec(),
        };
        let crc = crc32fast::hash(data);
        let mut entry = [0u8; 46];
        entry[..4].copy_from_slice(b"PK\x01\x02");
        put16(&mut entry, 4, 20);
        put16(&mut entry, 6, 20);
        put16(&mut entry, 10, method);
        put32(&mut entry, 16, crc);
        put32(&mut entry, 20, source.len() as u32);
        put32(&mut entry, 24, data.len() as u32);
        put16(&mut entry, 28, name.len() as u16);
        put32(&mut entry, 42, local.len() as u32);
        central.extend(entry);
        central.extend(name);

        let mut header = [0u8; 30];
        header[..4].copy_from_slice(b"PK\x03\x04");
        put16(&mut header, 4, 20);
        put16(&mut header, 8, method);
        put32(&mut header, 14, crc);
        put32(&mut header, 18, source.len() as u32);
        put32(&mut header, 22, data.len() as u32);
        put16(&mut header, 26, name.len() as u16);
        local.extend(header);
        local.extend(name);
        local.extend(source);
    }
    let index = local.len();
    let mut end = [0u8; 22];
    end[..4].copy_from_slice(b"PK\x05\x06");
    put16(&mut end, 8, entries.len() as u16);
    put16(&mut end, 10, entries.len() as u16);
    put32(&mut end, 12, central.len() as u32);
    put32(&mut end, 16, index as u32);
    local.extend(central);
    local.extend(end);
    (local, index)
}

fn tar(name: &[u8], payload: &[u8]) -> Vec<u8> {
    let mut header = [0; 512];
    header[..name.len()].copy_from_slice(name);
    header[124..136].copy_from_slice(format!("{:011o}\0", payload.len()).as_bytes());
    header[156] = b'0';
    header[257..265].copy_from_slice(b"ustar\x0000");
    tar_checksum(&mut header);
    let mut archive = header.to_vec();
    archive.extend(payload);
    archive.resize(archive.len().next_multiple_of(512) + 1024, 0);
    archive
}

fn tar_checksum(header: &mut [u8]) {
    header[148..156].fill(b' ');
    let checksum: u32 = header.iter().map(|&byte| u32::from(byte)).sum();
    header[148..156].copy_from_slice(format!("{checksum:06o}\0 ").as_bytes());
}

fn put16(bytes: &mut [u8], offset: usize, value: u16) {
    bytes[offset..offset + 2].copy_from_slice(&value.to_le_bytes());
}

fn put32(bytes: &mut [u8], offset: usize, value: u32) {
    bytes[offset..offset + 4].copy_from_slice(&value.to_le_bytes());
}

#[test]
fn stego_reads_plain_metadata_and_shifted_tokens() {
    let token = b"example{hidden_text_42}";
    let mut image = png(1, 1, &zlib(&[0, 0, 0, 0]));
    let iend = image.split_off(image.len() - 12);
    png_chunk(
        &mut image,
        b"tEXt",
        &[b"Comment\0".as_slice(), token].concat(),
    );
    image.extend(iend);
    for (bytes, format) in [
        (image, "png-metadata"),
        (jpeg(2, token), "jpeg-comment"),
        (lsb_png_after(5, token), "stego-token"),
    ] {
        let (work, report) = analyze_stego(&bytes);
        let hit = finding(&report, format);
        assert_eq!(artifact(&work, &report, hit.output.unwrap()), token);
        if format == "stego-token" {
            assert_eq!(hit.stego.as_ref().unwrap().skip_bits, 5);
            assert_eq!(hit.status, Status::Heuristic);
        }
    }
}

#[test]
fn blue_lsb_msb_first_crosses_two_scanline_boundaries() {
    let text: &[u8; 25] = b"demo{blue_channel_msb_01}";
    let mut rows = vec![0u8; 64 * (1 + 96 * 3)];
    for i in 0..200 {
        let blue = (i / 96) * (1 + 96 * 3) + 1 + (i % 96) * 3 + 2;
        rows[blue] = 128 | ((text[i / 8] >> (7 - i % 8)) & 1);
    }
    let input = png(96, 64, &zlib(&rows));
    let (work, report) = analyze_stego(&input);
    let hit = finding(&report, "stego-token");
    let info = hit.stego.as_ref().unwrap();
    assert_eq!((info.channels, info.order), ("B", "rows"));
    assert_eq!(
        (info.bit_plane, info.bits_per_sample, info.skip_bits),
        (0, 1, 0)
    );
    assert!(!info.lsb_first);
    assert_eq!(info.derived_offset, Some(0));
    assert_eq!(artifact(&work, &report, hit.output.unwrap()), text);
}

#[test]
fn readable_lsb_is_a_single_hint_and_noise_stays_out_of_outputs() {
    let message = "Встречаемся завтра на вокзале";
    let (_, report) = analyze_stego(&lsb_png_after(4, message.as_bytes()));
    let hints: Vec<_> = report
        .findings
        .iter()
        .filter(|f| f.format == "stego-hint" && f.name.is_none())
        .collect();
    assert_eq!(hints.len(), 1);
    assert_eq!(hints[0].detail.as_deref(), Some(message));
    assert_eq!(hints[0].stego.as_ref().unwrap().skip_bits, 4);
    assert_eq!(report.artifacts.len(), 1);
    for bytes in [
        vec![0; 64],
        b"aaaaaaaa bbbbbbbb aaaaaaaa bbbbbbbb".to_vec(),
        (0..100u8).map(|i| i.wrapping_mul(173)).collect(),
    ] {
        let (_, report) = analyze_stego(&lsb_png(&bytes));
        assert_eq!(report.artifacts.len(), 1);
        assert!(
            !report
                .findings
                .iter()
                .any(|f| f.format == "stego-hint" && f.name.is_none())
        );
    }
}

#[test]
fn carves_text_formats_at_nonzero_offsets() {
    let json = br#"{"message":"independent sample","value":42}"#;
    let xml = b"<record><value>12345</value></record>";
    let url = b"https://example.org/path?q=42";
    let encoded = general_purpose::STANDARD.encode(json);
    let hex: String = xml.iter().map(|b| format!("{b:02x}")).collect();
    let mut carrier = vec![0; 1024 * 1024 - 9];
    for (index, data) in [encoded.as_bytes(), hex.as_bytes(), url, json, xml]
        .into_iter()
        .enumerate()
    {
        if index == 1 {
            carrier.resize(2 * 1024 * 1024 + 19, 0);
        }
        carrier.extend(data);
        carrier.extend([0; 17]);
    }
    let (work, report) = analyze_stego(&carrier);
    for (format, expected, ext) in [
        ("base64", json.as_slice(), "json"),
        ("hex", xml.as_slice(), "xml"),
        ("url", url.as_slice(), "url"),
        ("json", json.as_slice(), "json"),
        ("xml", xml.as_slice(), "xml"),
    ] {
        let hit = report
            .findings
            .iter()
            .find(|f| f.source == 0 && f.format == format && f.output.is_some())
            .unwrap();
        assert!(hit.offset >= 1024 * 1024 - 9);
        assert_eq!(artifact(&work, &report, hit.output.unwrap()), expected);
        assert!(
            report.artifacts[hit.output.unwrap()]
                .path
                .as_ref()
                .unwrap()
                .ends_with(ext)
        );
    }
    let mut hidden = vec![0; 1200];
    hidden.extend(encoded.as_bytes());
    let (work, report) = analyze_stego(&lsb_png_after(3, &hidden));
    let hit = finding(&report, "base64");
    assert_eq!(hit.stego.as_ref().unwrap().derived_offset, Some(1200));
    assert_eq!(
        hit.stego.as_ref().unwrap().derived_length,
        Some(encoded.len())
    );
    assert_eq!(artifact(&work, &report, hit.output.unwrap()), json);
}

#[test]
fn carves_deep_lsb_payloads_and_ignores_invalid_signatures() {
    let stream = gzip(b"embedded content past the initial search window");
    let offset = 4098;
    let mut hidden = vec![0; offset];
    hidden[257..264].copy_from_slice(b"\x1f\x8b\x08\xffbad");
    hidden.extend(&stream);
    hidden.extend([0; 31]);
    let (work, report) = analyze_stego(&lsb_png_after(3, &hidden));
    let payloads: Vec<_> = report
        .findings
        .iter()
        .filter(|finding| finding.format == "stego-payload")
        .collect();
    assert_eq!(payloads.len(), 1);
    let payload = payloads[0];
    let lsb = payload.stego.unwrap();
    assert_eq!(lsb.derived_offset, Some(offset));
    assert_eq!(lsb.derived_length, Some(stream.len()));
    assert_eq!(lsb.skip_bits, 3);
    assert_eq!(artifact(&work, &report, payload.output.unwrap()), stream);
    assert_eq!(report.artifacts.len(), 3);
}

#[test]
fn lsb_recipe_exports_exact_bytes_and_selected_plane() {
    let work = tempfile::tempdir().unwrap();
    let input = work.path().join("carrier.png");
    let recipe = work.path().join("recipe.json");
    let output = work.path().join("out");
    let bytes = b"\x00\xfd\x86\xc3\x11";
    fs::write(&input, lsb_png_after(4, bytes)).unwrap();
    fs::write(&recipe, br#"{"channels":"R","order":"rows","bit_plane":0,"skip_bits":4,"derived_length":5,"save_plane":true}"#).unwrap();
    let result = Command::new(env!("CARGO_BIN_EXE_unpaxer"))
        .args(["--native-only", "--lsb-recipe"])
        .arg(&recipe)
        .arg(&input)
        .arg("-o")
        .arg(&output)
        .output()
        .unwrap();
    assert!(result.status.success(), "{result:?}");
    assert_eq!(fs::read(output.join("000001.bin")).unwrap(), bytes);
    let plane = fs::read(output.join("000002.png")).unwrap();
    let mut decoder = png::Decoder::new(std::io::Cursor::new(plane))
        .read_info()
        .unwrap();
    let mut pixels = vec![0; decoder.output_buffer_size().unwrap()];
    assert_eq!(
        decoder.next_frame(&mut pixels).unwrap().color_type,
        png::ColorType::Grayscale
    );
    assert_eq!(&pixels[..4], &[0; 4]);
    for (i, &pixel) in pixels[4..44].iter().enumerate() {
        assert_eq!(pixel, 255 * ((bytes[i / 8] >> (7 - i % 8)) & 1));
    }
    assert_eq!(fs::read_dir(output).unwrap().count(), 3);
}
