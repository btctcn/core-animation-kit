#!/usr/bin/env python3
"""Compare bubble colours in a simulator screenshot with the expected
gradient colour at the same window point.

The app dumps `chat_probe_<label>.json` (bubble rects in window points plus
expected RGBA per probe point). This script samples the PNG at those points
and reports the per-channel delta in 0...255 units.
"""

import json
import subprocess
import sys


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
    if len(sys.argv) != 3:
        print("usage: verify_probe.py <screenshot.png> <chat_probe.json>", file=sys.stderr)
        return 2

    screenshot, probe_path = sys.argv[1], sys.argv[2]
    probe = json.load(open(probe_path))
    width, height, raw = read_pixels(screenshot)
    scale = probe["scale"]

    samples = []
    for bubble in probe["bubbles"]:
        for point in bubble["probes"]:
            x, y = point["point"]
            px, py = int(round(x * scale)), int(round(y * scale))
            if not (0 <= px < width and 0 <= py < height):
                continue
            offset = (py * width + px) * 3
            got = [raw[offset] / 255, raw[offset + 1] / 255, raw[offset + 2] / 255]
            expected = point["expected"][:3]
            deltas = [abs(a - b) * 255 for a, b in zip(got, expected)]
            samples.append({
                "section": bubble["section"],
                "item": bubble["item"],
                "outgoing": bubble["outgoing"],
                "point": [round(x * scale), round(y * scale)],
                "got": [round(v * 255) for v in got],
                "expected": [round(v * 255) for v in expected],
                "max_delta": round(max(deltas), 1),
            })

    if not samples:
        print("no samples")
        return 1

    deltas = sorted(s["max_delta"] for s in samples)
    mean = sum(deltas) / len(deltas)
    p90 = deltas[int(len(deltas) * 0.9) - 1] if len(deltas) > 1 else deltas[0]
    print(json.dumps({
        "samples": len(samples),
        "mode": "safe" if not probe["usesPrivateAPIs"] else "portal",
        "content_offset": probe["contentOffset"],
        "mean_max_delta": round(mean, 1),
        "p90_max_delta": p90,
        "worst_max_delta": deltas[-1],
        "worst": max(samples, key=lambda s: s["max_delta"]),
    }, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
