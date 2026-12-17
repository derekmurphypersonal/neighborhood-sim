"""Maynard Street area: pixel readings and their conversion to local feet.

Research tool, not game code. It holds the pixel readings Claude took on
2026-12-17 from the full-resolution Library of Congress images of Sanborn
sheet 62 (source S-SANBORN-LOC-IIIF; findings F-066 to F-070 in
docs/research/FINDINGS.md) and converts them to the area's local coordinate
system in feet. It prints the converted geometry as JSON; the historical area
files in data/historical/areas/maynard_street/ were written from that output.

Every number below was read by eye from crops enlarged 3x or 4x with a pixel
grid drawn on them, or fitted by least squares to dark pixels sampled along a
printed line (street lines, rear lot lines). Pixel coordinates are (x, y) in
the full-resolution file, y downwards.

Files read (kept outside the repository):
  1951: 03774_1951-0062, 6,722 x 7,913 px (MD5 404268f3c19e969a7bc36f84087b8a71)
  1957: 03774_1957-0062, 4,400 x 5,545 px (MD5 fbff81875a9407a45b4f74b1d3d2faed)

Run: python3 maynard_measure.py   (standard library only)
"""

import json
import math

# --- Scale (F-066) -----------------------------------------------------------
# Sheet-horizontal: the printed bar "Scale 100 Ft. to One Inch." Tick centres
# at x = 5123.7 (100 ft left of 0), 5441.7 (0), 5754.5 (100), 6058.3 (200),
# 6367.7 (300), all at y about 7627 to 7668. 400 ft = 1244.0 px.
SX = (6367.7 - 5123.7) / 400.0  # 3.110 px per ft
# Sheet-vertical: no bar. Maynard St. is printed 40 ft wide (F-062); its two
# street lines, fitted below, are 116.2 px apart on average over the area.
SY = 116.2 / 40.0  # 2.905 px per ft

# --- Street lines, fitted (F-067) -------------------------------------------
# Maynard, block 24 side: y = 6459.92 + 0.02256 (x - 2000); 279 samples, x 1975-3420.
# Maynard, block 25 side: y = 6577.21 + 0.02104 (x - 2000); 276 samples.
# Oliver, west (block 24/25) side: x = 3442.40 - 0.03170 (y - 6100); 154 samples.
# Oliver, east (block 27) side:   x = 3563.38 - 0.03213 (y - 6100); 145 samples.


def maynard_24(x):
    return 6459.92 + 0.02256 * (x - 2000)


def maynard_25(x):
    return 6577.21 + 0.02104 * (x - 2000)


def oliver_w(y):
    return 3442.40 - 0.03170 * (y - 6100)


def oliver_e(y):
    return 3563.38 - 0.03213 * (y - 6100)


def maynard_mid(x):
    return (maynard_24(x) + maynard_25(x)) / 2.0


def oliver_mid(y):
    return (oliver_w(y) + oliver_e(y)) / 2.0


def intersect(fx, fy, x=3500.0):
    """Point where y = fx(x) meets x = fy(y)."""
    for _ in range(50):
        y = fx(x)
        x = fy(y)
    return (x, fx(x))


# --- Local frame (P-034) -------------------------------------------------------
# Origin: where the centre lines of Maynard St. and Oliver St. cross.
# x axis: along the Maynard centre line, away from Oliver St. (towards Salem
# St.; to the left on the sheet). y axis: 90 degrees anticlockwise from x,
# which on the sheet points down, towards block 25. Block 24 is at y < 0.
ORIGIN_PX = intersect(maynard_mid, oliver_mid)
SLOPE = (0.02256 + 0.02104) / 2.0


def _sheet_ft(px):
    # Sheet frame in feet: east = right, up = up the sheet.
    return (px[0] / SX, -px[1] / SY)


_O = _sheet_ft(ORIGIN_PX)
_d = (-1.0 / SX, SLOPE / SY)  # along Maynard towards the left of the sheet
_n = math.hypot(*_d)
U = (_d[0] / _n, _d[1] / _n)
V = (-U[1], U[0])


def local(px):
    e, n = _sheet_ft(px)
    de, dn = e - _O[0], n - _O[1]
    return (round(de * U[0] + dn * U[1], 1), round(de * V[0] + dn * V[1], 1))


def rect_px(x0, x1, y0, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def ccw(points):
    area = 0.0
    for i in range(len(points)):
        a, b = points[i], points[(i + 1) % len(points)]
        area += a[0] * b[1] - b[0] * a[1]
    return points if area > 0 else list(reversed(points))


def poly(points_px):
    return ccw([list(local(p)) for p in points_px])


def axis_rect(points_px):
    """A footprint as a rectangle aligned with the local axes: the box of
    the converted corners (the drawn outlines are parallel to the street to
    within the reading error)."""
    pts = [local(p) for p in points_px]
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    x0, x1 = round(sum(sorted(xs)[:2]) / 2, 1), round(sum(sorted(xs)[2:]) / 2, 1)
    y0, y1 = round(sum(sorted(ys)[:2]) / 2, 1), round(sum(sorted(ys)[2:]) / 2, 1)
    return [[x0, y0], [x1, y0], [x1, y1], [x0, y1]]


# --- Lots, 1951 (F-068) --------------------------------------------------------
# Each lot: side line x at the street and at the rear, rear line y at each side.
# Front edges lie on the fitted street line. Rear lines were fitted per lot;
# where two lots share a rear corner, the two fits were averaged there.
# (left side = towards Salem St., right side = towards Oliver St.)
OLIVER = None  # marks a side that is the Oliver St. line


def lot24(left_street, left_rear, right_street, right_rear, rear_left_y, rear_right_y):
    rl = (left_rear, rear_left_y)
    rr = (oliver_w(rear_right_y) if right_rear is OLIVER else right_rear, rear_right_y)
    fl = (left_street, maynard_24(left_street))
    if right_street is OLIVER:
        fr = intersect(maynard_24, oliver_w)
    else:
        fr = (right_street, maynard_24(right_street))
    return [fl, fr, rr, rl]


def lot25(left_street, left_rear, right_street, right_rear, rear_left_y, rear_right_y, jog=None):
    fl = (left_street, maynard_25(left_street))
    if right_street is OLIVER:
        fr = intersect(maynard_25, oliver_w)
        rr = (oliver_w(rear_right_y), rear_right_y)
    else:
        fr = (right_street, maynard_25(right_street))
        rr = (right_rear, rear_right_y)
    rl = (left_rear, rear_left_y)
    pts = [fl, fr, rr, rl]
    if jog is not None:
        pts = jog(pts)
    return pts


# Side lines at the street / at the rear, read from column profiles and grids.
LOTS_1951 = {
    "n01": lot24(3260.5, 3264.0, OLIVER, OLIVER, 6255.2, 6258.7),
    "n02": lot24(3114.0, 3119.5, 3260.5, 3264.0, 6251.0, 6255.2),
    "n03": lot24(2957.0, 2958.0, 3114.0, 3119.5, 6249.6, 6251.0),
    "n04": lot24(2811.5, 2813.5, 2957.0, 2958.0, 6250.3, 6249.6),
    "n05": lot24(2728.0, 2730.0, 2811.5, 2813.5, 6248.3, 6250.3),
    "n06": lot24(2657.5, 2663.0, 2728.0, 2730.0, 6242.6, 6243.7),
    "n07": lot24(2507.5, 2509.5, 2657.5, 2663.0, 6239.5, 6242.6),
    "n08": lot24(2351.0, 2352.0, 2507.5, 2509.5, 6238.8, 6239.5),
    "n09": lot24(2196.0, 2196.5, 2351.0, 2352.0, 6237.65, 6238.8),
    "n09v": lot24(2044.5, 2046.5, 2196.0, 2196.5, 6235.0, 6237.65),
    "n10": lot24(1966.5, 1969.5, 2044.5, 2046.5, 6235.7, 6235.0),
    # 67 and 73 share one outline: no dividing line on either sheet (F-068).
    "s01_s02": lot25(3050.5, 3042.0, OLIVER, OLIVER, 6821.9, 6839.5),
    "s03": lot25(2961.5, 2957.0, 3050.5, 3042.0, 6817.5, 6821.9),
    "s04": lot25(2885.0, 2882.0, 2961.5, 2957.0, 6815.0, 6817.5),
    "s05": lot25(2737.0, 2734.5, 2885.0, 2882.0, 6814.1, 6815.0),
    "s06": lot25(2587.5, 2584.0, 2737.0, 2734.5, 6810.0, 6814.1),
    # The line between 51 and 47 steps by about 8 px at y 6710-6716.
    "s07": lot25(2438.5, 2430.7, 2587.5, 2584.0, 6807.7, 6810.0,
                 jog=lambda p: [p[0], p[1], p[2], p[3], (2430.7, 6716.0), (2438.5, 6713.0)]),
    "s08": lot25(2286.5, 2281.5, 2438.5, 2430.7, 6806.1, 6807.7,
                 jog=lambda p: [p[0], p[1], (2438.5, 6713.0), (2430.7, 6716.0), p[2], p[3]]),
    "s09": lot25(2126.0, 2123.0, 2286.5, 2281.5, 6801.5, 6806.1),
    "s10": lot25(1969.0, 1965.5, 2126.0, 2123.0, 6797.9, 6801.5),
}
# Block 27 across Oliver St.: the lot of No. 178 (F-069). East side of Oliver,
# Bellvale St. line y 6033.5 at Oliver to 6035.0 at the rear line x 3866;
# lower lot line y 6187.0 at Oliver to 6187.5 at the rear.
LOT_178_OLIVER = [(oliver_e(6033.5), 6033.5), (oliver_e(6187.0), 6187.0), (3866.0, 6187.5), (3866.0, 6035.0)]

# --- Buildings, 1951 (F-068, F-069) ---------------------------------------------
# Main rectangle of each solid outline: the largest axis-aligned rectangle
# inside it (P-035). Boxes are (x0, x1, y0, y1) in 1951 pixels.
BUILDINGS_1951 = {
    "n01_dwelling": (3311.7, 3389.3, 6387.7, 6463.3),
    "n01_garage": (3276.0, 3340.0, 6271.0, 6333.0),
    "n02_garage": (3215.0, 3256.0, 6266.0, 6328.0),
    "n03_dwelling": (3020.7, 3090.7, 6358.0, 6437.0),
    "n04_dwelling": (2847.3, 2919.3, 6368.3, 6448.3),
    "n04_garage": (2820.0, 2863.3, 6254.0, 6310.0),
    "n05_dwelling": (2731.0, 2808.3, 6362.7, 6445.0),
    "n06_garage": (2665.0, 2700.0, 6379.3, 6438.3),
    "n07_garage": (2597.3, 2653.3, 6256.0, 6283.3),
    "n08_dwelling": (2368.3, 2472.7, 6329.3, 6400.0),
    "n08_garage": (2468.0, 2502.7, 6250.0, 6318.3),
    "n09_dwelling": (2255.0, 2336.0, 6335.0, 6432.7),
    "n10_dwelling": (1968.3, 2033.3, 6335.0, 6430.0),
    "s01_dwelling": (3289.3, 3364.0, 6646.0, 6739.3),
    "s02_dwelling": (3084.0, 3186.0, 6644.0, 6725.0),
    "s05_dwelling": (2742.7, 2822.7, 6638.3, 6751.7),
    "s05_garage": (2836.0, 2880.0, 6756.7, 6810.0),
    "s06_dwelling": (2602.7, 2685.0, 6638.3, 6731.7),
    "s07_dwelling": (2462.7, 2536.7, 6633.3, 6721.7),
    "s08_dwelling": (2316.7, 2405.0, 6635.0, 6710.7),
    "s08_garage": (2367.3, 2424.0, 6743.3, 6799.3),
    "s09_dwelling": (2173.3, 2261.7, 6636.0, 6710.0),
    "s10_dwelling": (2031.7, 2118.3, 6630.0, 6695.0),
    "oliver178_store": (3585.0, 3685.0, 6045.0, 6108.3),
}

# --- 1957 (F-070) -------------------------------------------------------------
# Affine map from 1957 pixels to 1951 pixels, fitted to six lot-line points
# that both sheets show (1957 point -> 1951 point).
CONTROL_1957_TO_1951 = [
    ((1911.25, 4240.5), (2885.0, maynard_25(2885.0))),
    ((2014.4, 4241.25), (3050.5, maynard_25(3050.5))),
    ((2256.25, 4243.75), intersect(maynard_25, oliver_w)),
    ((1910.5, 4380.0), (2882.0, 6815.0)),
    ((2011.3, 4380.5), (3042.0, 6821.9)),
    ((2251.25, 4387.5), (oliver_w(6839.5), 6839.5)),
]
# No. 63, main rectangle in 1957 pixels (x0, x1, y0, y1).
DWELLING_63_1957 = (1923.75, 1992.5, 4275.0, 4312.5)
# A check: No. 67 read on both sheets.
CHECK_67_1957 = (2042.0, 2106.25, 4268.75, 4318.75)


def _solve(a, b):
    # Gaussian elimination for a small square system.
    n = len(b)
    m = [row[:] + [b[i]] for i, row in enumerate(a)]
    for c in range(n):
        p = max(range(c, n), key=lambda r: abs(m[r][c]))
        m[c], m[p] = m[p], m[c]
        for r in range(n):
            if r != c:
                f = m[r][c] / m[c][c]
                m[r] = [m[r][k] - f * m[c][k] for k in range(n + 1)]
    return [m[i][n] / m[i][i] for i in range(n)]


def fit_affine(pairs):
    # Least squares for x' = a x + b y + c and y' = d x + e y + f.
    ata = [[0.0] * 3 for _ in range(3)]
    atx = [0.0] * 3
    aty = [0.0] * 3
    for (x, y), (x2, y2) in pairs:
        row = [x, y, 1.0]
        for i in range(3):
            for j in range(3):
                ata[i][j] += row[i] * row[j]
            atx[i] += row[i] * x2
            aty[i] += row[i] * y2
    return _solve(ata, atx), _solve(ata, aty)


AFFINE = fit_affine(CONTROL_1957_TO_1951)


def from_1957(p):
    (a, b, c), (d, e, f) = AFFINE
    return (a * p[0] + b * p[1] + c, d * p[0] + e * p[1] + f)


def affine_residuals():
    return [math.hypot(*(from_1957(p)[i] - q[i] for i in range(2))) for p, q in CONTROL_1957_TO_1951]


def main():
    out = {
        "origin_px_1951": [round(ORIGIN_PX[0], 1), round(ORIGIN_PX[1], 1)],
        "scale_px_per_ft": {"sheet_horizontal": round(SX, 3), "sheet_vertical": round(SY, 3)},
        "x_axis_sheet_angle_deg": round(math.degrees(math.atan2(SLOPE, 1.0)), 2),
        "streets": {
            "maynard": {
                "centerline": [list(local((x, maynard_mid(x)))) for x in (oliver_mid(maynard_mid(3500.0)), 1950.0)],
                "width_ft_measured": [round((maynard_25(x) - maynard_24(x)) / SY, 1) for x in (1975.0, 3420.0)],
            },
            "oliver": {
                "centerline": [list(local((oliver_mid(y), y))) for y in (6033.5, 6845.0)],
                "width_ft_measured": [round((oliver_e(y) - oliver_w(y)) / SX, 1) for y in (6100.0, 6800.0)],
            },
        },
        "lots": {k: poly(v) for k, v in LOTS_1951.items()},
        "lot_oliver178": poly(LOT_178_OLIVER),
        "buildings": {k: axis_rect(rect_px(*v)) for k, v in BUILDINGS_1951.items()},
        "dwelling_63_1957": axis_rect([from_1957(p) for p in rect_px(*DWELLING_63_1957)]),
        "check_67_from_1957": axis_rect([from_1957(p) for p in rect_px(*CHECK_67_1957)]),
        "affine_residuals_px_1951": [round(r, 1) for r in affine_residuals()],
        "lot_s03_s04_1957": poly([LOTS_1951["s04"][0], LOTS_1951["s03"][1], LOTS_1951["s03"][2], LOTS_1951["s04"][3]]),
        "exits": {
            "maynard_west": list(local((1950.0, maynard_mid(1950.0)))),
            "oliver_north": list(local((oliver_mid(6033.5), 6033.5))),
            "oliver_south": list(local((oliver_mid(6845.0), 6845.0))),
        },
    }
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    main()
