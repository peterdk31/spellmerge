"""The wizard near (the wizard's castle's ending): his face as he looks at what he picked up, in layers so it can live
(his eyes, brows and moustache apart), and his robe and beard going by as one is lifted past them.

The man of the desk and of the arches: tall, night-violet, a long hooked hat, a white beard to his belt. Sculpted as his
hand is (`hand.py`) and lit by the same candle, below on his right."""

from __future__ import annotations

import numpy as np
from scipy import ndimage as nd

from .hand import CANDLE, NIGHT, SKIN, _cut, _lit, _shaded_from, smooth
from .kit import BRASS, INK, Sheet, noise, ramp

BEARD = ramp("#40364e", "#776a86", "#aea2b4", "#ddd3d6", "#fbf4ea")
IRIS = ramp("#1a2138", "#2c4468", "#4f7ca0", "#8fc0d0", "#d8f0f0")
WHITE = ramp("#54425a", "#8d7884", "#c9b6b0", "#f0e4d6", "#fffaf0")
STEPS = (0.08, 0.36, 0.66, 0.91)

# The near picture's size, his hat at its top and his knees at its foot, and where on it things are (art pixels).
FACE_SIZE = (700, 1560)
EYES = ((236.0, 322.0), (366.0, 322.0))
EYES_AT = (170, 276)
EYES_SIZE = (264, 92)


def _egg(sheet: Sheet, x: float, y: float, z: float, rx: float, ry: float, rz: float, turn: float = 0.0) -> np.ndarray:
    c, s = np.cos(turn), np.sin(turn)
    dx, dy = sheet.xx - x, sheet.yy - y
    u, v = (dx * c + dy * s) / rx, (-dx * s + dy * c) / ry
    left = 1 - u * u - v * v
    return np.where(left > 0, z + rz * np.sqrt(np.maximum(left, 0)), -np.inf)


def _hill(sheet: Sheet, x: float, y: float, rx: float, ry: float, high: float, turn: float = 0.0) -> np.ndarray:
    """A soft rise (or a hollow, below 0) in what is there."""
    c, s = np.cos(turn), np.sin(turn)
    dx, dy = sheet.xx - x, sheet.yy - y
    u, v = (dx * c + dy * s) / rx, (-dx * s + dy * c) / ry
    return high * np.exp(-(u * u + v * v))


def _crease(sheet: Sheet, points: list[tuple[float, float]], wide: float, deep: float) -> np.ndarray:
    """A line pressed into the skin through `points`, thin at its ends."""
    out = np.zeros((sheet.high, sheet.wide))
    pts = np.array(points, float)
    t = np.linspace(0, len(pts) - 1, 26 * (len(pts) - 1))
    xs = np.interp(t, np.arange(len(pts)), pts[:, 0])
    ys = np.interp(t, np.arange(len(pts)), pts[:, 1])
    if len(pts) > 2:
        xs, ys = nd.gaussian_filter1d(xs, 6, mode="nearest"), nd.gaussian_filter1d(ys, 6, mode="nearest")
    for i, (x, y) in enumerate(zip(xs, ys)):
        thin = np.sin(np.pi * (i + 0.5) / len(xs)) ** 0.6
        d = (sheet.xx - x) ** 2 + (sheet.yy - y) ** 2
        out = np.maximum(out, deep * thin * np.exp(-d / (wide * wide)))
    return out


def _strands(sheet: Sheet, flow_x: np.ndarray, along: np.ndarray, seed: int, fine: float = 1.0) -> np.ndarray:
    """Hair's height: locks and hairs, side by side by `flow_x`, wavering `along` them."""
    wave = 0.22 * np.sin(along / 46 + flow_x * 1.7 + seed) + 0.10 * np.sin(along / 21 + flow_x * 4 + seed)
    f = flow_x + wave
    locks = np.abs(np.sin(f * 3.1 + seed)) ** 0.7 * 9
    hairs = np.abs(np.sin(f * 9.7 + seed * 2 + 0.6 * np.sin(along / 60))) * 3.4 * fine
    return locks + hairs


def near() -> Sheet:
    """All of him from the hat to the knees but his eyes, brows and moustache."""
    wide, high = FACE_SIZE
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    cx = 306.0
    # --- The robe's shoulders, behind.
    down = np.clip((yy - 740) / 820, 0, 1)
    body_half = 292 - 34 * np.exp(-(((yy - 1010) / 90) ** 2)) + 26 * down
    aside = (xx - cx - 24) / body_half
    column = np.where((np.abs(aside) < 1) & (yy > 780), np.sqrt(np.clip(1 - aside * aside, 0, 1)) * 150 - 60, -np.inf)
    body = np.maximum(np.maximum(_egg(sheet, cx + 24, 830, -60, 312, 330, 150), _egg(sheet, cx + 24, 900, -60, 321, 300, 150) - np.clip((yy - 700) / 60, 0, 6) ** 2 * 6), column)
    # Folds fall from the shoulders to the cord at his waist, are gathered by it, and fall on.
    gathered = np.exp(-(((yy - 1010) / 70) ** 2))
    fan = (xx - cx - 24) / (21 - 8 * gathered) + np.sin(yy / 60) * 1.2 * (1 - down) + (yy - 600) / 90 * (1 - 0.6 * down)
    fold = (10 + 4 * down) * np.sin(fan) + 5 * np.sin((xx - cx) / 9 + yy / 70) + 6 * down * np.sin((xx - cx) / 37 + yy / 210)
    inside = np.isfinite(body)
    body = np.where(inside, body + fold * np.clip((yy - 505) / 60, 0, 1), body)
    cord = inside & (np.abs(yy - (1010 + 9 * aside * aside * 4)) < 11)
    body = np.where(cord, body + 12 * np.sqrt(np.clip(1 - ((yy - (1010 + 36 * aside * aside)) / 11) ** 2, 0, 1)) + 3 * np.sin((xx + yy * 1.6) / 4.2), body)
    value = _lit(body, CANDLE, 1.5) * (1 - 0.5 * _shaded_from(body, CANDLE, 60)) - np.clip((xx - cx - 40) / 420, 0, 1) * 0.5
    sheet.put(inside, _cut(value, NIGHT, (0.06, 0.34, 0.66, 0.92)))
    sheet.put(cord, _cut(value + 0.05, BRASS, (0.10, 0.36, 0.68, 0.92)))
    sheet.put(nd.binary_dilation(cord) & ~cord & inside, INK)
    sheet.outline()
    # --- The hair at the sides, down to the shoulders.
    for side, seed in ((-1, 4), (1, 9)):
        flow = (xx - (cx + side * (124 + 0.10 * (yy - 300)))) / 30
        mask = (np.abs(flow) < (1.15 + 0.12 * np.sin(yy / 17)) * np.clip((yy - 214) / 70, 0.3, 1) ** 0.6) & (yy > 214) & (yy < 560 + 22 * np.sin(xx / 7) + 10 * np.sin(xx / 3.1))
        lock = np.where(mask, np.sqrt(np.clip(1.6 - flow * flow, 0, None)) * 16 + _strands(sheet, flow, yy, seed), -np.inf)
        value = _lit(lock, CANDLE, 0.8) - (0.16 if side > 0 else 0.0) - np.clip((330 - yy) / 160, 0, 0.5)
        sheet.put(mask, _cut(value, BEARD, STEPS))
        sheet.put(nd.binary_dilation(mask) & ~mask & ~sheet.drawn(), INK)
    # --- The head: long, hollow at the temples and cheeks, its nose turned a little to what he looks at.
    head = smooth([_egg(sheet, cx, 312, 0, 118, 160, 110), _egg(sheet, cx - 4, 392, -8, 92, 110, 100)], 30)
    ears = [_egg(sheet, cx + s * 121, 338, -46, 23, 42, 40, s * 0.16) for s in (-1, 1)]
    bone = head.copy()
    here = np.isfinite(bone)
    shape = np.where(here, bone, 0.0)
    for side in (-1, 1):
        ex = cx - 5 + side * 65
        shape += _hill(sheet, ex, 324, 42, 29, -40)                       # the socket
        shape += _hill(sheet, ex + side * 6, 280, 58, 17, 17, side * 0.12)     # the brow's bone
        shape += _hill(sheet, ex + side * 16, 372, 38, 21, 21, side * 0.42)    # the cheek's bone
        shape += _hill(sheet, ex + side * 14, 424, 30, 34, -20)                # hollow under it
        shape += _hill(sheet, ex + side * 40, 268, 18, 36, -12)                # the temple
        shape += _hill(sheet, ex - side * 2, 356, 35, 11, 9.0, side * 0.10)    # the bag under the eye
    nose = smooth([
        _egg(sheet, cx - 8, 326, 84, 18, 76, 34, 0.09),
        _egg(sheet, cx - 17, 390, 88, 31, 31, 40),
        _egg(sheet, cx - 46, 398, 78, 18, 16, 26),
        _egg(sheet, cx + 13, 398, 78, 18, 16, 26),
    ], 18)
    shape = np.where(np.isfinite(nose), smooth([shape, nose], 13), shape)
    shape += _hill(sheet, cx - 9, 330, 13, 14, 9)                              # broken once
    lines = [
        ([(212, 236), (262, 228), (306, 236), (352, 227), (404, 238)], 2.4, 5.0),
        ([(222, 252), (268, 243), (306, 252), (348, 242), (396, 254)], 2.4, 5.5),
        ([(236, 219), (278, 213), (320, 216), (372, 212)], 2.2, 3.4),
        ([(292, 262), (288, 276), (290, 292)], 2.6, 7.0),
        ([(312, 260), (316, 275), (311, 292)], 2.6, 6.0),
        ([(268, 398), (244, 420), (232, 452)], 3.0, 9.0),
        ([(330, 398), (358, 420), (372, 452)], 3.0, 9.0),
        ([(204, 372), (236, 378), (266, 366)], 2.2, 5.0),
        ([(336, 366), (366, 378), (402, 372)], 2.2, 5.0),
        ([(210, 383), (238, 390), (262, 380)], 2.0, 3.2),
        ([(342, 380), (366, 390), (396, 383)], 2.0, 3.2),
    ]
    for side in (-1, 1):
        ox = cx - 5 + side * 112
        for off, long in ((-13, 26), (-4, 32), (6, 31), (15, 24)):
            lines.append(([(ox, 326 + off * 0.5), (ox + side * long * 0.6, 326 + off), (ox + side * long, 326 + off * 1.9)], 1.9, 4.2))
    for points, thick, deep in lines:
        shape -= _crease(sheet, points, thick, deep)
    skin_top = np.where(here, shape, -np.inf)
    for ear in ears:
        inner = np.isfinite(ear)
        ear = np.where(inner, ear - 11 * np.exp(-(((xx - (cx + np.sign(xx - cx) * 123)) / 9) ** 2) - ((yy - 338) / 24) ** 2), ear)
        value = _lit(ear, CANDLE, 1.2) - np.where(xx > cx, 0.35, 0.05)
        mask = inner & ~here
        sheet.put(mask, _cut(value, SKIN, STEPS))
        sheet.put(nd.binary_dilation(mask) & ~mask & ~here & ~np.isfinite(ear), INK)
    shade = _shaded_from(skin_top, CANDLE, 90)
    value = _lit(skin_top, CANDLE, 1.3) * (1 - 0.46 * shade)
    # The candle is near on the left and falls off over the face; the hat keeps the brow in shade.
    value -= np.clip((xx - 210) / 300, 0, 1) ** 1.3 * 0.30
    value -= np.clip((262 - yy) / 60, 0, 1) * 0.32
    value += (noise(high, wide, 7, 8, 2) - 0.5) * 0.09
    tones = _cut(value, SKIN, STEPS)
    # The dark side of his nose, against his cheek.
    side_line = here & np.isfinite(nose) & (nd.binary_dilation(~np.isfinite(nose), iterations=2)) & (yy > 352)
    tones[side_line] = SKIN[0]
    for hole in ((cx - 36, 408), (cx + 5, 408)):
        tones[here & (np.hypot((xx - hole[0]) / 9, (yy - hole[1]) / 4) < 1)] = SKIN[0] * 0.8
    red = here & (np.hypot((xx - (cx - 17)) / 30, (yy - 390) / 24) < 1) | here & (np.hypot((xx - 214) / 34, (yy - 384) / 17) < 1)
    tones[red] = np.clip(tones[red] * np.array([1.03, 0.88, 0.84]), 0, 255)
    spots = noise(high, wide, 10, 41, 1)
    aged = here & (spots > 0.83) & (yy < 270) & (value > STEPS[0])
    tones[aged] *= 0.84
    sheet.put(here, tones)
    sheet.put(nd.binary_dilation(here) & ~here, INK)
    # --- The beard: from the cheeks down out of the picture.
    t = np.clip((yy - 400) / 900, 0, 1)
    half = np.maximum((112 - 26 * t) * np.sqrt(np.clip(1 - t**3.2, 0, 1)), 0.5)
    centre = cx - 6 + 12 * np.sin(t * 5.2) + 16 * t * t
    flow = (xx - centre) / half
    start = 448 - 74 * np.clip(np.abs(flow), 0, 1.2) ** 2.0 + 7 * np.sin(xx / 5.3) + 4 * np.sin(xx / 2.3)
    mask = (np.abs(flow) < 1 + 0.035 * np.sin(yy / 9) + 0.02 * np.sin(yy / 3.7)) & (yy > start) & (t < 1)
    beard = np.where(mask, np.sqrt(np.clip(1.15 - flow * flow, 0, None)) * 70 + _strands(sheet, flow * 2.3, yy, 2), -np.inf)
    beard = np.where(mask, beard + 60, beard)
    value = _lit(beard, CANDLE, 0.8) * (1 - 0.45 * _shaded_from(beard, CANDLE, 40)) - np.clip((xx - 250) / 330, 0, 1) * 0.42
    value -= np.exp(-(((yy - start) / 26) ** 2)) * 0.20
    sheet.put(mask, _cut(value, BEARD, STEPS))
    sheet.put(nd.binary_dilation(mask) & ~mask & (yy > start - 2) & ~(here & (yy < 470)), INK)
    # --- The hat: its brim over his brow, its long top bent to one side, up out of the picture.
    brim_y = 196 + 26 * ((xx - cx) / 210) ** 2 - 14 * np.sin((xx - cx) / 120)
    reach = np.abs(xx - cx - 4) / (252 + 10 * np.sin(yy / 13))
    under = (np.abs(yy - brim_y) < 34 * np.sqrt(np.clip(1 - reach**2, 0, 1)) + 1) & (reach < 1)
    t = np.clip((206 - yy) / 206, 0, 1)
    top_mid = cx + 4 + 46 * t * t + 10 * np.sin(t * 5)
    top_half = 128 - 70 * t + 6 * np.sin(t * 9)
    crown = (np.abs(xx - top_mid) < top_half) & (yy < 200)
    c = np.clip((xx - top_mid) / top_half, -1, 1)
    wrinkle = 9 * np.sin((yy + c * 26) / 13 + 1.3 * np.sin(xx / 40)) * (0.35 + 0.65 * t) + 5 * np.sin((yy - c * 40) / 7.5)
    crown_top = np.where(crown, np.sqrt(1 - c * c) * 90 + wrinkle, -np.inf)
    value = _lit(crown_top, CANDLE, 1.5) - 0.10 - t * 0.50 - np.clip((xx - cx) / 300, 0, 1) * 0.3
    sheet.put(crown, _cut(value, NIGHT, (0.0, 0.26, 0.54, 0.84)))
    sheet.put(nd.binary_dilation(crown) & ~crown & (yy < 196), INK)
    band = crown & (np.abs(yy - (150 + 16 * (1 - c * c))) < 11)
    sheet.put(band, _cut(value + 0.18, BRASS, (0.02, 0.30, 0.62, 0.92)))
    sheet.put(crown & (np.abs(np.abs(yy - (150 + 16 * (1 - c * c))) - 12) < 1.2), INK)
    # Lit from below, the brim's underside is the bright side of it.
    across = (yy - brim_y) / (34 * np.sqrt(np.clip(1 - reach**2, 0.02, 1)))
    ripple = 0.16 * np.sin(xx / 17 + 1) + 0.10 * np.sin(xx / 7.3)
    value = 0.10 + 0.62 * np.clip(across, -1, 1) + ripple * 0.6 - np.clip((xx - 160) / 420, 0, 1) * 0.62 + 0.18
    sheet.put(under, _cut(value, NIGHT, (0.0, 0.22, 0.50, 0.80)))
    sheet.put(nd.binary_dilation(under) & ~under, INK)
    sheet.put(under & (np.abs(across - 0.80) < 0.07) & (np.mod(xx / 6, 4) < 2.5), BRASS[2])
    return sheet


# How wide each eye is open (lids: upper, lower), and where it looks (px): the frames of his eyes' strip.
LOOKS = (
    (1.00, 1.00, -15, 7),   # at the one in his hand
    (0.72, 0.86, -15, 7),
    (0.40, 0.66, -15, 7),   # narrowed: what is it?
    (0.02, 0.10, -15, 7),   # shut
    (1.22, 1.08, -15, 7),   # wide: it blinked
    (1.00, 1.00, -6, 3),
    (0.92, 0.96, 7, -3),    # away, to the hole
    (0.92, 0.96, 17, 3),
)


def eyes(at: int) -> Sheet:
    """His eyes' strip, frame `at` of LOOKS; it lies on the face at EYES_AT."""
    upper, lower, look_x, look_y = LOOKS[at]
    sheet = Sheet(*EYES_SIZE)
    xx, yy = sheet.xx + EYES_AT[0], sheet.yy + EYES_AT[1]
    for side, (ex, ey) in zip((-1, 1), EYES):
        u = (xx - ex) / 35.0
        arch = np.sqrt(np.clip(1 - np.abs(u) ** 2.1, 0, 1))
        droop = side * u * 3.0 + np.clip(side * u, 0, 1) * 4.5
        up_line = ey + 1 - 19 * upper * arch + droop
        low_line = ey + 4 + 11 * lower * arch + droop * 0.6
        gap = (np.abs(u) < 1) & (yy > up_line) & (yy < low_line)
        ball = np.clip(1 - ((xx - ex) / 38) ** 2 - ((yy - ey) / 30) ** 2, 0, 1)
        value = 0.40 + 0.55 * np.sqrt(ball) - (xx - ex) / 90 - (0.20 if side > 0 else 0) - np.exp(-((yy - up_line) / 6.0) ** 2) * 0.55
        sheet.put(gap, _cut(value, WHITE, (0.12, 0.38, 0.60, 0.98)))
        # A few threads of red: he has not slept.
        for k in range(4):
            line = np.abs(yy - (ey + side * (k * 3 - 4) + 2 * np.sin(xx / 4 + k))) < 0.6
            sheet.put(gap & line & (side * (xx - ex) > 15 + 2 * k), np.array([190, 104, 98]))
        ix, iy = ex + look_x, ey + 1 + look_y
        d = np.hypot(xx - ix, (yy - iy) * 1.02)
        iris = gap & (d < 14.5)
        ray = 0.18 * np.sin(np.arctan2(yy - iy, xx - ix) * 13)
        value = 0.30 + ray + (yy - iy) / 26 - (xx - ix) / 60 - np.exp(-((yy - up_line) / 6.5) ** 2) * 0.4 + (d > 8) * 0.06
        sheet.put(iris, _cut(value, IRIS, (0.0, 0.26, 0.55, 0.86), 0))
        sheet.put(gap & (np.abs(d - 14.2) < 1.2), IRIS[0])
        sheet.put(gap & (d < 6.2), INK)
        sheet.put(gap & (np.hypot(xx - ix + 5, yy - iy - 4) < 3.2), WHITE[4])
        sheet.put(gap & (np.hypot(xx - ix - 5, yy - iy + 5) < 1.5), IRIS[3])
        # The lids: skin over the ball, its fold, its lashes' line.
        lid_top = ey - 25 + droop
        lid = (np.abs(u) < 1.08) & (yy >= lid_top - 4 * arch) & (yy <= up_line) & (np.abs(u) < 1.0)
        value = 0.50 + (yy - up_line) / 60 - u * 0.24 - (0.24 if side > 0 else 0.0)
        sheet.put(lid, _cut(value, SKIN, (0.05, 0.30, 0.58, 0.95)))
        for off in (7, 13):
            fold = lid & (np.abs(yy - (up_line - off * (0.5 + 0.5 * (1.25 - upper)))) < 0.8) & (np.abs(u) < 0.86)
            sheet.put(fold, SKIN[0] if off == 7 else SKIN[1])
        low = (np.abs(u) < 1) & (yy >= low_line) & (yy < low_line + 6 * arch)
        sheet.put(low, _cut(0.62 - u * 0.2 - (0.22 if side > 0 else 0) - (yy - low_line) / 30, SKIN, (0.05, 0.30, 0.58, 0.95)))
        rim = (np.abs(u) < 1.02) & (np.abs(yy - up_line) < 1.7)
        sheet.put(rim, INK)
        sheet.put((np.abs(u) < 0.95) & (np.abs(yy - low_line) < 0.9), SKIN[1])
    return sheet


def brow(side: int) -> Sheet:
    """One brow, a hedge of white hairs: the left one in the picture for -1."""
    sheet = Sheet(132, 60)
    xx, yy = sheet.xx - 66, sheet.yy - 32
    u = xx * side / 58
    line = -9 * (1 - (u - 0.1) ** 2) + 9 * np.clip(u - 0.2, 0, 1) ** 1.5
    thick = 13 * np.clip(1.05 - np.abs(u) ** 2.4, 0, 1) + 3
    off = (yy - line) / thick
    lie = xx * side - yy * 0.9
    tuft = 0.26 * np.sin(lie / 4.3) + 0.20 * np.sin(lie / 9.1 - 1) + 0.10 * np.sin(lie / 1.9)
    mask = (np.abs(u) < 1.0 + 0.04 * np.sin(yy)) & (off > -1 + tuft * 0.8) & (off < 1 + tuft)
    hairs = np.where(mask, np.sqrt(np.clip(1.4 - off * off, 0, None)) * 12 + 6 * np.abs(np.sin(lie / 5.2 + 0.5 * np.sin(yy / 6))) + 2.0 * np.abs(np.sin(lie / 2.1 + 1)), -np.inf)
    value = _lit(hairs, CANDLE, 0.8) - (0.30 if side > 0 else 0.02)
    sheet.put(mask, _cut(value, BEARD, STEPS))
    sheet.put(nd.binary_dilation(mask) & ~mask, SKIN[0] * 0.8)
    return sheet


def moustache() -> Sheet:
    """His moustache, over his mouth: it moves as he speaks."""
    sheet = Sheet(236, 116)
    xx, yy = sheet.xx - 118, sheet.yy - 14
    mask = np.zeros_like(xx, bool)
    height = np.full_like(xx, -np.inf)
    for side in (-1, 1):
        u = np.clip(xx * side / 104, 0, 1.2)
        line = 14 + 26 * u**1.2 + 34 * np.clip(u - 0.5, 0, 1) ** 1.6
        thick = 22 * np.clip(1.06 - u**1.7, 0, 1) ** 0.7 + 1.5
        off = (yy - line) / thick
        rag = 0.12 * np.sin(xx / 3.1 + yy / 6) + 0.08 * np.sin(xx / 1.7)
        one = (xx * side >= -1.5) & (u < 1.02) & (np.abs(off) < 1 + rag)
        flow = off * 1.25
        lock = np.sqrt(np.clip(1.3 - off * off, 0, None)) * 20 + _strands(sheet, flow + side, xx * side * 1.4, 3 + side, 0.8)
        height = np.where(one, np.maximum(height, lock), height)
        mask |= one
    value = _lit(height, CANDLE, 0.8) * (1 - 0.4 * _shaded_from(height, CANDLE, 30)) - np.clip((xx + 50) / 260, 0, 1) * 0.40
    value -= np.exp(-((xx / 5.0) ** 2)) * 0.35
    sheet.put(mask, _cut(value, BEARD, STEPS))
    sheet.put(nd.binary_dilation(mask) & ~mask, SKIN[0] * 0.75)
    return sheet


def looks() -> Sheet:
    """His eyes' strip, every frame of LOOKS below the one before."""
    out = Sheet(EYES_SIZE[0], EYES_SIZE[1] * len(LOOKS))
    for at in range(len(LOOKS)):
        out.paste(eyes(at), 0, at * EYES_SIZE[1])
    return out


def brows() -> Sheet:
    """Both brows, the left one of the picture first."""
    out = Sheet(264, 60)
    out.paste(brow(-1), 0, 0)
    out.paste(brow(1), 132, 0)
    return out
