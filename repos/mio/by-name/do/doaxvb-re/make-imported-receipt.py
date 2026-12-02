import hashlib
import json
from pathlib import Path
import sys

archive = Path(sys.argv[1])
imported = Path(sys.argv[2])
disc = imported / "disc"
digest = hashlib.sha256()
with archive.open("rb") as source:
    for chunk in iter(lambda: source.read(1024 * 1024), b""):
        digest.update(chunk)
files = {
    path.relative_to(disc).as_posix(): path.stat().st_size
    for path in disc.rglob("*") if path.is_file()
}
with (imported / "receipt.json").open("w", encoding="utf-8") as receipt:
    json.dump({
        "status": "extracted",
        "iso_sha256": digest.hexdigest(),
        "files": files,
    }, receipt, indent=2)
