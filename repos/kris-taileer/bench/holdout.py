import argparse
from collections import defaultdict
from pathlib import Path
import tempfile
from urllib.request import urlopen

from corpus import run_case, sha


PILLOW = "python-pillow/Pillow/89f1f4626a2aaf5f3d5ca6437f41def2998fbe09/Tests/images"
LIBAVIF = "AOMediaCodec/libavif/1aadfad932c98c069a1204261b1856f81f3bc199/tests/data"
LIBHEIF = "strukturag/libheif/35dad50a9145332a7bfdf1ff6aef6801fb613d68"
SOURCES = {
    PILLOW: (
        ("flower.jpg", "8a9d04b92d0de5836c59ede8ae421235488e4031e893e07b1fe7e4b78f6a9901"),
        ("hopper.jpg", "ffe89a0ab0e94114e10777e7313d7fa83d634e34ebc2ea7479085cffa504c920"),
        ("1_trns.png", "d382a6766a5122d2087b8d785d910bfffa3f482d0a7f09e98bc8435914a09d34"),
        ("hopper.png", "dbdcb9a9f8ec2c54ff99e99636059bbd57194ed84e2cca5e53853aef293faf42"),
        ("comment_after_last_frame.gif", "bc87e6c2d9a078087380c319000a055996865f0b5e1611f4a86b93d1a714fe44"),
        ("dispose_bgnd.gif", "d6375eddcc9d190c2376bbc091030d9ed0b7236b53e801e3f9500a059603f5e1"),
        ("flower.webp", "af5bf1a0e420467c09d221fbfbb739646956c17f2b67f8280eacfacf87059a37"),
        ("transparent.webp", "5246bcda64468e7343538104996f7e2589df4d42192630e7b6370a50df550a80"),
        ("hopper.bmp", "f1a94f3add0a2e54365dc94b51da099bd0de8289b955fc8304a8627b7b0d6aea"),
        ("rgb32bf-rgba.bmp", "2923d72afa5d868255ab2d6089466345a35702d4e1ba20038295c4fe3f2c36db"),
        ("16bit.MM.deflate.tif", "6e06ec2159d2d50213b8ef80a7820402697f224f6139de015737b6aeeeb5f013"),
        ("hopper.tif", "eec7740ad708ec31de3f64e9106de1123508d801ee96056eed30b0900d5ee1e1"),
        ("black_and_white.ico", "ba58a9d772246884ed6843c5058de986f417ea7f80f391a151fafc07a879c86d"),
        ("python.ico", "39a32ed052ec937b46c40afcc3b87b98ecf2526cf8b6e2cd1698a8b4cd9a6e39"),
    ),
    LIBAVIF: (
        ("alpha_noispe.avif", "8deb96e78c3e5d608a157b2de4c98eb1a30e0c85736b4230758400509c88d47e"),
        ("colors-animated-8bpc.avif", "2f8683d21725261f37f86e115f0c212cc52d0fefd3a2ddfcc4fa648c1859906d"),
    ),
    f"{LIBHEIF}/examples": (
        ("example.heic", "7f8b363e4936c0666a25f64f3a92fda10bd8e5453be4592530b65a55dd98f3f2"),
    ),
    f"{LIBHEIF}/tests/data": (
        ("uncompressed_pix_RGB.heif", "30a001333302cd2a850149c757754981eebfeed9509bc3ac7f2633c49141eb12"),
    ),
}
FLOWER_THUMBNAIL = "f0b1f28425a3f43d7254c3ece61f6cf8ceb829ef47877bbf5a5991cdd084d5ba"


def fixture(cache, source, name, expected):
    path = cache / name
    cached = path.exists()
    if cached:
        data = path.read_bytes()
    else:
        url = f"https://raw.githubusercontent.com/{source}/{name}"
        with urlopen(url, timeout=20) as response:
            data = response.read(1024 * 1024)
    if sha(data) != expected:
        raise ValueError(f"SHA-256 mismatch for {name}")
    if not cached:
        path.write_bytes(data)
    return data


def evaluate(binary, directory, cache):
    directory.mkdir()
    scores = defaultdict(lambda: {"carved": 0, "extras": 0, "total": 0, "failed": 0})
    for source, assets in SOURCES.items():
        for name, digest in assets:
            data = fixture(cache, source, name, digest)
            family = Path(name).suffix[1:]
            family = {"jpg": "jpeg", "tif": "tiff", "heic": "heif"}.get(family, family)
            score = scores[family]
            score["total"] += 1
            for embedded in (False, True):
                case = f"{name}-{'embedded' if embedded else 'standalone'}"
                path = directory / case
                path.write_bytes(b"\xa5" * 37 + data + b"\xa5" * 31 if embedded else data)
                expected = {FLOWER_THUMBNAIL} if name in ("flower.jpg", "flower.webp") else set()
                if embedded:
                    expected.add(digest)
                actual, _, _ = run_case(binary, path, directory / f"{case}.out")
                if embedded and digest in actual:
                    score["carved"] += 1
                if actual != expected:
                    score["failed"] += 1
                    score["extras"] += bool(actual - expected)
                    print(f"  {case}: {len(expected - actual)} missing, {len(actual - expected)} unexpected")
    for family, counts in sorted(scores.items()):
        print(f"  {family}: {counts['carved']}/{counts['total']} exact primary images, "
              f"{counts['extras']}/{2 * counts['total']} inputs with unexpected output")
    total = sum(score["total"] for score in scores.values())
    failed = sum(score["failed"] for score in scores.values())
    print(f"  {2 * total - failed}/{2 * total} inputs with exact expected output sets")
    return failed == 0


def main():
    parser = argparse.ArgumentParser(description="Evaluate pinned upstream image fixtures.")
    parser.add_argument("--binary", type=Path, default=Path("target/release/unpaxer"))
    parser.add_argument("--compare", type=Path)
    parser.add_argument("--cache", type=Path, default=Path("target/holdout-images"))
    args = parser.parse_args()
    args.cache.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="unpaxer-holdout-") as temp:
        workspace = Path(temp)
        if args.compare:
            print("baseline")
            evaluate(args.compare.resolve(), workspace / "baseline", args.cache)
        print("current")
        passed = evaluate(args.binary.resolve(), workspace / "current", args.cache)
    return int(not passed)


if __name__ == "__main__":
    raise SystemExit(main())
