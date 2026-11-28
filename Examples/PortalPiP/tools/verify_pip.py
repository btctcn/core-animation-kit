#!/usr/bin/env python3
"""Pixel-diff two simulator screenshots over each mini-player rect.

A live portal must change between the frames; a snapshot must not. Usage:
    verify_pip.py <shot1.png> <shot2.png> <pip_probe.json>
"""

import json
import subprocess
import sys

CHANNEL_DELTA = 12


def read_pixels(path):
    size = subprocess.run(
        ["magick", "identify", "-format", "%w %h", path],
        check=True, capture_output=True, text=True
    ).stdout.split()
    width, height = int(size[0]), int(size[1])
    raw = subprocess.run(
        ["magick", path, "-depth", "8", "rgb:-"],
        check=True, capture_output=True
    ).stdout
    return width, height, raw


def main():
    if len(sys.argv) != 4:
        print("usage: verify_pip.py <shot1.png> <shot2.png> <pip_probe.json>", file=sys.stderr)
        return 2

    probe = json.load(open(sys.argv[3]))
    scale = probe["scale"]
    width_a, height_a, raw_a = read_pixels(sys.argv[1])
    width_b, height_b, raw_b = read_pixels(sys.argv[2])
    if (width_a, height_a) != (width_b, height_b):
        print("screenshots differ in size", file=sys.stderr)
        return 1

    width = width_a
    results = {}
    for name, mini in probe["minis"].items():
        x, y, w, h = mini["rect"]
        px, py = int(round(x * scale)), int(round(y * scale))
        pw, ph = int(round(w * scale)), int(round(h * scale))
        changed = 0
        total = 0
        for row in range(max(0, py), min(height_a, py + ph)):
            base = row * width * 3
            for col in range(max(0, px), min(width, px + pw)):
                offset = base + col * 3
                if (
                    abs(raw_a[offset] - raw_b[offset]) > CHANNEL_DELTA
                    or abs(raw_a[offset + 1] - raw_b[offset + 1]) > CHANNEL_DELTA
                    or abs(raw_a[offset + 2] - raw_b[offset + 2]) > CHANNEL_DELTA
                ):
                    changed += 1
                total += 1
        results[name] = {
            "private": mini["private"],
            "rect_px": [px, py, pw, ph],
            "changed_pixels": changed,
            "total_pixels": total,
            "changed_percent": round(100.0 * changed / max(total, 1), 2),
        }

    print(json.dumps({
        "mode": probe["mode"],
        "source": probe["source"],
        "workaround": probe["workaround"],
        "minis": results,
    }, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
