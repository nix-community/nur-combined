"""Print the metadata of one DLC from a ChromeOS disk image on standard input.

dlcservice packs the metadata into files of raw deflate data that never exceed one
4 KiB file system block, so the blocks can be read without the file system. The data
has no end marker, so the zeros that fill up the block have to go.
"""

import json
import sys
import zlib

dlc = sys.argv[1]
while block := sys.stdin.buffer.read(4096):
    try:
        inflate = zlib.decompressobj(-zlib.MAX_WBITS)
        text = inflate.decompress(block.rstrip(b"\0")).decode()
    except (zlib.error, UnicodeDecodeError):
        continue
    if f'"{dlc}":' in text:
        # The entries read "id":{...}, one after another.
        print(json.dumps(json.loads("{" + text.rstrip(",") + "}")[dlc]))
        sys.exit()
sys.exit(f"the image has no metadata for {dlc}")
