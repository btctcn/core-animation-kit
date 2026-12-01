#!/usr/bin/env python3
"""Validate the dumped water height fields from RippleDemo.

The demo writes `ripple_dump.json` (several height-field snapshots) with
`-dump -frames N`. This script checks, without any pixel ambiguity:

  * symmetry   — the field is mirror-symmetric about the impulse, in x and y;
  * decay      — peak amplitude and total energy fall over time;
  * propagation— the second-moment radius grows between early snapshots;
  * isotropy   — the radius is the same along x and y.

Usage: verify_ripple.py <ripple_dump.json>
"""

import json
import math
import sys

SYMMETRY_TOLERANCE = 0.01   # relative to the frame's peak amplitude
ISOTROPY_TOLERANCE = 0.05   # relative difference between x and y radii


def max_abs(heights):
    return max(max(abs(value) for value in row) for row in heights)


def energy(heights):
    return sum(value * value for row in heights for value in row)


def rms_radius(heights, cx, cy, step_points):
    """Second-moment radius about the impulse, in points, per axis."""
    total = ex = ey = 0.0
    for y, row in enumerate(heights):
        for x, value in enumerate(row):
            weight = value * value
            total += weight
            ex += weight * (x - cx) ** 2
            ey += weight * (y - cy) ** 2
    if total <= 0:
        return 0.0, 0.0
    return math.sqrt(ex / total) * step_points, math.sqrt(ey / total) * step_points


def reflection_asymmetry(heights, cx, cy, axis):
    height = len(heights)
    width = len(heights[0])
    worst = 0.0
    for y in range(height):
        for x in range(width):
            if axis == "x":
                rx, ry = 2 * cx - x, y
            else:
                rx, ry = x, 2 * cy - y
            if 0 <= rx < width and 0 <= ry < height:
                worst = max(worst, abs(heights[y][x] - heights[ry][rx]))
    return worst


def main():
    if len(sys.argv) != 2:
        print("usage: verify_ripple.py <ripple_dump.json>", file=sys.stderr)
        return 2

    with open(sys.argv[1]) as handle:
        data = json.load(handle)

    width = data["sampleWidth"]
    height = data["sampleHeight"]
    cx = data["centerX"]
    cy = data["centerY"]
    step = data["stepPoints"]
    frames = sorted(data["frames"], key=lambda frame: frame["step"])
    if len(frames) < 3:
        print(f"need at least 3 frames, got {len(frames)}", file=sys.stderr)
        return 1

    report = []
    for frame in frames:
        heights = frame["heights"]
        peak = max_abs(heights)
        rx, ry = rms_radius(heights, cx, cy, step)
        asym_x = reflection_asymmetry(heights, cx, cy, "x")
        asym_y = reflection_asymmetry(heights, cx, cy, "y")
        denominator = peak if peak > 0 else 1
        report.append({
            "step": frame["step"],
            "time": round(frame["time"], 4),
            "peak": round(peak, 5),
            "energy": round(energy(heights), 5),
            "radius_x": round(rx, 2),
            "radius_y": round(ry, 2),
            "asym_x_rel": round(asym_x / denominator, 6),
            "asym_y_rel": round(asym_y / denominator, 6),
        })

    peaks = [row["peak"] for row in report]
    energies = [row["energy"] for row in report]

    symmetry_ok = all(
        row["asym_x_rel"] < SYMMETRY_TOLERANCE and row["asym_y_rel"] < SYMMETRY_TOLERANCE
        for row in report
    )
    decay_ok = all(
        peaks[i] > peaks[i + 1] and energies[i] > energies[i + 1]
        for i in range(len(report) - 1)
    )

    # Propagation and isotropy are only meaningful until the ring reaches the
    # absorbing band; past that the short axis starts losing energy.
    edge_band = data.get("edgeBand", 0)
    min_half_axis = min(width - 1, height - 1) / 2 * step
    safe_radius = max(min_half_axis - edge_band * step, step)
    pre_edge = [
        row for row in report
        if max(row["radius_x"], row["radius_y"]) <= 0.95 * safe_radius
    ]
    propagation_ok = len(pre_edge) >= 2 and all(
        pre_edge[i]["radius_x"] < pre_edge[i + 1]["radius_x"]
        for i in range(len(pre_edge) - 1)
    )
    isotropy_ok = len(pre_edge) >= 1 and all(
        abs(row["radius_x"] - row["radius_y"])
        <= ISOTROPY_TOLERANCE * max(row["radius_x"], row["radius_y"], 1e-9)
        for row in pre_edge
    )

    checks = {
        "symmetry": symmetry_ok,
        "decay": decay_ok,
        "propagation": propagation_ok,
        "isotropy": isotropy_ok,
    }
    ok = all(checks.values())

    print(json.dumps({
        "ok": ok,
        "checks": checks,
        "grid": [width, height],
        "impulse": [cx, cy],
        "stepPoints": step,
        "waveSpeed": data.get("waveSpeed"),
        "pre_edge_frames": [row["step"] for row in pre_edge],
        "frames": report,
    }, indent=2))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
