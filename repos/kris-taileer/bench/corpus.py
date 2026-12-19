import argparse
import bz2
import gzip
import hashlib
import io
import json
import lzma
import math
import os
from pathlib import Path
import shutil
import statistics
import struct
import subprocess
import sys
import tarfile
import tempfile
import time
import zipfile
import zlib
from dataclasses import dataclass


@dataclass(frozen=True)
class Case:
    name: str
    data: bytes
    expected: tuple[bytes, ...]
    intermediates: tuple[bytes, ...] = ()


def zip_bytes(entries, compression=zipfile.ZIP_DEFLATED):
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, "w") as archive:
        for name, payload in entries:
            info = zipfile.ZipInfo(name, date_time=(2024, 1, 1, 0, 0, 0))
            info.compress_type = compression
            archive.writestr(info, payload)
    return stream.getvalue()


def tar_bytes(entries, archive_format=tarfile.USTAR_FORMAT):
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream, mode="w", format=archive_format) as archive:
        for name, payload in entries:
            info = tarfile.TarInfo(name)
            info.size = len(payload)
            archive.addfile(info, io.BytesIO(payload))
    return stream.getvalue()


def corpus():
    text = b"A verified payload for UNpaXer.\n" * 19
    second = b"Independent sibling payload\n"
    gz = gzip.compress(text, mtime=0)
    z = zip_bytes((("alpha.txt", text), ("beta.txt", second)))
    archive_tar = tar_bytes((("alpha.txt", text), ("beta.txt", second)))
    gnu_tar = tar_bytes((("very/long/directory/alpha.txt", text),), tarfile.GNU_FORMAT)
    xz = lzma.compress(text)
    bzip = bz2.compress(text)
    zip64_limit = zipfile.ZIP64_LIMIT
    try:
        zipfile.ZIP64_LIMIT = 1
        zip64 = zip_bytes((("alpha.txt", text), ("beta.txt", second)))
    finally:
        zipfile.ZIP64_LIMIT = zip64_limit
    wrp = bytes.fromhex(
        "57525031021b000000b1c9fddd397c9c04715e3c04396c458d052ce5c53974cf802bac0748096c07"
    )
    wrp_payload = bytes((0x40 + i if i < 8 else 0x47 if i < 16 else i * i) % 256 for i in range(24))
    dump = b"Report follows\n" + b"".join(
        f"  {pos:04d}: {wrp[pos:pos+16].hex(' ')}\n".encode()
        for pos in range(0, len(wrp), 16)
    )
    large = text * 1700
    cases = [
        Case("zip", z, (text, second)),
        Case("zip-damaged-magic", b"BAD!" + z[4:], (text, second)),
        Case("zip-missing-directory", z[: z.index(b"PK\x01\x02")], (text, second)),
        Case("zip64", zip64, (text, second)),
        Case("zip-bzip2", zip_bytes((("alpha.txt", text),), zipfile.ZIP_BZIP2), (text,)),
        Case("gzip", gz, (text,)),
        Case("gzip-damaged-magic", b"??" + gz[2:], (text,)),
        Case("embedded-gzip", b"A" * 65535 + gz + b"after", (text,)),
        Case("gzip-members", gz + gzip.compress(second, mtime=0), (text, second)),
        Case("gzip-large-expansion", gzip.compress(large, mtime=0), (large,)),
        Case("gzip-zip", gzip.compress(z, mtime=0), (text, second), (z,)),
        Case("zlib", zlib.compress(text), (text,)),
        Case("xz", xz, (text,)),
        Case("xz-damaged-magic", b"broken" + xz[6:], (text,)),
        Case("bzip2", bzip, (text,)),
        Case("tar", archive_tar, (text, second)),
        Case("tar-gnu", b"prefix" + gnu_tar + b"suffix", (text,)),
        Case("tar-xz", lzma.compress(archive_tar), (text, second), (archive_tar,)),
        Case("wrp1", wrp, (wrp_payload,)),
        Case("wrp1-hexdump", dump, (wrp_payload,), (wrp,)),
        Case("wrp1-damaged-magic", b"\0" * 4 + wrp[4:], (wrp_payload,)),
        Case("unknown-bytes", hashlib.shake_256(b"UNpaXer corpus v1").digest(100_000), ()),
        Case("false-markers", b"WRP1 marker only PK\x05\x06.\n", ()),
        Case("truncated-gzip", gz[:-5], ()),
        Case("truncated-xz", xz[:-5], ()),
        Case("truncated-bzip2", bzip[:-5], ()),
        Case("corrupt-tar-header", b"#" + gnu_tar[1:], ()),
        Case("corrupt-wrp-crc", wrp[:9] + bytes([wrp[9] ^ 1]) + wrp[10:], ()),
    ]
    for tool, args in [("zstd", ["-q", "-c"]), ("lz4", ["-q", "-c"])]:
        path = shutil.which(tool)
        if path:
            encoded = subprocess.run([path, *args], input=text, capture_output=True, check=True).stdout
            cases.append(Case(tool, encoded, (text,)))
            cases.append(Case(f"truncated-{tool}", encoded[:-5], ()))
        else:
            print(f"Skipping optional {tool} fixture generator", file=sys.stderr)
    return cases + image_cases() + native_archive_cases()


def native_archive_cases():
    payload = b"Known content inside a locally generated archive.\n" * 19
    name = b"sample.txt"
    prefix = b"\x88" * 65534

    def rar4_record(kind, flags, data):
        header = struct.pack("<BHH", kind, flags, 7 + len(data)) + data
        return struct.pack("<H", zlib.crc32(header) & 0xffff) + header

    file_header = struct.pack(
        "<IIBIIBBHI", len(payload), len(payload), 3, zlib.crc32(payload),
        0, 20, 0x30, len(name), 0o100644,
    ) + name
    archives = {
        "rar4": b"Rar!\x1a\x07\x00" + rar4_record(0x73, 0, b"\x00" * 6)
        + rar4_record(0x74, 0x8000, file_header) + payload + rar4_record(0x7b, 0, b""),
    }
    with tempfile.TemporaryDirectory(prefix="unpaxer-native-archives-") as workspace:
        parent = Path(workspace)
        filename_in_archive = "вложение.txt"
        (parent / filename_in_archive).write_bytes(payload)
        for kind, tool, flags, extension in [
            ("7z", "7z", ["a", "-bd", "-bso0", "-mtm=off", "-mtc=off", "-mta=off"], "7z"),
            ("rar5", "rar", ["a", "-idq", "-ep"], "rar"),
        ]:
            if binary := shutil.which(tool):
                filename = f"fixture.{extension}"
                subprocess.run([binary, *flags, filename, filename_in_archive], cwd=parent,
                               check=True, capture_output=True, timeout=30)
                archives[kind] = (parent / filename).read_bytes()
            else:
                print(f"Skipping optional {kind} fixture generator", file=sys.stderr)
    cases = []
    for kind, archive in archives.items():
        cases.append(Case(f"embedded-{kind}", prefix + archive + b"suffix", (payload,)))
        crc = 7 if kind == "rar4" else 8
        damaged = archive[:crc] + bytes([archive[crc] ^ 1]) + archive[crc + 1:]
        cases.append(Case(f"corrupt-{kind}-header", prefix + damaged, ()))
    return cases


def image_cases():
    magick = shutil.which("magick")
    if not magick:
        print("Skipping optional ImageMagick fixture generator", file=sys.stderr)
        return []
    cases = []
    generated = {}
    prefix = b"\xcd" * (65536 - 2)
    with tempfile.TemporaryDirectory(prefix="unpaxer-images-") as workspace:
        for kind in ("jpeg", "png", "gif", "webp", "bmp", "tiff", "ico", "avif", "heif"):
            fixture = Path(workspace) / f"fixture.{kind}"
            result = subprocess.run(
                [magick, "-size", "32x24", "gradient:orange-purple", "-strip", fixture],
                capture_output=True, timeout=30,
            )
            if result.returncode:
                print(f"Skipping optional {kind} fixture: encoder unavailable", file=sys.stderr)
                continue
            image = fixture.read_bytes()
            generated[kind] = image
            cases.append(Case(f"embedded-{kind}", prefix + image + b"suffix", (image,)))
            cases.append(Case(f"truncated-{kind}", prefix + image[:len(image) // 2], ()))
    if all(kind in generated for kind in ("jpeg", "png", "gif", "webp")):
        images = tuple(generated[kind] for kind in ("png", "jpeg", "gif", "webp"))
        cases.append(Case("mixed-image-trailers", b"".join(images), images[1:]))
    if png := generated.get("png"):
        cases.append(Case("corrupt-png-crc", prefix + png[:-1] + bytes([png[-1] ^ 1]), ()))
    cases.append(Case("non-image-ftyp", b"\x00\x00\x00\x14ftypisom\x00\x00\x00\x00isom", ()))
    return cases


def sha(data):
    return hashlib.sha256(data).hexdigest()


def run_case(binary, source, target):
    started = time.perf_counter()
    with tempfile.TemporaryFile() as stderr:
        with subprocess.Popen(
            [binary, "--native-only", source, "-o", target],
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=stderr,
        ) as process:
            if hasattr(os, "wait4"):
                _, status, usage = os.wait4(process.pid, 0)
                process.returncode = os.waitstatus_to_exitcode(status)
                peak_rss = usage.ru_maxrss // (1024 if sys.platform == "darwin" else 1)
            else:
                process.wait()
                peak_rss = None
            elapsed = (time.perf_counter() - started) * 1000
            if process.returncode != 0:
                stderr.seek(0)
                raise RuntimeError(f"{binary} exit {process.returncode}: {stderr.read(4096)!r}")
    report = json.loads((target / "report.json").read_bytes())
    artifacts = set()
    for artifact in report["artifacts"][1:]:
        digest = hashlib.sha256()
        with (target / artifact["path"]).open("rb") as extracted:
            for block in iter(lambda: extracted.read(64 * 1024), b""):
                digest.update(block)
        actual = digest.hexdigest()
        if actual != artifact["sha256"]:
            raise RuntimeError(f"reported artifact hash does not match disk output: {source.name}")
        artifacts.add(actual)
    return artifacts, elapsed, peak_rss


def evaluate(binary, cases, workspace, runs):
    details = []
    timings = []
    memory = []
    for case in cases:
        source = workspace / case.name
        source.write_bytes(case.data)
        want = {sha(payload) for payload in case.expected}
        allowed = want | {sha(payload) for payload in case.intermediates}
        missing = set()
        extra = set()
        for index in range(runs):
            target = workspace / f"{case.name}.out.{index}"
            found, elapsed, peak_rss = run_case(binary, source, target)
            timings.append(elapsed)
            if peak_rss is not None:
                memory.append(peak_rss)
            missing |= want - found
            extra |= found - allowed
        details.append({
            "case": case.name, "positive": bool(want), "input_bytes": len(case.data),
            "input_sha256": sha(case.data), "expected": sorted(want),
            "missing": sorted(missing), "unexpected": sorted(extra), "passed": not missing and not extra,
        })
    ordered = sorted(timings)
    return {
        "binary": str(binary),
        "runs_per_case": runs,
        "passed": sum(row["passed"] for row in details),
        "case_count": len(details),
        "positive_passed": sum(row["positive"] and row["passed"] for row in details),
        "positive_count": sum(row["positive"] for row in details),
        "negative_with_output": sum(not row["positive"] and bool(row["unexpected"]) for row in details),
        "negative_count": sum(not row["positive"] for row in details),
        "median_ms": round(statistics.median(timings), 3),
        "p95_ms": round(ordered[math.ceil(len(ordered) * 0.95) - 1], 3),
        "max_rss_kib": max(memory) if memory else None,
        "cases": details,
    }


def main():
    parser = argparse.ArgumentParser(description="Run an offline corpus with known payload bytes and report extraction quality.")
    parser.add_argument("--binary", type=Path, default=Path("target/release/unpaxer"))
    parser.add_argument("--compare", type=Path, help="Optional earlier UNpaXer binary")
    parser.add_argument("--runs", type=int, default=1)
    parser.add_argument("--json-out", type=Path)
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("--runs must be positive")
    cases = corpus()
    with tempfile.TemporaryDirectory(prefix="unpaxer-corpus-") as temp:
        outputs = {}
        for name, binary in (("baseline", args.compare), ("current", args.binary)):
            if binary is None:
                continue
            dest = Path(temp) / name
            dest.mkdir()
            outputs[name] = evaluate(binary.resolve(), cases, dest, args.runs)
            report = outputs[name]
            print(f"{name} {report['passed']}/{report['case_count']} cases, "
                  f"{report['positive_passed']}/{report['positive_count']} extraction cases, "
                  f"{report['negative_with_output']}/{report['negative_count']} false-positive cases")
            print(f"  Median {report['median_ms']} ms, p95 {report['p95_ms']} ms, "
                  f"peak RSS {report['max_rss_kib']} KiB")
            for row in report["cases"]:
                if not row["passed"]:
                    print(f"  {row['case']} missed {len(row['missing'])}, unexpected {len(row['unexpected'])}")
    if args.json_out:
        args.json_out.write_text(json.dumps({"corpus_version": 4, **outputs}, indent=2) + "\n")
    return int(outputs["current"]["passed"] != outputs["current"]["case_count"])


if __name__ == "__main__":
    sys.exit(main())
