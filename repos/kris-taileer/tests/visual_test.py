"""Run with python3 tests/visual_test.py after installing the visual dependencies."""
import importlib.util
import pathlib
import unittest

import numpy as np

spec = importlib.util.spec_from_file_location("visual", pathlib.Path(__file__).resolve().parents[1] / "src/visual.py")
visual = importlib.util.module_from_spec(spec)
spec.loader.exec_module(visual)


class VisualTest(unittest.TestCase):
    def setUp(self):
        visual.results.clear()

    def test_pixel_token_after_large_offset(self):
        pixels = np.full((120, 160, 3), 128, dtype=np.uint8)
        text = b"demo{unrelated_payload}"
        bits = np.unpackbits(np.frombuffer(text, dtype=np.uint8), bitorder="little")
        pixels[:, :, 2].flat[9003:9003+len(bits)] |= bits << 1
        visual.pixel_tokens(pixels)
        self.assertIn(("pixel-lsb", text.decode()), [tuple(r[:2]) for r in visual.results])

    def test_morse(self):
        rate = 16000
        dot = rate // 20
        tone = np.sin(np.arange(dot*3) * 2*np.pi * 900/rate)
        parts = []
        for letter in ["...", "---", "...", ".-"]:
            for symbol in letter:
                parts.extend([tone[:dot] if symbol == "." else tone, np.zeros(dot)])
            parts.append(np.zeros(2*dot))
        visual.morse(np.concatenate(parts), rate)
        self.assertEqual(visual.results[0][1], "SOSA")

    def test_no_message(self):
        visual.audio(bytes(64000), 16000, 1, 16)
        visual.pixel_tokens(np.zeros((64, 64, 3), dtype=np.uint8))
        self.assertEqual(visual.results, [])

    def test_generic_monospace_line(self):
        chars, masks = visual.templates()
        text = "demo{signal_42}"
        line = np.hstack([masks[chars.index(c)] for c in text])
        visual.recognize(line, "contrast-ocr", "test")
        self.assertEqual(visual.results[0][1], text)


if __name__ == "__main__":
    unittest.main()
