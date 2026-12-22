import functools
import io
import itertools
import json
import os
from pathlib import Path
import re
import string
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

TOKEN = re.compile(r"[A-Za-z][A-Za-z0-9_-]{1,31}\{[!-z|~]{3,128}\}")
results = []
ASSETS = Path(getattr(sys, "_MEIPASS", Path(__file__).parent if "__file__" in globals() else ".")) / "visual-assets"


def emit(method, value, detail):
    results.append([method, value, detail])


def spans(mask):
    edges = np.flatnonzero(np.diff(np.r_[False, mask, False]))
    return list(zip(edges[::2], edges[1::2]))


def crop(mask):
    rows = np.flatnonzero(mask.any(1))
    cols = np.flatnonzero(mask.any(0))
    return mask[rows[0]:rows[-1]+1, cols[0]:cols[-1]+1]


@functools.cache
def templates():
    path = os.getenv("UNPAXER_OCR_FONT")
    if not path and (ASSETS / "DejaVuSansMono-Bold.ttf").is_file():
        path = str(ASSETS / "DejaVuSansMono-Bold.ttf")
    if not path:
        path = subprocess.check_output(
            ["fc-match", "-f", "%{file}", "DejaVu Sans Mono:style=Bold"], timeout=2
        ).decode()
    font = ImageFont.truetype(path, 40)
    chars = string.ascii_lowercase + string.digits + "{}_-."
    masks = []
    for c in chars:
        im = Image.new("L", (24, 56))
        ImageDraw.Draw(im).text((0, 5), c, font=font, fill=255)
        masks.append(np.asarray(im) > 100)
    masks = np.array(masks)
    rows = np.where(masks[[chars.index(c) for c in "{}_"]])[1]
    return chars, masks[:, rows.min():rows.max()+1]


def fit(mask, count, left, right):
    # Compare each cell with glyphs under small translations using the Dice score.
    chars, glyphs = templates()
    _, h, w = glyphs.shape
    padded = np.pad(mask, ((0, 0), (left, right)))
    line = np.asarray(Image.fromarray(padded.astype("uint8") * 255).resize((w * count, h))) > 121
    cells = line.reshape(h, count, w).transpose(1, 0, 2)
    scores = np.zeros((count, len(glyphs)))
    denom = cells.sum((1, 2))[:, None] + glyphs.sum((1, 2))
    for dx in range(-4, 5):
        for dy in range(-2, 3):
            shifted = np.roll(cells, (dy, dx), (1, 2))
            scores = np.maximum(scores, 2 * (shifted[:, None] & glyphs).sum((2, 3)) / denom)
    return float(scores.max(1).mean()), "".join(chars[i] for i in scores.argmax(1))


def recognize(mask, method, detail):
    mask = crop(mask)
    height, width = mask.shape
    if not (14 <= height <= 320 and 4 * height < width < 85 * height):
        return
    projection = mask.sum(0)
    spectrum = abs(np.fft.rfft(projection - projection.mean(), width * 16))
    lo = max(7, int(width / height))
    hi = min(96, int(width / height * 2.5), width // 6)
    if lo >= hi:
        return
    peak = lo * 16 + spectrum[lo*16:hi*16].argmax()
    count = round(peak / 16)
    pitch = width / count
    try:
        candidates = [fit(mask, count, round(l*pitch), round(r*pitch))
                      for l, r in [(0, 0), (.04, .33), (0, .16), (.08, .25)]]
    except (OSError, subprocess.SubprocessError):
        emit("warning", "", "Monospace OCR requires DejaVu Sans Mono Bold and fontconfig")
        return
    for confidence, text in sorted(candidates, reverse=True):
        if confidence >= .75 and TOKEN.fullmatch(text):
            emit(method, text, f"{detail}, glyph similarity {confidence:.3f}")
            return


def pixel_tokens(rgb):
    token = re.compile(rb"[A-Za-z][A-Za-z0-9_-]{1,31}\{[A-Za-z0-9_.!@+-]{5,128}\}")
    body = re.compile(rb"\{[A-Za-z0-9_.!@+-]{5,128}\}")
    seen = set()
    for name, plane in [("RGB", rgb), ("BGR", rgb[:, :, ::-1]),
                        ("R", rgb[:, :, 0]), ("G", rgb[:, :, 1]), ("B", rgb[:, :, 2])]:
        samples = plane.reshape(-1)[:1_000_000]
        for bit in (0, 1):
            bits = (samples >> bit) & 1
            for order in ("little", "big"):
                for shift in range(8):
                    raw = np.packbits(bits[shift:], bitorder=order).tobytes()
                    if b"{" not in raw or b"}" not in raw:
                        continue
                    for opening in itertools.islice(body.finditer(raw), 128):
                        pos = opening.start()
                        match = token.search(raw, max(0, pos-32), opening.end())
                        if match and match[0] not in seen:
                            seen.add(match[0])
                            start = shift + 8 * match.start()
                            emit("pixel-lsb", match[0].decode(),
                                 f"{name}, plane {bit}, {order} bit order, sample {start}")
                            if len(seen) == 4:
                                return


def picture(data):
    with Image.open(io.BytesIO(data), formats=["JPEG", "PNG", "BMP"]) as im:
        if im.width * im.height > 4_000_000 or min(im.size) < 24:
            return
        a = np.asarray(im.convert("L"))
        pixel_tokens(np.asarray(im.convert("RGB")))
    try:
        try:
            import tesserocr
        except ImportError:
            tesserocr = None
        if tesserocr is not None:
            data_path = os.environ.get("TESSDATA_PREFIX", str(ASSETS))
            with tesserocr.PyTessBaseAPI(path=data_path, lang="eng", psm=tesserocr.PSM.SINGLE_BLOCK) as api:
                api.SetImage(Image.fromarray(a))
                text = api.GetUTF8Text()
        else:
            h, w = a.shape
            pgm = f"P5\n{w} {h}\n255\n".encode() + a.tobytes()
            text = subprocess.run(["tesseract", "stdin", "stdout", "--psm", "6"],
                                  input=pgm, capture_output=True, timeout=3, check=True).stdout.decode()
        for token in TOKEN.findall(text)[:8]:
            emit("image-ocr", token, "Tesseract, grayscale")
    except (OSError, RuntimeError, subprocess.SubprocessError):
        emit("warning", "", "Tesseract with English data unavailable or timed out")
    hist = np.bincount(a.ravel(), minlength=256)
    mode = int(hist.argmax())
    if hist[mode] < a.size * .20:
        return
    delta = a.astype("int16") - mode
    quiet = np.asarray(Image.fromarray((abs(delta) > 3).astype("uint8")).filter(ImageFilter.MaxFilter(17))) == 0
    for sign in [1, -1]:
        mask = quiet & (delta * sign > 0) & (abs(delta) <= 2)
        bands = spans(mask.sum(1) >= max(4, a.shape[1] // 100))
        attempts = 0
        for y, end in bands:
            if not 14 <= end-y <= 240:
                continue
            y, end = max(0, y-6), min(len(mask), end+6)
            b = mask[y:end]
            cols = np.flatnonzero(b.any(0))
            for group in np.split(cols, np.flatnonzero(np.diff(cols) > end-y)+1):
                x, stop = group[0], group[-1]+1
                if stop-x < 4*(end-y) or np.any(abs(delta[y:end, x:stop]) > 3):
                    continue
                recognize(b[:, x:stop], "contrast-ocr", f"luma {mode}, polarity {sign}, box {x},{y},{stop},{end}")
                attempts += 1
                if attempts >= 4:
                    break
            if attempts >= 4:
                break


def morse(samples, rate):
    unit = max(1, rate // 100)
    frames = samples[:len(samples)//unit*unit].reshape(-1, unit)
    if len(frames) < 40:
        return
    power = abs(np.fft.rfft(frames, axis=1))[:, 3:21]
    carrier = power.max(0).argmax()
    level = power[:, carrier]
    if level.max() <= 0 or np.percentile(level, 10) > .3 * level.max():
        return
    runs = [(on, len(list(group))) for on, group in itertools.groupby(level > .45*level.max())]
    pulses = [n for on, n in runs if on]
    if not 8 <= len(pulses) <= 1000:
        return
    dot = np.percentile(pulses, 20)
    if dot < 2 or not all(min(abs(n/dot-k) for k in (1, 3)) < .6 for n in pulses):
        return
    code = "".join(("." if n < 2*dot else "-") if on else
                   ("/" if n >= 5*dot else " " if n >= 2*dot else "") for on, n in runs)
    alphabet = dict(zip(".- -... -.-. -.. . ..-. --. .... .. .--- -.- .-.. -- -. --- .--. --.- .-. ... - ..- ...- .-- -..- -.-- --.. ----- .---- ..--- ...-- ....- ..... -.... --... ---.. ----.".split(),
                        string.ascii_uppercase + string.digits))
    words = ["".join(alphabet.get(c, "?") for c in word.split()) for word in code.strip("/ ").split("/")]
    message = " ".join(words)
    if 4 <= len(message) <= 512 and "?" not in message:
        emit("wave-morse", message, f"tone {(carrier+3)*rate/unit:.0f} Hz, dot {dot*unit/rate:.3f} s")


def audio(data, rate, channels, bits):
    if bits not in (8, 16, 32) or not 4000 <= rate <= 192000:
        return
    dtype = {8: "u1", 16: "<i2", 32: "<i4"}[bits]
    samples = np.frombuffer(data, dtype=dtype)[::channels][:2_000_000].astype(float)
    if len(samples) < 8192:
        return
    samples -= samples.mean()
    morse(samples, rate)
    frames = np.lib.stride_tricks.sliding_window_view(samples, 1024)[::512]
    power = abs(np.fft.rfft(frames * np.hanning(1024), axis=1)).T[::-1]
    band = power[:int(.85*len(power))]
    threshold = np.percentile(band, 96)
    if threshold <= 10 * np.median(band):
        return
    mask = band > threshold
    for y, stop in spans(mask.mean(1) > .02)[:8]:
        if stop-y >= 14:
            recognize(mask[y:stop], "spectrogram-ocr",
                      f"channel 1, Hann 1024 hop 512, {(513-stop)*rate/1024:.0f}-{(512-y)*rate/1024:.0f} Hz")


if __name__ == "__main__":
    if sys.argv[1:] == ["check"]:
        chars, masks = templates()
        assert len(chars) == len(masks)
        import tesserocr
        with tesserocr.PyTessBaseAPI(path=os.environ.get("TESSDATA_PREFIX", str(ASSETS)), lang="eng"):
            pass
        print("visual dependencies ready")
        sys.exit(0)
    data = sys.stdin.buffer.read(8 * 1024 * 1024)
    if sys.argv[1] == "image":
        picture(data)
    else:
        audio(data, *map(int, sys.argv[2:]))
    print(json.dumps(results[:16]))
