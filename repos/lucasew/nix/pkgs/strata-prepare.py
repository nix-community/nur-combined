#!/usr/bin/env python3
"""Download the Qwen4-35B-A3B GSQ-RCO-IQ2_S files, prepare them for Strata, and write its run config."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

import certifi
import requests

BUILD = "GSQ-RCO-IQ2_S"
CONTEXT_LIMIT = 262144
SPEC_K = 3
MTP_MODE = "auto"
EFFORT = "high"
KV_FORMAT = "q4_0"
HASH_CHUNK = 8 * 1024 * 1024
DOWNLOAD_CHUNK = 1024 * 1024
MAX_STALLED_ATTEMPTS = 8

SHARE = Path(__file__).resolve().parent
ROOT = SHARE / "terminal"
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from strata_control import qwen4_family  # noqa: E402

PACK_FILES = (
    "native_experts.txt",
    "tokenizer/vocab.json",
    "tokenizer/merges.txt",
    "tokenizer/token_type.json",
    "tokenizer/tokenizer.json",
    "tokenizer/chat_template.jinja",
)
MTP_FILES = (
    "dense.bin",
    "dense.txt",
    "experts.bin",
    "experts.txt",
)


def log(message: str) -> None:
    print(f"[strata-prepare] {message}", flush=True)


def child_env() -> dict[str, str]:
    env = dict(os.environ)
    entries = [str(ROOT)]
    entries.extend(entry for entry in sys.path if entry)
    existing = env.get("PYTHONPATH")
    if existing:
        entries.extend(part for part in existing.split(os.pathsep) if part)
    unique = []
    for entry in entries:
        if entry and entry not in unique:
            unique.append(entry)
    env["PYTHONPATH"] = os.pathsep.join(unique)
    return env


def run(command: list[str]) -> None:
    log("running: " + " ".join(command))
    subprocess.run(command, check=True, env=child_env())


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        while True:
            chunk = handle.read(HASH_CHUNK)
            if not chunk:
                break
            digest.update(chunk)
    return digest.hexdigest()


def hf_endpoint() -> str:
    return (os.environ.get("HF_ENDPOINT") or "").strip().rstrip("/") or "https://huggingface.co"


def file_url(role: str) -> str:
    repo, revision = qwen4_family.gguf_source(BUILD, role)
    remote = qwen4_family.gguf_remote(BUILD)[role]
    return f"{hf_endpoint()}/{repo}/resolve/{revision or 'main'}/{remote}"


def verified_marker(dest: Path, marker: Path, size: int, sha256: str) -> bool:
    try:
        stat = dest.stat()
        data = json.loads(marker.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return False
    return (
        stat.st_size == size
        and data.get("size") == size
        and data.get("mtime_ns") == stat.st_mtime_ns
        and data.get("sha256") == sha256
    )


def write_verified_marker(dest: Path, marker: Path, sha256: str) -> None:
    stat = dest.stat()
    tmp = marker.with_name(marker.name + ".tmp")
    tmp.write_text(
        json.dumps({"size": stat.st_size, "mtime_ns": stat.st_mtime_ns, "sha256": sha256}),
        encoding="utf-8",
    )
    os.replace(tmp, marker)


def ensure_download(role: str, models: Path) -> Path:
    name, size, sha256 = qwen4_family.gguf_files(BUILD)[role]
    dest = models / name
    marker = dest.with_name(dest.name + ".verified")

    if dest.is_file():
        if verified_marker(dest, marker, size, sha256):
            return dest
        actual_size = dest.stat().st_size
        if actual_size != size:
            raise RuntimeError(
                f"{dest} has size {actual_size}, expected {size}; remove it to download again"
            )
        actual = sha256_file(dest)
        if actual != sha256:
            raise RuntimeError(
                f"{dest} has sha256 {actual}, expected {sha256}; remove it to download again"
            )
        write_verified_marker(dest, marker, sha256)
        return dest

    part = dest.with_name(dest.name + ".part")
    if part.is_file() and part.stat().st_size > size:
        raise RuntimeError(
            f"{part} is larger than the expected {size} bytes; remove it to download again"
        )
    if part.is_file() and part.stat().st_size == size:
        actual = sha256_file(part)
        if actual != sha256:
            raise RuntimeError(
                f"{part} has sha256 {actual}, expected {sha256}; remove it to download again"
            )
        os.replace(part, dest)
        write_verified_marker(dest, marker, sha256)
        return dest

    url = file_url(role)
    log(f"downloading {name} ({size / 1e9:.1f} GB)")
    stalled = 0
    while True:
        offset = part.stat().st_size if part.is_file() else 0
        if offset > size:
            raise RuntimeError(f"{part} exceeds the expected {size} bytes")
        headers = {"Accept-Encoding": "identity"}
        if offset:
            headers["Range"] = f"bytes={offset}-"
        wrote = False
        try:
            with requests.get(
                url,
                headers=headers,
                stream=True,
                timeout=(30, 120),
                verify=certifi.where(),
            ) as response:
                status = response.status_code
                if status == 416:
                    if offset == size:
                        break
                    part.unlink(missing_ok=True)
                    stalled += 1
                    error = f"HTTP 416 at offset {offset}"
                elif 400 <= status < 500 and status not in (408, 429):
                    raise RuntimeError(f"download of {name} failed with HTTP {status}: {url}")
                elif status in (200, 206):
                    if status == 200 and offset:
                        log("server ignored the Range header; restarting the download")
                        mode = "wb"
                    elif status == 206:
                        mode = "ab"
                    else:
                        mode = "wb"
                    with part.open(mode) as handle:
                        for chunk in response.iter_content(chunk_size=DOWNLOAD_CHUNK):
                            if chunk:
                                handle.write(chunk)
                                wrote = True
                        handle.flush()
                        os.fsync(handle.fileno())
                    got = part.stat().st_size
                    if got > size:
                        raise RuntimeError(f"{part} exceeds the expected {size} bytes")
                    if got == size:
                        break
                    error = f"download ended early at {got}/{size} bytes"
                else:
                    retry_after = response.headers.get("Retry-After")
                    error = f"HTTP {status}" + (f" (Retry-After: {retry_after})" if retry_after else "")
        except requests.RequestException as exc:
            error = str(exc)
        stalled = 0 if wrote else stalled + 1
        if stalled > MAX_STALLED_ATTEMPTS:
            raise RuntimeError(f"download of {name} failed after {stalled} attempts: {error}")
        wait = min(60.0, float(2**min(stalled, 5)))
        log(f"{error}; retrying in {wait:.0f}s")
        time.sleep(wait)

    actual = sha256_file(part)
    if actual != sha256:
        part.unlink(missing_ok=True)
        raise RuntimeError(f"sha256 mismatch for {name}: got {actual}, expected {sha256}")
    os.replace(part, dest)
    write_verified_marker(dest, marker, sha256)
    return dest


def prepare_trunk(models: Path, tmp: Path, shard1: Path) -> Path:
    trunk = models / qwen4_family.gguf_trunk_view(BUILD)
    expected = qwen4_family.GGUF_QUANTS[BUILD]["trunk_view"]
    if trunk.is_file() and trunk.stat().st_size == expected:
        return trunk

    staging = tmp / (trunk.name + ".new")
    staging.unlink(missing_ok=True)
    try:
        run(
            [
                sys.executable,
                str(ROOT / "tools" / "qwen4_split_gguf.py"),
                "--gguf",
                str(shard1),
                "--out",
                str(staging),
                *qwen4_family.gguf_split_args(BUILD),
            ]
        )
        if not staging.is_file():
            raise RuntimeError(f"trunk view was not created: {staging}")
        got = staging.stat().st_size
        if expected is not None and got != expected:
            raise RuntimeError(f"trunk view has size {got}, expected {expected}")
        os.replace(staging, trunk)
    finally:
        staging.unlink(missing_ok=True)
    return trunk


def pack_complete(pack: Path) -> bool:
    return all((pack / rel).is_file() for rel in PACK_FILES)


def swap_dir(staging: Path, dest: Path) -> None:
    old = dest.with_name(dest.name + ".old")
    if old.exists():
        shutil.rmtree(old)
    moved = False
    if dest.exists():
        os.replace(dest, old)
        moved = True
    try:
        os.replace(staging, dest)
    except BaseException:
        if moved and not dest.exists() and old.exists():
            os.replace(old, dest)
        raise
    else:
        if moved:
            shutil.rmtree(old, ignore_errors=True)


def prepare_pack(packs: Path, trunk: Path) -> Path:
    pack = packs / qwen4_family.model_key(BUILD)
    if pack_complete(pack):
        return pack

    staging = pack.with_name(pack.name + ".new")
    if staging.exists():
        shutil.rmtree(staging)
    try:
        run(
            [
                sys.executable,
                str(ROOT / "tools" / "iq_pack.py"),
                "--gguf",
                str(trunk),
                "--out",
                str(staging),
                "--compat-bf16",
            ]
        )
        missing = [rel for rel in PACK_FILES if not (staging / rel).is_file()]
        if missing:
            raise RuntimeError(f"pack preparation incomplete, missing: {', '.join(missing)}")
        swap_dir(staging, pack)
    finally:
        if staging.exists():
            shutil.rmtree(staging, ignore_errors=True)
    return pack


def prepare_mtp(models: Path, shard1: Path) -> Path:
    mtp = models / qwen4_family.gguf_mtp_rt_name(BUILD)
    vocab_src = ROOT / "data" / "draft_vocab.bin"
    if all((mtp / name).is_file() for name in MTP_FILES):
        vocab_dst = mtp / "draft_vocab.bin"
        if not vocab_dst.is_file() or vocab_dst.read_bytes() != vocab_src.read_bytes():
            tmp_vocab = mtp / ".draft_vocab.bin.tmp"
            shutil.copyfile(vocab_src, tmp_vocab)
            os.replace(tmp_vocab, vocab_dst)
        return mtp

    staging = mtp.with_name(mtp.name + ".new")
    if staging.exists():
        shutil.rmtree(staging)
    staging.mkdir(parents=True, exist_ok=True)
    try:
        run(
            [
                sys.executable,
                str(ROOT / "tools" / "qwen4_mtp_rt.py"),
                "--gguf",
                str(shard1),
                "--out",
                str(staging),
                "--experts",
                "native",
            ]
        )
        missing = [name for name in MTP_FILES if not (staging / name).is_file()]
        if missing:
            raise RuntimeError(f"draft layer runtime incomplete, missing: {', '.join(missing)}")
        shutil.copyfile(vocab_src, staging / "draft_vocab.bin")
        swap_dir(staging, mtp)
    finally:
        if staging.exists():
            shutil.rmtree(staging, ignore_errors=True)
    return mtp


def prepare_profile(models: Path) -> Path:
    profile = models / qwen4_family.GGUF_PROFILE_FILE
    tmp = profile.with_name(profile.name + ".tmp")
    try:
        qwen4_family.write_uniform_profile(tmp, env={})
        if not (profile.is_file() and profile.read_bytes() == tmp.read_bytes()):
            os.replace(tmp, profile)
    finally:
        tmp.unlink(missing_ok=True)
    return profile


def build_engine_args(pack: Path, trunk: Path, shard2: Path, profile: Path) -> list[str]:
    args = [
        "--pack",
        str(pack),
        "--native",
        str(trunk),
        "--native-dense-gguf",
        str(trunk),
        "--ple-gguf",
        str(shard2),
    ]
    args += ["--expert-profile", str(profile)]
    args += list(qwen4_family.GGUF_RUN_ARGS)
    if qwen4_family.kv_flag_wanted("cuda"):
        kv = KV_FORMAT if qwen4_family.kv_ready(BUILD, KV_FORMAT) else qwen4_family.kv_default(BUILD)
        args += ["--kv", kv]
    args += ["--kv-grow"]
    args += list(qwen4_family.GGUF_PLAIN_SPEC)
    args += ["--max-context", str(CONTEXT_LIMIT)]
    return args


def build_config(
    data_dir: Path,
    engine: Path,
    port: int,
    host: str,
    args: list[str],
    pack: Path,
    mtp: Path,
) -> tuple[str, dict]:
    tag = (qwen4_family.TAG + BUILD).lower()
    config = {
        "exe": str(engine.resolve()),
        "args": args,
        "args_written": list(args),
        "cwd": str(ROOT),
        "tokenizer": str(pack / "tokenizer"),
        "model_name": qwen4_family.model_key(BUILD),
        "arch": qwen4_family.ARCH,
        "log": str(data_dir / "logs" / f"strata-{tag}.log"),
        "lib_dirs": ["/run/opengl-driver/lib"],
        "port": port,
        "host": host,
        "allowed_hosts": ["whiterun"],
        "drafting": "off",
        "env": qwen4_family.gguf_run_env(BUILD),
        "qwen4_mtp": str(mtp),
        "qwen4_mtp_mode": MTP_MODE,
        "qwen4_mtp_spec": SPEC_K,
        **qwen4_family.effort_keys(EFFORT),
        "state_epoch": 1,
    }
    return f"strata-{tag}.json", config


def write_config(path: Path, config: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.is_file():
        try:
            old = json.loads(path.read_text(encoding="utf-8-sig"))
        except (OSError, ValueError):
            old = None
        if old == config:
            return
        shutil.copyfile(path, path.with_name(path.name + ".bak"))
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(json.dumps(config, indent=1), encoding="utf-8")
    os.replace(tmp, path)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-dir", required=True)
    parser.add_argument("--engine", required=True)
    parser.add_argument("--port", type=int, required=True)
    parser.add_argument("--host", default="0.0.0.0")
    options = parser.parse_args(argv)

    data_dir = Path(options.data_dir)
    models = data_dir / "models"
    packs = data_dir / "packs"
    tmp = data_dir / "tmp"
    for directory in (
        data_dir,
        models,
        packs,
        tmp,
        data_dir / "config",
        data_dir / "logs",
        data_dir / "xdg-config",
        data_dir / "xdg-state",
        data_dir / "xdg-cache",
    ):
        directory.mkdir(parents=True, exist_ok=True)

    shard1 = ensure_download("shard1", models)
    shard2 = ensure_download("shard2", models)
    trunk = prepare_trunk(models, tmp, shard1)
    pack = prepare_pack(packs, trunk)
    mtp = prepare_mtp(models, shard1)
    profile = prepare_profile(models)

    args = build_engine_args(pack, trunk, shard2, profile)
    name, config = build_config(
        data_dir,
        Path(options.engine),
        options.port,
        options.host,
        args,
        pack,
        mtp,
    )
    write_config(data_dir / "config" / name, config)
    log(f"ready: {data_dir / 'config' / name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
