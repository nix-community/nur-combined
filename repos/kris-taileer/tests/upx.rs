#![cfg(target_os = "linux")]

use std::fs;
use std::io::Write;
use std::path::Path;
use std::process::Command;

use flate2::Compression;
use flate2::write::GzEncoder;
use serde_json::Value;
use tempfile::TempDir;

const PAYLOAD: &[u8] = b"recovered from a self-generated packed executable\n";

#[test]
#[ignore = "requires cc, UPX, prlimit, and Bubblewrap with user namespaces"]
fn elf_upx_round_trip_and_recursive_extraction() {
    let work = tempfile::tempdir().unwrap();
    write_source(&work);
    checked(Command::new("cc").current_dir(work.path()).args([
        "fixture.c",
        "-O2",
        "-o",
        "original",
    ]));
    pack(&work, "original", "packed");
    let packed = fs::read(work.path().join("packed")).unwrap();
    fs::write(work.path().join("packed.gz"), gzip(&packed)).unwrap();

    let report = analyze(&work, "packed.gz", "out", &[], false);
    let outer_id = output(&report, 0, "gzip");
    let executable_id = output(&report, outer_id, "upx");
    let payload_id = output(&report, executable_id, "gzip");
    assert_eq!(
        artifact(&work, "out", &report, executable_id),
        fs::read(work.path().join("original")).unwrap()
    );
    assert_eq!(artifact(&work, "out", &report, payload_id), PAYLOAD);
    assert_eq!(fs::read(work.path().join("packed")).unwrap(), packed);
}

#[test]
#[ignore = "requires clang, lld-link, UPX, prlimit, and Bubblewrap with user namespaces"]
fn pe_upx_uses_a_verified_decoded_image_and_keeps_scanning_it() {
    let work = tempfile::tempdir().unwrap();
    build_pe(&work);
    pack(&work, "original.exe", "packed.exe");
    checked(Command::new("upx").current_dir(work.path()).args([
        "-d",
        "-qq",
        "-o",
        "reference.exe",
        "packed.exe",
    ]));

    let report = analyze(&work, "packed.exe", "out", &[], false);
    let executable_id = output(&report, 0, "upx");
    let payload_id = output(&report, executable_id, "gzip");
    assert_eq!(
        artifact(&work, "out", &report, executable_id),
        fs::read(work.path().join("reference.exe")).unwrap()
    );
    assert_eq!(artifact(&work, "out", &report, payload_id), PAYLOAD);

    let limited = analyze(
        &work,
        "packed.exe",
        "limited",
        &["--max-output-bytes", "32"],
        false,
    );
    let upx = finding(&limited, 0, "upx");
    assert_eq!(upx["status"], "limited", "{upx}");
    assert_eq!(upx["detail"], "decompressed byte budget", "{upx}");
    assert_eq!(limited["artifacts"].as_array().unwrap().len(), 1);
    assert_eq!(
        fs::read_dir(work.path().join("limited")).unwrap().count(),
        1
    );

    let fallback = analyze(&work, "packed.exe", "missing_tool", &[], true);
    let upx = finding(&fallback, 0, "upx");
    let attempt = &upx["decoder_attempts"][0];
    assert_eq!(attempt["decoder"], "external-upx");
    assert_eq!(attempt["status"], "unsupported", "{upx}");
    assert_eq!(attempt["detail"], "UPX backend requires upx on PATH");
    assert_eq!(finding(&fallback, 0, "upx-pe")["status"], "complete");
}

#[test]
#[ignore = "requires clang, lld-link, and UPX to generate fixtures"]
fn native_pe_upx_decodes_nrv_and_recovers_from_zeroed_metadata() {
    let work = tempfile::tempdir().unwrap();
    build_pe(&work);
    for method in ["nrv2b", "nrv2d", "nrv2e"] {
        let packed = format!("{method}.exe");
        let flag = format!("--{method}");
        checked(Command::new("upx").current_dir(work.path()).args([
            "-qq",
            &flag,
            "-o",
            &packed,
            "original.exe",
        ]));
        let intact = analyze(&work, &packed, method, &["--native-only"], true);
        assert_eq!(intact["options"]["native_only"], true);
        let step = finding(&intact, 0, "upx");
        assert_eq!(step["status"], "partial", "{step}");
        assert_eq!(step["upx_payload"]["method"], method.to_uppercase());
        let original = artifact(&work, method, &intact, step["output"].as_u64().unwrap());
        let header = step["upx_header"]["offset"].as_u64().unwrap() as usize;
        let mut bytes = fs::read(work.path().join(&packed)).unwrap();
        let data = step["upx_header"]["compressed"]["offset"].as_u64().unwrap() as usize;

        bytes[data] ^= 1;
        fs::write(work.path().join("invalid.exe"), &bytes).unwrap();
        let out = format!("{method}-invalid");
        let rejected = analyze(&work, "invalid.exe", &out, &["--native-only"], true);
        let step = finding(&rejected, 0, "upx");
        assert_eq!(step["status"], "rejected", "{step}");
        assert!(step["output"].is_null());
        assert_eq!(step["detail"], "UPX compressed Adler-32 mismatch");
        bytes[data] ^= 1;

        bytes[header..header + 4].fill(0);
        fs::write(work.path().join("magic.exe"), &bytes).unwrap();
        let out = format!("{method}-magic");
        let repaired = analyze(&work, "magic.exe", &out, &["--native-only"], true);
        let step = finding(&repaired, 0, "upx");
        assert_eq!(step["repair"]["before_hex"], "00000000", "{step}");
        assert_eq!(
            artifact(&work, &out, &repaired, step["output"].as_u64().unwrap()),
            original
        );

        bytes[header..header + 24].fill(0);
        fs::write(work.path().join("header.exe"), &bytes).unwrap();
        let out = format!("{method}-header");
        let recovered = analyze(&work, "header.exe", &out, &["--native-only"], true);
        let step = finding(&recovered, 0, "upx");
        assert_eq!(step["status"], "partial", "{step}");
        assert_eq!(step["upx_payload"]["method"], method.to_uppercase());
        assert!(step["upx_header"].is_null());
        let raw_id = step["output"].as_u64().unwrap();
        assert_eq!(artifact(&work, &out, &recovered, raw_id), original);
        assert_eq!(
            artifact(&work, &out, &recovered, output(&recovered, raw_id, "gzip")),
            PAYLOAD
        );
        assert_eq!(fs::read(work.path().join("header.exe")).unwrap(), bytes);
    }
}

#[test]
#[ignore = "requires clang, lld-link, and UPX to generate fixtures and a reference image"]
fn native_pe_rebuild_matches_reference_code_and_relocations() {
    let work = tempfile::tempdir().unwrap();
    fs::write(
        work.path().join("provider.c"),
        "__declspec(dllexport) int fixture_add(int x) { return x + 2; }\n",
    )
    .unwrap();
    fs::write(
        work.path().join("rich.c"),
        "__declspec(dllimport) int fixture_add(int);\n\
         int branch_fanout(void);\n\
         const volatile unsigned char filler[65536] = {1};\n\
         __declspec(noinline) int local(int x) { return fixture_add(x) + 1; }\n\
         int (*volatile relocated)(int) = local;\n\
         int start(void) { return relocated(filler[0]) + branch_fanout(); }\n",
    )
    .unwrap();
    fs::write(
        work.path().join("branches.s"),
        ".text\n.globl branch_fanout\nbranch_fanout:\n.rept 4096\ncallq target\n.endr\nretq\ntarget:\nxorl %eax,%eax\nretq\n",
    ).unwrap();
    for name in ["provider", "rich"] {
        checked(Command::new("clang").current_dir(work.path()).args([
            "--target=x86_64-pc-windows-msvc",
            "-ffreestanding",
            "-c",
            &format!("{name}.c"),
            "-o",
            &format!("{name}.obj"),
        ]));
    }
    checked(Command::new("clang").current_dir(work.path()).args([
        "--target=x86_64-pc-windows-msvc",
        "-c",
        "branches.s",
        "-o",
        "branches.obj",
    ]));
    checked(Command::new("lld-link").current_dir(work.path()).args([
        "/dll",
        "/noentry",
        "/nodefaultlib",
        "/out:provider.dll",
        "/implib:provider.lib",
        "provider.obj",
    ]));
    checked(Command::new("lld-link").current_dir(work.path()).args([
        "/entry:start",
        "/subsystem:console",
        "/nodefaultlib",
        "/out:rich.exe",
        "rich.obj",
        "branches.obj",
        "provider.lib",
    ]));
    checked(Command::new("upx").current_dir(work.path()).args([
        "-qq",
        "--nrv2b",
        "--filter=73",
        "-o",
        "packed.exe",
        "rich.exe",
    ]));
    checked(Command::new("upx").current_dir(work.path()).args([
        "-qq",
        "-d",
        "-o",
        "reference.exe",
        "packed.exe",
    ]));

    let clean = analyze(&work, "packed.exe", "clean", &["--native-only"], true);
    let intact = finding(&clean, 0, "upx");
    assert_eq!(intact["upx_header"]["filter"], 0x49, "{intact}");
    let header = intact["upx_header"]["offset"].as_u64().unwrap() as usize;
    let original = fs::read(work.path().join("packed.exe")).unwrap();
    let mut damaged = original.clone();
    damaged[header..header + 24].fill(0);
    fs::write(work.path().join("damaged.exe"), damaged).unwrap();
    let report = analyze(&work, "damaged.exe", "after", &["--native-only"], true);
    let id = output(&report, 0, "upx-pe");
    let rebuilt = artifact(&work, "after", &report, id);
    let auto = analyze(&work, "damaged.exe", "auto", &[], false);
    assert_eq!(
        finding(&auto, 0, "upx")["decoder_attempts"][0]["status"],
        "rejected"
    );
    assert_eq!(
        artifact(&work, "auto", &auto, output(&auto, 0, "upx-pe")),
        rebuilt
    );
    let reference = fs::read(work.path().join("reference.exe")).unwrap();
    assert_eq!(
        rebuilt,
        artifact(&work, "clean", &clean, output(&clean, 0, "upx-pe"))
    );
    assert_eq!(rebuilt.len(), reference.len());
    let sections = report["artifacts"][id as usize]["pe"]["sections"]
        .as_array()
        .unwrap();
    for section in sections {
        if matches!(
            section["name"].as_str().unwrap(),
            ".text" | ".data" | ".pdata" | ".reloc"
        ) {
            let offset = section["raw"]["offset"].as_u64().unwrap() as usize;
            let size = section["raw"]["length"].as_u64().unwrap() as usize;
            assert_eq!(
                &rebuilt[offset..offset + size],
                &reference[offset..offset + size],
                "{}",
                section["name"]
            );
        }
    }
    let fixups = &finding(&report, 0, "upx-pe")["pe_fixups"];
    assert!(fixups["branch_targets"].as_u64().unwrap() > 0);
    assert_eq!(fixups["import_modules"], 1);
    assert_eq!(fixups["import_thunks"], 1);
    assert_eq!(fixups["relocations"], 1);
    assert_eq!(imports(&rebuilt), imports(&reference));
    assert_eq!(
        imports(&rebuilt),
        vec![(b"provider.dll".to_vec(), b"fixture_add".to_vec())]
    );
    let comparison = &report["pe_comparisons"][0];
    assert_eq!(comparison["source_size"], original.len());
    assert_eq!(comparison["output_size"], rebuilt.len());
    assert_ne!(
        comparison["packed_entry_rva"],
        comparison["unpacked_entry_rva"]
    );
    let mut erased = original;
    erased[header..header + 32].fill(0);
    fs::write(work.path().join("erased.exe"), erased).unwrap();
    let erased = analyze(&work, "erased.exe", "no_header", &["--native-only"], true);
    assert_eq!(
        artifact(&work, "no_header", &erased, output(&erased, 0, "upx-pe")),
        rebuilt
    );

    let limited = analyze(
        &work,
        "damaged.exe",
        "raw_only",
        &["--native-only", "--max-outputs", "1"],
        true,
    );
    let rebuild = finding(&limited, 0, "upx-pe");
    assert_eq!(rebuild["status"], "limited");
    assert_eq!(rebuild["intermediate"], 1);
    assert!(rebuild["output"].is_null());
    assert_eq!(limited["artifacts"].as_array().unwrap().len(), 2);
    assert!(limited["pe_comparisons"].as_array().unwrap().is_empty());
}

fn imports(file: &[u8]) -> Vec<(Vec<u8>, Vec<u8>)> {
    let word = |offset| u32::from_le_bytes(file[offset..offset + 4].try_into().unwrap()) as usize;
    let pe = word(60);
    let count = u16::from_le_bytes(file[pe + 6..pe + 8].try_into().unwrap()) as usize;
    let header = pe + 24;
    let opt_size = u16::from_le_bytes(file[pe + 20..pe + 22].try_into().unwrap()) as usize;
    let resolve = |rva: usize| {
        (0..count)
            .find_map(|i| {
                let section = header + opt_size + 40 * i;
                let within = rva.checked_sub(word(section + 12))?;
                (within < word(section + 16)).then(|| word(section + 20) + within)
            })
            .unwrap()
    };
    let name = |position| file[position..].split(|&b| b == 0).next().unwrap().to_vec();
    let mut found = Vec::new();
    let mut descriptor = resolve(word(header + 112 + 8));
    while word(descriptor + 12) != 0 {
        let dll = name(resolve(word(descriptor + 12)));
        let mut rva = word(descriptor);
        if rva == 0 {
            rva = word(descriptor + 16);
        }
        let mut offset = resolve(rva);
        while word(offset) != 0 {
            assert_eq!(word(offset + 4), 0);
            found.push((dll.clone(), name(resolve(word(offset)) + 2)));
            offset += 8;
        }
        descriptor += 20;
    }
    found
}

fn build_pe(work: &TempDir) {
    write_source(work);
    checked(Command::new("clang").current_dir(work.path()).args([
        "--target=x86_64-pc-windows-msvc",
        "-ffreestanding",
        "-c",
        "fixture.c",
        "-o",
        "fixture.obj",
    ]));
    checked(Command::new("lld-link").current_dir(work.path()).args([
        "/entry:start",
        "/subsystem:console",
        "/nodefaultlib",
        "/out:original.exe",
        "fixture.obj",
    ]));
}

fn write_source(work: &TempDir) {
    let bytes = gzip(PAYLOAD)
        .into_iter()
        .map(|byte| byte.to_string())
        .collect::<Vec<_>>()
        .join(",");
    let source = format!(
        "const unsigned char sample[] = {{{bytes}}};\n\
         const volatile unsigned char data[65536] = {{1}};\n\
         int start(void) {{ return sample[data[0]]; }}\n\
         int main(void) {{ return start(); }}\n"
    );
    fs::write(work.path().join("fixture.c"), source).unwrap();
}

fn pack(work: &TempDir, original: &str, packed: &str) {
    checked(
        Command::new("upx")
            .current_dir(work.path())
            .args(["-qq", "-o", packed, original]),
    );
}

fn analyze(work: &TempDir, file: &str, output: &str, extra: &[&str], empty_path: bool) -> Value {
    let mut command = Command::new(env!("CARGO_BIN_EXE_unpaxer"));
    command
        .current_dir(work.path())
        .args([file, "-o", output, "--json"])
        .args(extra);
    if empty_path {
        command.env("PATH", "/nonexistent-unpaxer-test");
    }
    let stdout = checked(&mut command);
    serde_json::from_slice(&stdout).unwrap()
}

fn finding<'a>(report: &'a Value, source: u64, format: &str) -> &'a Value {
    report["findings"]
        .as_array()
        .unwrap()
        .iter()
        .find(|entry| entry["source"] == source && entry["format"] == format)
        .unwrap_or_else(|| panic!("{format} (source {source}) absent from {report}"))
}

fn output(report: &Value, source: u64, format: &str) -> u64 {
    let item = finding(report, source, format);
    assert_eq!(item["status"], "complete", "{item}");
    item["output"].as_u64().unwrap()
}

fn artifact(work: &TempDir, dir: &str, report: &Value, id: u64) -> Vec<u8> {
    let name = report["artifacts"][id as usize]["path"].as_str().unwrap();
    fs::read(work.path().join(Path::new(dir)).join(name)).unwrap()
}

fn checked(command: &mut Command) -> Vec<u8> {
    let output = command
        .output()
        .unwrap_or_else(|error| panic!("{command:?}: {error}"));
    assert!(
        output.status.success(),
        "{command:?}: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    output.stdout
}

fn gzip(data: &[u8]) -> Vec<u8> {
    let mut writer = GzEncoder::new(Vec::new(), Compression::default());
    writer.write_all(data).unwrap();
    writer.finish().unwrap()
}
