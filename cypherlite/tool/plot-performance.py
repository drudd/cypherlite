"""Draw docs/diagrams/performance.svg, an xkcd-style chart of how much
faster each release runs the workloads of bench-history.py than v0.1.0.

The data is docs/diagrams/performance.csv: one row per release and
workload, with the median milliseconds measured for it. For each group of
workloads (graph queries, expressions, writes) the chart shows the geometric
mean, over the workloads every release ran correctly, of v0.1.0's time
divided by the release's. After a release, run bench-history.py for it
on the machine that measured the others, add its rows and run this script
with Python 3. It uses only the standard library.
"""

import csv
import importlib.util
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "docs" / "diagrams" / "performance.csv"
OUT = ROOT / "docs" / "diagrams" / "performance.svg"

# The hand-drawn lines and arrows of the compliance chart.
_spec = importlib.util.spec_from_file_location("plot_compliance", Path(__file__).with_name("plot-compliance.py"))
_pc = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_pc)
wobble = _pc.wobble
W, H = _pc.W, _pc.H
LEFT, TOP, BOTTOM = _pc.LEFT, _pc.TOP, _pc.BOTTOM
RIGHT = 620            # leaves room for the labels right of the last points
INK, INK2, FONT = _pc.INK, _pc.INK2, _pc.FONT

# Groups in their fixed order, with the name the chart gives them, their
# colour (categorical slots 1 to 3) and their marker.
GROUPS = [
    ("graph", "graph queries", "#257de0", "circle"),
    ("expressions", "expressions", "#f47230", "square"),
    ("writes", "writes", "#00b894", "triangle"),
]

TICKS = [0.5, 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000]


def load():
    rows = list(csv.DictReader(DATA.open(encoding="utf-8")))
    releases = []
    for r in rows:
        if r["release"] not in releases:
            releases.append(r["release"])
    ms = {(r["release"], r["workload"]): float(r["ms"]) if r["ms"] else None for r in rows}
    group_of = {r["workload"]: r["group"] for r in rows}
    first = releases[0]
    speed = {}
    used = {}
    for g, *_ in GROUPS:
        work = [w for w, gw in group_of.items() if gw == g
                and all(ms.get((rel, w)) for rel in releases)]
        used[g] = work
        speed[g] = [math.exp(sum(math.log(ms[(first, w)] / ms[(rel, w)]) for w in work) / len(work))
                    for rel in releases]
    return releases, speed, used


def marker(shape, x, y, color, title):
    tip = f"<title>{title}</title>"
    style = f'fill="{color}" stroke="#fff" stroke-width="2"'
    if shape == "circle":
        return f'  <circle cx="{x:.1f}" cy="{y:.1f}" r="5.5" {style}>{tip}</circle>'
    if shape == "square":
        return f'  <rect x="{x - 5:.1f}" y="{y - 5:.1f}" width="10" height="10" {style}>{tip}</rect>'
    return (f'  <path d="M{x:.1f} {y - 6.5:.1f} L{x + 6.5:.1f} {y + 5:.1f} L{x - 6.5:.1f} {y + 5:.1f} Z" '
            f'{style}>{tip}</path>')


def times(v):
    return f"{v:.0f}×" if v >= 10 else f"{v:.1f}×"


def main():
    releases, speed, used = load()
    lo = min(min(v) for v in speed.values())
    hi = max(max(v) for v in speed.values())
    y0 = min(t for t in TICKS if t <= lo * 0.9) if lo * 0.9 >= TICKS[0] else TICKS[0]
    y1 = hi * 1.6

    def px(i):
        return LEFT + (i + 0.5) * (RIGHT - LEFT) / len(releases)

    def py(v):
        return BOTTOM - (math.log(v) - math.log(y0)) * (BOTTOM - TOP) / (math.log(y1) - math.log(y0))

    names = {g: name for g, name, *_ in GROUPS}
    desc = "; ".join(f"{names[g]}: " + ", ".join(f"{rel} {times(v)}" for rel, v in zip(releases, speed[g]))
                     for g, *_ in GROUPS)
    svg = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" '
        'role="img" aria-labelledby="title desc">',
        '  <title id="title">Speed, release by release</title>',
        '  <desc id="desc">How many times faster each release runs three groups of workloads than '
        f'v0.1.0, as the geometric mean over each group: {desc}.</desc>',
        "  <style>",
        f"    text {{ font-family: {FONT}; fill: {INK}; }}",
        "    .title { font-size: 23px; }",
        f"    .sub {{ font-size: 15px; fill: {INK2}; }}",
        "    .tick, .note { font-size: 15px; }",
        "    .axis-label { font-size: 17px; }",
        f"    .axis {{ fill: none; stroke: {INK}; stroke-width: 2; stroke-linecap: round; }}",
        f"    .base {{ fill: none; stroke: {INK2}; stroke-width: 2; stroke-dasharray: 9 7; }}",
        f"    .arrow {{ fill: none; stroke: {INK}; stroke-width: 1.6; stroke-linecap: round; stroke-linejoin: round; }}",
        "    .halo { fill: none; stroke: #fff; stroke-width: 8; stroke-linejoin: round; }",
        "    .line { fill: none; stroke-width: 2.5; stroke-linejoin: round; stroke-linecap: round; }",
        "  </style>",
        f'  <rect x="1" y="1" width="{W - 2}" height="{H - 2}" rx="12" fill="#fff" stroke="#cbd9dd"/>',
        f'  <text class="title" x="{LEFT - 60}" y="40">Speed, release by release</text>',
        f'  <text class="sub" x="{LEFT - 60}" y="66">Times faster than v0.1.0: geometric mean of each '
        'group of workloads, one machine</text>',
    ]

    # The v0.1.0 baseline.
    svg.append(f'  <path class="base" d="{wobble([(LEFT, py(1)), (RIGHT, py(1))], amp=0.6)}"/>')
    svg.append(f'  <text class="note" x="{RIGHT + 14}" y="{py(1) + 5:.1f}" style="fill: {INK2}">'
               'v0.1.0</text>')

    # Axes, ticks and tick labels (log scale).
    svg.append(f'  <path class="axis" d="{wobble([(LEFT, TOP - 8), (LEFT, BOTTOM), (RIGHT + 8, BOTTOM)])}"/>')
    for t in TICKS:
        if not y0 <= t <= y1:
            continue
        y = py(t)
        svg.append(f'  <path class="axis" d="{wobble([(LEFT - 6, y), (LEFT, y)], amp=0.3)}"/>')
        svg.append(f'  <text class="tick" x="{LEFT - 12}" y="{y + 5:.1f}" text-anchor="end">'
                   f'{t:g}×</text>')
    for i, rel in enumerate(releases):
        x = px(i)
        svg.append(f'  <path class="axis" d="{wobble([(x, BOTTOM), (x, BOTTOM + 6)], amp=0.3)}"/>')
        svg.append(f'  <text class="tick" x="{x:.1f}" y="{BOTTOM + 25}" text-anchor="middle">{rel}</text>')
    svg.append(f'  <text class="axis-label" x="{(LEFT + RIGHT) / 2:.1f}" y="{BOTTOM + 52}" '
               'text-anchor="middle">release</text>')
    svg.append(f'  <text class="axis-label" transform="translate({LEFT - 62} {(TOP + BOTTOM) / 2:.1f}) '
               'rotate(-90)" text-anchor="middle">times faster (log scale)</text>')

    # The series, in their fixed order.
    for g, name, color, shape in GROUPS:
        pts = [(px(i), py(v)) for i, v in enumerate(speed[g])]
        d = wobble(pts, amp=1.0)
        svg.append(f'  <path class="halo" d="{d}"/>')
        svg.append(f'  <path class="line" stroke="{color}" d="{d}"/>')
        for (x, y), rel, v in zip(pts, releases, speed[g]):
            svg.append(marker(shape, x, y, color, f"{name}, {rel}: {times(v)} as fast as v0.1.0"))

    # Legend, top left: marker, line and name in text ink.
    for k, (g, name, color, shape) in enumerate(GROUPS):
        y = TOP + 6 + k * 24
        x = LEFT + 18
        svg.append(f'  <path class="line" stroke="{color}" d="M{x - 12} {y} L{x + 12} {y}"/>')
        svg.append(marker(shape, x, y, color, name))
        svg.append(f'  <text class="note" x="{x + 22}" y="{y + 5}">{name} '
                   f'({len(used[g])} workloads)</text>')

    # Direct labels beside each group's last point.
    last = len(releases) - 1
    for g, name, *_ in GROUPS:
        v = speed[g][last]
        svg.append(f'  <text class="note" x="{px(last) + 14:.1f}" y="{py(v) + 5:.1f}">'
                   f'{times(v)} {name}</text>')

    svg.append("</svg>")
    OUT.write_text("\n".join(svg) + "\n", encoding="utf-8", newline="\n")
    print(f"wrote {OUT.relative_to(ROOT)}: " + ", ".join(
        f"{names[g]} {times(speed[g][last])} over {len(used[g])} workloads" for g, *_ in GROUPS))


if __name__ == "__main__":
    main()
