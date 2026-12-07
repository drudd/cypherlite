"""Draw docs/diagrams/opencypher-compliance.svg, an xkcd-style chart of the
share of official openCypher TCK scenarios that pass, commit by commit.

The data is docs/diagrams/opencypher-compliance.csv. Each row is a commit on
main where the TCK result changed or a release was made: `number` is the
commit's position in `git rev-list --first-parent --reverse main` (`commit`
is empty for the merge of the pull request that adds the row), and
`passed` of `total` scenarios is the result recorded for it (in the commit
message, the README's CI badges or the changelog). After a release, add a
row and run this script with Python 3. It uses only the standard library.
"""

import csv
import math
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "docs" / "diagrams" / "opencypher-compliance.csv"
OUT = ROOT / "docs" / "diagrams" / "opencypher-compliance.svg"

W, H = 760, 440
LEFT, RIGHT, TOP, BOTTOM = 92, 724, 104, 372   # plot area
X0, X1 = 100, 160                              # commit numbers on the x axis
Y0, Y1 = 0, 108                                # percent on the y axis

INK = "#191919"        # text and axes
INK2 = "#666666"       # secondary text and the target line
SERIES = "#257de0"     # the one series
FONT = "'Humor Sans', 'xkcd Script', 'Comic Neue', 'Comic Sans MS', 'Chalkboard SE', cursive"

# Where each label's text goes, as (commit number, percent); others go
# below and to the left of their point.
LABEL_AT = {
    "TCK added": (106.5, 12),
    "v0.1.0": (117, 55),
    "v0.2.0": (126, 70),
    "v0.3.0": (136.5, 82),
    "v0.3.1": (145, 66),
    "v0.4.0": (152, 82),
    "v0.5.0": (159, 50),
}

rng = random.Random(9)


def px(n):
    return LEFT + (n - X0) * (RIGHT - LEFT) / (X1 - X0)


def py(p):
    return BOTTOM - (p - Y0) * (BOTTOM - TOP) / (Y1 - Y0)


def wobble(points, amp=1.3, step=7.0):
    """A hand-drawn path through points: each segment is cut into short
    pieces whose ends are pushed sideways by a smooth random amount."""
    out = [points[0]]
    for (xa, ya), (xb, yb) in zip(points, points[1:]):
        length = math.hypot(xb - xa, yb - ya)
        n = max(2, int(length / step))
        nx, ny = (-(yb - ya) / length, (xb - xa) / length) if length else (0, 0)
        f1, f2 = rng.uniform(0.6, 1.4), rng.uniform(1.8, 3.2)
        p1, p2 = rng.uniform(0, 2 * math.pi), rng.uniform(0, 2 * math.pi)
        for i in range(1, n + 1):
            t = i / n
            d = 0 if i == n else amp * (0.7 * math.sin(f1 * math.pi * t + p1)
                                        + 0.3 * math.sin(f2 * math.pi * t + p2)) * math.sin(math.pi * t)
            out.append((xa + (xb - xa) * t + nx * d, ya + (yb - ya) * t + ny * d))
    return "M" + " L".join(f"{x:.1f} {y:.1f}" for x, y in out)


def curve(a, b, bend=0.18):
    """Points along a gently curved line from a to b."""
    (xa, ya), (xb, yb) = a, b
    cx = (xa + xb) / 2 - (yb - ya) * bend
    cy = (ya + yb) / 2 + (xb - xa) * bend
    return [((1 - t) ** 2 * xa + 2 * (1 - t) * t * cx + t * t * xb,
             (1 - t) ** 2 * ya + 2 * (1 - t) * t * cy + t * t * yb)
            for t in (i / 12 for i in range(13))]


def arrow(a, b):
    """A hand-drawn arrow from a to b, stopping short of the point at b."""
    (xa, ya), (xb, yb) = a, b
    d = math.hypot(xb - xa, yb - ya)
    xb, yb = xb - (xb - xa) * 9 / d, yb - (yb - ya) * 9 / d
    pts = curve((xa, ya), (xb, yb))
    (x1, y1), (x2, y2) = pts[-2], pts[-1]
    ang = math.atan2(y2 - y1, x2 - x1)
    head = [(x2 - 9 * math.cos(ang + s), y2 - 9 * math.sin(ang + s)) for s in (0.45, -0.45)]
    return (f'<path class="arrow" d="{wobble(pts, amp=0.8)}"/>'
            f'<path class="arrow" d="{wobble([head[0], (x2, y2), head[1]], amp=0.4)}"/>')


def main():
    rows = list(csv.DictReader(DATA.open(encoding="utf-8")))
    pts = [(int(r["number"]), 100 * int(r["passed"]) / int(r["total"]), r) for r in rows]
    last = pts[-1]

    svg = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" '
        'role="img" aria-labelledby="title desc">',
        '  <title id="title">openCypher 9 compatibility, commit by commit</title>',
        '  <desc id="desc">The share of the official openCypher TCK scenarios that pass, at each '
        'commit on main since the TCK was added. '
        + "; ".join(f"commit {n}: {p:.1f}%" + (f" ({r['label']})" if r["label"] else "")
                    for n, p, r in pts)
        + '. A dashed line marks the 100% target.</desc>',
        "  <style>",
        f"    text {{ font-family: {FONT}; fill: {INK}; }}",
        "    .title { font-size: 23px; }",
        f"    .sub {{ font-size: 15px; fill: {INK2}; }}",
        "    .tick, .note { font-size: 15px; }",
        "    .axis-label { font-size: 17px; }",
        f"    .axis {{ fill: none; stroke: {INK}; stroke-width: 2; stroke-linecap: round; }}",
        f"    .target {{ fill: none; stroke: {INK2}; stroke-width: 2; stroke-dasharray: 9 7; }}",
        f"    .arrow {{ fill: none; stroke: {INK}; stroke-width: 1.6; stroke-linecap: round; stroke-linejoin: round; }}",
        "    .halo { fill: none; stroke: #fff; stroke-width: 8; stroke-linejoin: round; }",
        f"    .line {{ fill: none; stroke: {SERIES}; stroke-width: 2.5; stroke-linejoin: round; stroke-linecap: round; }}",
        f"    .dot {{ fill: {SERIES}; stroke: #fff; stroke-width: 2; }}",
        "  </style>",
        f'  <rect x="1" y="1" width="{W - 2}" height="{H - 2}" rx="12" fill="#fff" stroke="#cbd9dd"/>',
        f'  <text class="title" x="{LEFT - 60}" y="40">openCypher 9 compatibility, commit by commit</text>',
        f'  <text class="sub" x="{LEFT - 60}" y="66">Official TCK scenarios (M23) that pass, out of 3,897</text>',
    ]

    # Target line and its label.
    svg.append(f'  <path class="target" d="{wobble([(LEFT, py(100)), (RIGHT, py(100))], amp=0.6)}"/>')
    svg.append(f'  <text class="note" x="{px(101):.1f}" y="{py(100) - 9:.1f}" fill="{INK2}" '
               f'style="fill: {INK2}">target: 100%</text>')

    # Axes, ticks and tick labels.
    svg.append(f'  <path class="axis" d="{wobble([(LEFT, TOP - 8), (LEFT, BOTTOM), (RIGHT + 8, BOTTOM)])}"/>')
    for p in (0, 25, 50, 75, 100):
        y = py(p)
        svg.append(f'  <path class="axis" d="{wobble([(LEFT - 6, y), (LEFT, y)], amp=0.3)}"/>')
        svg.append(f'  <text class="tick" x="{LEFT - 12}" y="{y + 5:.1f}" text-anchor="end">{p}%</text>')
    for n in range(X0, X1 + 1, 10):
        x = px(n)
        svg.append(f'  <path class="axis" d="{wobble([(x, BOTTOM), (x, BOTTOM + 6)], amp=0.3)}"/>')
        svg.append(f'  <text class="tick" x="{x:.1f}" y="{BOTTOM + 25}" text-anchor="middle">{n}</text>')
    svg.append(f'  <text class="axis-label" x="{(LEFT + RIGHT) / 2:.1f}" y="{BOTTOM + 52}" '
               'text-anchor="middle">commit on main</text>')
    svg.append(f'  <text class="axis-label" transform="translate({LEFT - 62} {(TOP + BOTTOM) / 2:.1f}) '
               'rotate(-90)" text-anchor="middle">openCypher compliance</text>')

    # The series: a step line, since a result holds until the next one.
    line = [(px(pts[0][0]), py(pts[0][1]))]
    for (n0, p0, _), (n1, p1, _) in zip(pts, pts[1:]):
        line += [(px(n1), py(p0)), (px(n1), py(p1))]
    d = wobble(line, amp=1.0)
    svg.append(f'  <path class="halo" d="{d}"/>')
    svg.append(f'  <path class="line" d="{d}"/>')
    for n, p, _ in pts:
        svg.append(f'  <circle class="dot" cx="{px(n):.1f}" cy="{py(p):.1f}" r="5"/>')

    # Labels with arrows to their points.
    for n, p, r in pts:
        label = r["label"]
        if not label:
            continue
        tn, tp = LABEL_AT.get(label, (n - 6, p - 30))
        tx, ty = px(tn), py(tp)
        text = f"{label}: {p:.1f}%" if label.startswith("v") else f"{label}: {p:.0f}%"
        anchor = "end" if tx > RIGHT - 60 else ("start" if label == "TCK added" else "middle")
        svg.append(f'  <text class="note" x="{tx:.1f}" y="{ty:.1f}" text-anchor="{anchor}">{text}</text>')
        if label == "TCK added":
            start = (tx - 6, ty - 6)
        else:
            start = (tx - (20 if anchor == "end" else 0), ty - 20)
        svg.append("  " + arrow(start, (px(n), py(p))))

    svg.append("</svg>")
    OUT.write_text("\n".join(svg) + "\n", encoding="utf-8", newline="\n")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(pts)} points, last {last[1]:.1f}% at commit {last[0]}")


if __name__ == "__main__":
    main()
