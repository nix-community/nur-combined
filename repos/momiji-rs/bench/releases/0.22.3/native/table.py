#!/usr/bin/env python3
"""Print Markdown medians and inclusive quartiles from run.py's CSV file."""
import csv
import statistics
import sys
from collections import defaultdict

samples = defaultdict(list)
with open(sys.argv[1], newline="") as rows:
    for row in csv.DictReader(rows):
        if int(row["round"]) >= 0:
            samples[row["engine"], row["axis"]].append(float(row["ms"]))

engines = {
    "sasso": "sasso 0.22.3",
    "grass": "Grass 0.13.4",
    "dart-native": "Dart Sass native 1.104.1",
    "dart-native-1.109.0": "Dart Sass native 1.109.0",
    "sass-js": "npm Sass 1.104.1",
    "npx-sass": "npx Sass 1.104.1, offline",
}
axes = ["startup", "cold-large", "cold-handwritten", "batch", "warm-large"]
print("| Engine | One rule | Cold large | Cold handwritten | Batch of 40 | Warm large |")
print("| --- | ---: | ---: | ---: | ---: | ---: |")
for engine, name in engines.items():
    cells = [name]
    for axis in axes:
        xs = samples.get((engine, axis))
        if xs:
            q1, median, q3 = statistics.quantiles(xs, n=4, method="inclusive")
            cells.append(f"{median:.2f} ({q1:.2f}–{q3:.2f})")
        else:
            cells.append("—")
    print("| " + " | ".join(cells) + " |")
