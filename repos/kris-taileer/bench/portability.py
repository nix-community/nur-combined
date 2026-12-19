import argparse
from difflib import unified_diff
import gzip
from hashlib import file_digest
import json
from os import fstat
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo
import zlib

from corpus import Case, corpus, sha, zip_bytes


CASE_OPTIONS = {
    "gzip-output-limit": ["--max-output-bytes", "1"],
    "png-stego": ["--stego"],
    "png-stego-hint": ["--stego"],
}

EXPECTED_FINDINGS = {
    "7z-unicode-link": [("7z-entry", "complete", 0)],
    "embedded-gzip": [("gzip", "complete", 65535)],
    "gzip-output-limit": [("gzip", "limited", 0)],
    "png-stego": [("stego-payload", "complete", 0)],
    "png-stego-hint": [("stego-hint", "heuristic", 0)],
    "truncated-gzip": [("gzip", "rejected", 0)],
    "zip-missing-directory": [("zip", "partial", 0)],
    "zlib-dictionary": [("zlib", "unsupported", 0)],
}


def json_text(data):
    return json.dumps(data, indent=2, sort_keys=True) + "\n"


def stego_png(stream):
    width = 37
    bits = [byte >> bit & 1 for byte in stream for bit in range(7, -1, -1)]
    height = (len(bits) + width) // width
    bits.extend([0] * (width * height - len(bits)))
    pixels = b"".join(b"\0" + b"".join(bytes((100 | bit, 120, 140)) for bit in bits[start:start + width])
                      for start in range(0, len(bits), width))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    image = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
    image += chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b"")
    return image


def seven_with_unicode_link():
    payload = b"Content for a Unicode archive member.\n"
    name = "данные.txt"
    with TemporaryDirectory(prefix="unpaxer-archive-") as temporary:
        workspace = Path(temporary)
        (workspace / name).write_bytes(payload)
        (workspace / "link").symlink_to(name)
        subprocess.run(["7z", "a", "-bd", "-bso0", "-mtm=off", "-mtc=off", "-mta=off",
                        "-snl", "fixture.7z", "link", name],
                       cwd=workspace, check=True, capture_output=True, timeout=30)
        return Case("7z-unicode-link", (workspace / "fixture.7z").read_bytes(), (payload,))


def freeze(destination):
    cases = corpus()
    names = {case.name for case in cases}
    required = {"zstd", "lz4", "embedded-7z", "embedded-rar5"} | {
        f"embedded-{name}" for name in ("jpeg", "png", "gif", "webp", "bmp", "tiff", "ico", "avif", "heif")
    }
    if missing := required - names:
        raise ValueError(f"missing fixture generators for {sorted(missing)}")
    repeated = b"Identical bytes at distinct positions in an archive.\n"
    entries = [("a.txt", repeated), ("данные.txt", repeated)]
    payload = b"Hidden payload with known contents.\n" * 7
    stream = zlib.compress(payload)
    dictionary = zlib.compressobj(zdict=b"known contents")
    cases.extend((
        Case("zip-duplicate-content", zip_bytes(entries), (repeated,)),
        Case("png-stego", stego_png(stream), (payload,), (stream,)),
        Case("png-stego-hint", stego_png(b"A forensic hint in the red sample bits.\n"), ()),
        Case("gzip-output-limit", gzip.compress(payload, mtime=0), ()),
        Case("zlib-dictionary", dictionary.compress(payload) + dictionary.flush(), ()),
        seven_with_unicode_link(),
    ))
    manifest = {}
    with ZipFile(destination, "w") as bundle:
        for case in sorted(cases, key=lambda case: case.name):
            bundle.writestr(ZipInfo(f"inputs/{case.name}"), case.data, ZIP_DEFLATED)
            manifest[case.name] = {
                "input_sha256": sha(case.data),
                "expected": sorted(map(sha, case.expected)),
                "intermediates": sorted(map(sha, case.intermediates)),
                "options": CASE_OPTIONS.get(case.name, []),
            }
        bundle.writestr(ZipInfo("manifest.json"), json_text(manifest), ZIP_DEFLATED)
    print(f"Froze {len(manifest)} cases in {destination}")


def inspect(source, target, case):
    report = json.loads((target / "report.json").read_bytes())
    if report["options"]["native_only"] is not True:
        raise ValueError(f"{source.name}: native-only mode was not reported")
    files = {entry.name: entry for entry in target.iterdir() if entry.name != "report.json"}
    by_id = {}
    outputs = set()
    for artifact in report["artifacts"]:
        artifact_id = artifact["id"]
        if artifact_id == 0:
            if artifact["path"] is not None or artifact["depth"] != 0:
                raise ValueError(f"{source.name}: invalid source artifact")
            path = source
            digest = case["input_sha256"]
        else:
            path = files.pop(artifact["path"], None)
            if path is None or not path.is_file() or path.is_symlink():
                raise ValueError(f"{source.name}: invalid output path {artifact['path']!r}")
            digest = artifact["sha256"]
            outputs.add(digest)
        with path.open("rb") as stream:
            size = fstat(stream.fileno()).st_size
            actual = file_digest(stream, "sha256").hexdigest()
        if digest != actual or artifact["size"] != size or artifact_id in by_id:
            raise ValueError(f"{source.name}: invalid artifact {artifact_id}")
        by_id[artifact_id] = {"sha256": digest, "size": size, "depth": artifact["depth"]}
    if 0 not in by_id:
        raise ValueError(f"{source.name}: missing source artifact")
    if files:
        raise ValueError(f"{source.name}: unreported outputs {sorted(files)}")
    expected = set(case["expected"])
    if missing := expected - outputs:
        raise ValueError(f"{source.name}: missing output hashes {sorted(missing)}")
    if extra := outputs - expected - set(case["intermediates"]):
        raise ValueError(f"{source.name}: unexpected output hashes {sorted(extra)}")

    findings = []
    root_findings = set()
    for finding in report["findings"]:
        item = {key: finding.get(key) for key in (
            "format", "profile", "offset", "span", "container_offset", "status", "name",
            "link_target", "repair", "stego",
        )}
        for field in ("source", "output", "intermediate"):
            item[field] = by_id[finding[field]]["sha256"] if field in finding else None
        item["decoder_attempts"] = [
            (attempt["decoder"], attempt["status"]) for attempt in finding.get("decoder_attempts", ())
        ]
        if finding["source"] == 0:
            root_findings.add((item["format"], item["status"], item["offset"]))
        findings.append(item)

    if missing := set(EXPECTED_FINDINGS.get(source.name, ())) - root_findings:
        raise ValueError(f"{source.name}: missing expected findings {sorted(missing)}")
    if source.name == "7z-unicode-link" and not any(
        item["format"] == "7z-entry" and item["name"] == "link" and item["link_target"] == "данные.txt"
        and item["output"] is None and item["status"] == "complete" for item in findings
    ):
        raise ValueError("7z Unicode link metadata is missing or incorrect")
    if source.name == "zip-duplicate-content":
        aliases = [(item["name"], item["offset"], item["status"]) for item in findings
                   if item["format"] == "zip-entry" and item["output"] in expected]
        with ZipFile(source) as archive:
            members = [(entry.filename, entry.header_offset, "complete") for entry in archive.infolist()]
        if sorted(aliases) != sorted(members):
            raise ValueError("duplicate ZIP members lost their distinct offsets")
    return {"artifacts": sorted(by_id.values(), key=json_text), "findings": sorted(findings, key=json_text)}


def check(bundle_path, binary, destination):
    results = {}
    binary = binary.resolve()
    with ZipFile(bundle_path) as bundle, TemporaryDirectory(prefix="unpaxer-ci-") as temporary:
        workspace = Path(temporary) / "Входные файлы"
        workspace.mkdir()
        manifest = json.loads(bundle.read("manifest.json"))
        if not manifest:
            raise ValueError("empty portability corpus")
        if missing := EXPECTED_FINDINGS.keys() - manifest.keys():
            raise ValueError(f"missing required corpus cases {sorted(missing)}")
        for name, case in manifest.items():
            source = workspace / name
            data = bundle.read(f"inputs/{name}")
            if sha(data) != case["input_sha256"]:
                raise ValueError(f"{name}: input hash differs from the corpus manifest")
            source.write_bytes(data)
            target = workspace / f"{name} результат"
            subprocess.run([binary, "--native-only", *case["options"], source, "-o", target],
                           check=True, stdout=subprocess.DEVNULL, timeout=90)
            results[name] = inspect(source, target, case)
    destination.write_text(json_text(results), encoding="utf-8")
    print(f"Checked {len(results)} corpus cases with {sum(len(case['findings']) for case in results.values())} findings")


def compare(baseline, *candidates):
    expected = json.loads(baseline.read_bytes())
    if not expected:
        raise ValueError(f"{baseline.name}: empty portability results")
    failed = False
    for candidate in candidates:
        actual = json.loads(candidate.read_bytes())
        for name in sorted(expected.keys() | actual.keys()):
            if expected.get(name) == actual.get(name):
                continue
            failed = True
            diff = unified_diff(json_text(expected.get(name)).splitlines(), json_text(actual.get(name)).splitlines(),
                                f"{baseline.name}/{name}", f"{candidate.name}/{name}", lineterm="")
            print("\n".join(diff))
    if failed:
        raise SystemExit(1)
    print(f"Matched {len(expected)} cases across {1 + len(candidates)} targets")


def main():
    parser = argparse.ArgumentParser(description="Check unpacking results across operating systems.")
    commands = parser.add_subparsers(dest="command", required=True)
    for action, function, arguments in (
        ("freeze", freeze, ("destination",)),
        ("check", check, ("bundle", "binary", "destination")),
        ("compare", compare, ("linux", "windows", "macos")),
    ):
        command = commands.add_parser(action)
        command.set_defaults(function=function)
        for argument in arguments:
            command.add_argument(argument, type=Path)
    args = vars(parser.parse_args())
    function = args.pop("function")
    args.pop("command")
    function(*args.values())


if __name__ == "__main__":
    main()
