"""The wizard's hand, seen from above as it reaches down out of the dark (the wizard's castle: the ending, Under the
Table): an old man's, long and bony, ink on two fingers, in the hem of his night robe.

It is a small sculpture, not a flat drawing: bones with flesh on them in three dimensions (`Clay`), posed by its joints
(`Pose`), lit by one candle and cut into the few shades of a ramp. So any pose is the same hand, and two poses can be
walked between (`between`)."""

from __future__ import annotations

from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass, field, replace
from functools import cache

import numpy as np
from scipy import ndimage as nd

from .kit import BRASS, INK, Sheet, noise, ramp

# Old skin by candle light: its shadows go to the violet of the robe.
SKIN = ramp("#38203a", "#6a3b43", "#a8694f", "#dba273", "#f6d3a0")
NAIL = ramp("#4a2a3c", "#80504e", "#bd866c", "#e2b78c", "#f8dfb4")
INK_STAIN = ramp("#100c1c", "#17142c", "#221d3c", "#302a50", "#4b4470")
# His robe: the palette's Night (docs/STYLE.md), with a step more at either end.
NIGHT = ramp("#0f0b1a", "#1b162e", "#2d2549", "#3f3560", "#514574")

# Where the candle is: below in the picture, a little to the left, not high.
CANDLE = np.array([-0.46, 0.60, 0.46])
CANDLE = CANDLE / np.linalg.norm(CANDLE)
# What the dark gives back: from the other side, hardly anything.
BACK = np.array([0.45, -0.70, 0.35])
BACK = BACK / np.linalg.norm(BACK)


def turned(xx: np.ndarray, yy: np.ndarray, by: float, about: tuple[float, float]) -> tuple[np.ndarray, np.ndarray]:
    """The points turned `by` radians `about` one."""
    if not by:
        return xx, yy
    dx, dy = xx - about[0], yy - about[1]
    return about[0] + dx * np.cos(by) - dy * np.sin(by), about[1] + dx * np.sin(by) + dy * np.cos(by)


class Clay:
    """A surface seen from above: the height of the topmost flesh at each art pixel (-inf: none)."""

    def __init__(self, wide: int, high: int, turn: float = 0.0, about: tuple[float, float] = (0.0, 0.0)) -> None:
        """`turn`: the whole of it is turned in the picture by so many radians `about` a point; it is still sculpted
        as if it were not."""
        self.wide, self.high = wide, high
        self.turn, self.about = turn, about
        yy, xx = np.mgrid[0:high, 0:wide].astype(float)
        self.xx, self.yy = turned(xx, yy, -turn, about)
        self.top = np.full((high, wide), -np.inf)

    def limb(self, a: np.ndarray, b: np.ndarray, ra: float, rb: float, steps: int = 0) -> np.ndarray:
        """The top of a limb from `a` to `b` (x, y, height), as thick as `ra` and `rb`."""
        out = np.full((self.high, self.wide), -np.inf)
        far = float(np.hypot(b[0] - a[0], b[1] - a[1]))
        steps = steps or max(2, int(far / 1.5) + 2)
        most = max(ra, rb) + 2
        (ax, ay), (bx, by) = turned(a[0], a[1], self.turn, self.about), turned(b[0], b[1], self.turn, self.about)
        x0, x1 = int(max(0, min(ax, bx) - most)), int(min(self.wide, max(ax, bx) + most))
        y0, y1 = int(max(0, min(ay, by) - most)), int(min(self.high, max(ay, by) + most))
        if x1 <= x0 or y1 <= y0:
            return out
        xx, yy, part = self.xx[y0:y1, x0:x1], self.yy[y0:y1, x0:x1], out[y0:y1, x0:x1]
        for t in np.linspace(0.0, 1.0, steps):
            at = a + (b - a) * t
            r = ra + (rb - ra) * t
            left = r * r - (xx - at[0]) ** 2 - (yy - at[1]) ** 2
            np.maximum(part, np.where(left > 0, at[2] + np.sqrt(np.maximum(left, 0)), -np.inf), out=part)
        return out

    def ball(self, at: np.ndarray, r: float, flat: float = 1.0) -> np.ndarray:
        left = r * r - (self.xx - at[0]) ** 2 - (self.yy - at[1]) ** 2
        return np.where(left > 0, at[2] + np.sqrt(np.maximum(left, 0)) * flat, -np.inf)


def smooth(tops: list[np.ndarray], soft: float) -> np.ndarray:
    """The tops as one skin, their creases `soft` px round."""
    out = tops[0]
    for top in tops[1:]:
        both = np.isfinite(out) & np.isfinite(top)
        most = np.maximum(out, top)
        near = np.zeros_like(most)
        near[both] = np.maximum(soft - np.abs(out[both] - top[both]), 0) / soft
        out = most + near * near * soft * 0.25
    return out


@dataclass(frozen=True)
class Finger:
    """Where it grows from the wrist's middle (x, y; the fingers go down the picture), how it points (radians off
    straight down, + to the right), how far it is bent down at each joint (radians), its bones and how thick each
    joint is."""

    root: tuple[float, float]
    points: float
    bends: tuple[float, float, float]
    bones: tuple[float, float, float]
    thick: tuple[float, float, float, float]
    inked: float = 0.0
    # How far each bone turns aside from the one before it (radians, as `points`).
    turns: tuple[float, float, float] = (0.0, 0.0, 0.0)
    # How much lower it goes besides, for each px of its bones: to pass under another one.
    sinks: float = 0.0


@dataclass(frozen=True)
class Pose:
    """Index, middle, ring, little; the thumb; how far the back of the hand is arched up (radians) and leans over to
    the thumb's side."""

    fingers: tuple[Finger, Finger, Finger, Finger]
    thumb: Finger
    arch: float = 0.12
    leans: float = 0.0


_INDEX = Finger((-41, 122), -0.30, (0.10, 0.62, 0.42), (72, 48, 33), (15.5, 13.4, 11.8, 9.4), 1.0, (0.0, 0.06, 0.05))
_MIDDLE = Finger((-13, 134), -0.08, (0.02, 0.62, 0.42), (82, 55, 35), (16.0, 13.8, 12.0, 9.6), 0.55, (0.0, 0.03, 0.02))
_RING = Finger((15, 129), 0.14, (0.06, 0.64, 0.42), (75, 52, 34), (15.0, 13.0, 11.4, 9.0), 0.0, (0.0, -0.03, -0.03))
_LITTLE = Finger((40, 112), 0.42, (0.10, 0.52, 0.36), (56, 36, 28), (13.0, 11.2, 9.8, 7.8), 0.0, (0.0, -0.08, -0.08))
_THUMB = Finger((-34, 34), -0.95, (0.12, 0.20, 0.14), (62, 55, 38), (20.0, 15.6, 13.8, 11.4), 0.3, (0.0, 0.16, 0.14))


def bent(finger: Finger, bends: tuple[float, float, float], points: float | None = None, turns: tuple[float, float, float] | None = None) -> Finger:
    return replace(finger, bends=bends, points=finger.points if points is None else points, turns=finger.turns if turns is None else turns)


# Over the carpet, spread, its tips on it.
FEELS = Pose((_INDEX, _MIDDLE, _RING, _LITTLE), _THUMB, 0.20)
# Laid flat, to pat.
PATS = Pose(
    (bent(_INDEX, (0.10, 0.20, 0.12), -0.14), bent(_MIDDLE, (0.08, 0.18, 0.12), -0.02), bent(_RING, (0.10, 0.20, 0.12), 0.10), bent(_LITTLE, (0.12, 0.22, 0.14), 0.27)),
    bent(_THUMB, (0.10, 0.12, 0.08), -0.74),
    0.10,
)
# Finger and thumb open round something small, the others out of the way.
OPENS = Pose(
    (bent(_INDEX, (0.04, 0.96, 0.50), 0.00), bent(_MIDDLE, (0.10, 0.80, 0.46), 0.09), bent(_RING, (0.12, 0.70, 0.42), 0.21), bent(_LITTLE, (0.02, 0.42, 0.32), 0.42)),
    bent(_THUMB, (0.36, 0.10, 0.06), -0.60, (0.0, 0.24, 0.20)),
    0.16,
)
# And closed on it: tip to tip.
TAKES = Pose(
    (bent(_INDEX, (0.06, 1.42, 0.50), 0.12, (0.0, 0.0, 0.0)), bent(_MIDDLE, (0.14, 0.98, 0.54), 0.14), bent(_RING, (0.14, 0.80, 0.48), 0.24), bent(_LITTLE, (0.0, 0.40, 0.30), 0.42)),
    bent(_THUMB, (0.50, 0.05, 0.05), -0.22, (0.0, 0.12, 0.13)),
    0.16,
)


def between(a: Pose, b: Pose, share: float) -> Pose:
    """The hand `share` of the way from `a` to `b`."""

    def mix(p: float, q: float) -> float:
        return p + (q - p) * share

    def finger(p: Finger, q: Finger) -> Finger:
        return replace(p, points=mix(p.points, q.points), bends=tuple(mix(m, n) for m, n in zip(p.bends, q.bends)), turns=tuple(mix(m, n) for m, n in zip(p.turns, q.turns)))

    fingers = tuple(finger(p, q) for p, q in zip(a.fingers, b.fingers))
    return Pose(fingers, finger(a.thumb, b.thumb), mix(a.arch, b.arch), mix(a.leans, b.leans))


@dataclass
class _Bones:
    """A finger laid out: its joints (x, y, height), and which way each bone goes over the picture."""

    joints: list[np.ndarray] = field(default_factory=list)


def _laid(finger: Finger, wrist: np.ndarray, arch: float, size: float) -> _Bones:
    down, aside = -arch, finger.points
    at = wrist + np.array([finger.root[0], finger.root[1] * np.cos(arch), finger.root[1] * np.sin(arch)]) * size
    out = _Bones([at])
    for bone, bend, turn in zip(finger.bones, finger.bends, finger.turns):
        down += bend
        aside += turn
        way = np.array([np.sin(aside) * np.cos(down), np.cos(aside) * np.cos(down), -np.sin(down)])
        at = at + (way - np.array([0.0, 0.0, finger.sinks])) * bone * size
        out.joints.append(at)
    return out


def tips(pose: Pose, wrist: tuple[float, float], size: float = 1.0) -> list[np.ndarray]:
    """Where the tips are (x, y, height): the thumb's first, then the index's on."""
    base = np.array([wrist[0], wrist[1], 40.0 * size])
    return [_laid(f, base, pose.arch, size).joints[-1] for f in (pose.thumb, *pose.fingers)]


def _lit(top: np.ndarray, light: np.ndarray, soft: float) -> np.ndarray:
    solid = np.where(np.isfinite(top), top, np.nanmin(np.where(np.isfinite(top), top, np.nan)) - 6)
    if soft:
        solid = nd.gaussian_filter(solid, soft)
    gy, gx = np.gradient(solid)
    size = np.sqrt(gx * gx + gy * gy + 1.0)
    return (-gx * light[0] - gy * light[1] + light[2]) / size


def _shaded_from(top: np.ndarray, light: np.ndarray, reach: int = 70) -> np.ndarray:
    """Where flesh stands between a pixel and the candle (0 to 1)."""
    flat = np.hypot(light[0], light[1])
    way = np.array([light[0], light[1]]) / flat
    rise = light[2] / flat
    solid = np.where(np.isfinite(top), top, -1e6)
    out = np.zeros_like(top)
    for far in range(3, reach, 2):
        moved = nd.shift(solid, (-way[1] * far, -way[0] * far), order=0, cval=-1e6)
        out = np.maximum(out, np.clip((moved - solid - rise * far) / 3.0, 0, 1))
    return out


def _cut(value: np.ndarray, colours: np.ndarray, steps: tuple[float, ...], clean: int = 3) -> np.ndarray:
    """The ramp's shade by how lit it is; single stray pixels go."""
    at = np.zeros(value.shape, int)
    for step in steps:
        at += value > step
    if clean:
        at = nd.median_filter(at, clean)
    return colours[at]


STEPS = (0.07, 0.36, 0.66, 0.92)


def draw(sheet: Sheet, wrist: tuple[float, float], pose: Pose = FEELS, size: float = 1.0, candle: np.ndarray = CANDLE, turn: float = 0.0) -> np.ndarray:
    """The hand on `sheet`, its wrist's middle at `wrist` (art pixels), the fingers down (turned by `turn` radians in
    the picture), lit from `candle`. Returns whose flesh is on top at each pixel: 0 the thumb, 1 to 4 the fingers, 9
    the hand, -1 none."""
    clay = Clay(sheet.wide, sheet.high, turn, wrist)
    base = np.array([wrist[0], wrist[1], 40.0 * size])
    tops: list[np.ndarray] = []
    colours = np.zeros((sheet.high, sheet.wide), int)  # 0 skin, 1 nail
    stain = np.zeros((sheet.high, sheet.wide), bool)
    owner = np.full((sheet.high, sheet.wide), -1)
    best = np.full((sheet.high, sheet.wide), -np.inf)
    nails: list[tuple[np.ndarray, np.ndarray]] = []

    def join(top: np.ndarray, who: int) -> np.ndarray:
        nonlocal best
        over = top > best
        owner[over] = who
        best = np.maximum(best, top)
        return over

    hands = [_laid(f, base, pose.arch, size) for f in pose.fingers]
    # The back of the hand: a fan of bones from the wrist to the knuckles, flesh between them.
    back: list[np.ndarray] = []
    for at, bones in enumerate(hands):
        knuckle = bones.joints[0]
        start = base + np.array([(-14 + at * 10) * size, 6 * size, 2 * size])
        back.append(clay.limb(start, knuckle - np.array([0, -3, 3.5]) * size, 22 * size, 16.5 * size))
    back.append(clay.limb(base + np.array([-2, -90, -6]) * size, base + np.array([-1, 4, 0]) * size, 23 * size, 25 * size))
    # The ball of the thumb.
    thumb = _laid(pose.thumb, base, pose.arch, size)
    back.append(clay.limb(base + np.array([-14, 16, -10]) * size, thumb.joints[0] + np.array([0, 0, -6]) * size, 20 * size, 18 * size))
    palm = smooth(back, 18 * size)
    # Sinews from the wrist to each knuckle, and the knuckles.
    for at, bones in enumerate(hands):
        knuckle = bones.joints[0]
        start = base + np.array([(-9 + at * 6.5) * size, 14 * size, 20.5 * size])
        sinew = clay.limb(start, knuckle + np.array([0, -8, 11.0]) * size, 3.0 * size, 5.0 * size)
        palm = smooth([palm, sinew], 5 * size)
        bump = clay.ball(knuckle + np.array([0, 1, 1.5]) * size, 16.4 * size * (0.86 if at == 3 else 1.0))
        palm = smooth([palm, bump], 9 * size)
    # The wrist's two bones.
    palm = smooth([palm, clay.ball(base + np.array([14, -22, 8]) * size, 14 * size)], 12 * size)

    skins: list[np.ndarray] = []
    for at, (finger, bones) in enumerate(zip((pose.thumb, *pose.fingers), (thumb, *hands))):
        j, r = bones.joints, [t * size for t in finger.thick]
        parts: list[np.ndarray] = []
        for i in range(3):
            # Waisted between the joints: skin and bone.
            half = (j[i] + j[i + 1]) * 0.5
            waist = min(r[i], r[i + 1]) * (0.93 if i < 2 else 1.04)
            parts.append(clay.limb(j[i], half, r[i] * (0.98 if i else 0.94), waist))
            parts.append(clay.limb(half, j[i + 1], waist, r[i + 1]))
        skin = smooth(parts, 7 * size)
        for i in (1, 2):
            skin = smooth([skin, clay.ball(j[i] + np.array([0, 0, 0.6]) * size, r[i] * 1.07)], 5.0 * size)
        # Folds over the joints: rings of skin, more as it is straight.
        for i in (1, 2):
            way = j[i + 1] - j[i - 1]
            far = np.hypot(way[0], way[1])
            if far < 6 * size:
                continue
            way = way / far
            along = (clay.xx - j[i][0]) * way[0] + (clay.yy - j[i][1]) * way[1]
            across = -(clay.xx - j[i][0]) * way[1] + (clay.yy - j[i][1]) * way[0]
            open_by = np.clip(1.25 - finger.bends[i], 0.25, 1.0)
            for off in (-5.5, -1.8, 1.8, 5.5) if i == 1 else (-2.4, 1.6):
                bow = across * across / (r[i] * 4.2) * (1 if off > 0 else -1) * -0.6
                line = np.exp(-(((along - off * size - bow) / (1.05 * size)) ** 2))
                fades = np.clip(1.15 - (np.abs(across) / (r[i] * 0.92)) ** 3, 0, 1)
                skin = np.where(np.isfinite(skin), skin - line * fades * 1.35 * size * open_by, skin)
        # The nail: a plate laid into the end of the finger, seen while the end is not turned under.
        way = j[3] - j[2]
        far = np.hypot(way[0], way[1])
        tilt = far / max(np.linalg.norm(way), 1e-6)
        # Curled right round, its end is under it, out of sight: no nail, no ink.
        under = sum(finger.bends) - pose.arch > 1.75
        if tilt > 0.30 and not under:
            way = way / max(far, 1e-6)
            centre = j[3][:2] + way[:2] * 1.5 * size
            along = ((clay.xx - centre[0]) * way[0] + (clay.yy - centre[1]) * way[1]) / tilt
            across = -(clay.xx - centre[0]) * way[1] + (clay.yy - centre[1]) * way[0]
            wide, long = r[3] * 0.68, r[3] * 1.30
            plate = (np.abs(across / wide) ** 2.6 + np.abs(along / long) ** 2.8) < 1
            plate &= np.isfinite(skin)
            groove = nd.binary_dilation(plate, iterations=1) & ~plate & (along < long * 0.72)
            skin = np.where(groove, skin - 2.6 * size, skin)
            skin = np.where(plate, skin + 1.2 * size, skin)
            nails.append((plate & np.isfinite(skin), along / long))
        else:
            nails.append((np.zeros_like(stain), along * 0))
        if finger.inked and not under:
            # Ink from the pen: worst at the tip's side, up over the first joint, never washed off.
            way3 = j[3] - j[2]
            flat = max(np.hypot(way3[0], way3[1]), 1e-6)
            tight = max(flat / np.linalg.norm(way3), 0.25)
            s = ((clay.xx - j[3][0]) * way3[0] + (clay.yy - j[3][1]) * way3[1]) / flat / tight
            c = (-(clay.xx - j[3][0]) * way3[1] + (clay.yy - j[3][1]) * way3[0]) / flat
            up = (s + 14 * size) / (13 * size)
            blot = up * up + ((c - 5 * size) / (11 * size)) ** 2 < 0.35 + 0.65 * finger.inked + 0.30 * np.sin(np.arctan2(c - 5 * size, s + 14 * size) * 5)
            drops = np.hypot(s + 34 * size, c + 3 * size) < 2.6 * size * finger.inked
            stain_here = np.isfinite(skin) & (blot | drops)
        else:
            stain_here = np.zeros_like(stain)
        skins.append(skin)
        tops.append(skin)
        over = join(skin, at)
        stain = np.where(over, stain_here, stain)
    # The fingers grow out of the hand: one skin at the knuckles, apart from each other everywhere else.
    whole = np.full_like(palm, -np.inf)
    for skin in skins:
        whole = np.maximum(whole, smooth([skin, palm], 12 * size))
    palm_over = palm > best
    owner[palm_over] = 9
    stain &= ~palm_over
    # A vein or two over the sinews.
    for x0, x1, sway in ((-20, -26, 1.0), (10, 24, -1.0)):
        for t in np.linspace(0.12, 0.92, 60):
            at = base + np.array([x0 + (x1 - x0) * t + np.sin(t * 9) * 5 * sway, 16 + t * 88, 0]) * size
            d = np.hypot(clay.xx - at[0], clay.yy - at[1])
            whole = np.where(np.isfinite(whole), np.maximum(whole, np.minimum(whole + 1.3 * size, palm + np.sqrt(np.maximum((2.2 * size) ** 2 - d * d, 0)) * 0.7)), whole)

    here = np.isfinite(whole)
    key = _lit(whole, candle, 0.9 * size)
    fill = _lit(whole, BACK, 1.6 * size)
    shade = _shaded_from(whole, candle)
    hollow = np.where(here, whole, 0) - nd.gaussian_filter(np.where(here, whole, np.min(whole[here]) - 4), 9 * size)
    value = key * (1 - 0.80 * shade) + np.clip(hollow / (26 * size), -0.16, 0.10)
    grain = noise(sheet.high, sheet.wide, 5 * size, 5, 2) - 0.5
    value += grain * 0.05
    skin = _cut(value, SKIN, STEPS)
    # The dark side has a thread of the room's own cold light on it.
    rim = here & ~nd.binary_erosion(here, iterations=max(2, int(3 * size)))
    cold = rim & (value < STEPS[0] + 0.10) & (fill > 0.70)
    skin[cold] = (SKIN[1] + NIGHT[4]) * 0.5
    # Spots of age on the back of the hand.
    spots = noise(sheet.high, sheet.wide, 7 * size, 77, 1)
    aged = here & (owner == 9) & (spots > 0.80) & (value > STEPS[1])
    skin[aged] = np.where((value[aged] > STEPS[2])[:, None], SKIN[2] * 0.55 + SKIN[3] * 0.45, SKIN[2] * 0.75 + SKIN[1] * 0.25)
    inked = _cut(value, INK_STAIN, STEPS)
    skin[stain & here] = inked[stain & here]
    for at, (plate, along) in enumerate(nails):
        mine = plate & (owner == at)
        horn = _cut(value + 0.02, NAIL, STEPS, 0)
        skin[mine] = horn[mine]
        end = mine & (along > 0.70)
        skin[end] = np.where((value[end] > 0.35)[:, None], NAIL[4], NAIL[2])
        moon = mine & (along < -0.62)
        skin[moon] = np.where((value[moon] > 0.35)[:, None], NAIL[4], NAIL[2])
        dirty = mine & (along > 0.88)
        skin[dirty] = NIGHT[1]
        if (pose.thumb, *pose.fingers)[at].inked >= 1.0:
            rim = mine & (np.abs(along) > 0.62)
            skin[rim] = inked[rim]
    sheet.put(here, skin)
    # Its lines: round it, and where one finger lies over another.
    line = nd.binary_dilation(here) & ~here
    sheet.put(line, INK)
    solid = np.where(here, whole, -1e3)
    drop = np.maximum.reduce([np.roll(solid, s, axis) - solid for s in (1, -1) for axis in (0, 1)])
    crease = here & (drop > 7 * size)
    sheet.put(crease, SKIN[0] * 0.75)
    return np.where(here, owner, -1)


def drape(sheet: Sheet, wrist: tuple[float, float], size: float = 1.0, long: float = 420.0, seed: int = 3, candle: np.ndarray = CANDLE, turn: float = 0.0) -> None:
    """His sleeve on `sheet`, from its hem at the wrist up out of the picture: heavy night cloth hanging in folds from
    the arm in it, its gold thread half pulled out, dark by dark steps upwards."""
    k = size
    xx, yy = turned(sheet.xx.astype(float), sheet.yy.astype(float), -turn, wrist)
    up = (wrist[1] - yy) / k
    aside = (xx - wrist[0]) / k
    sag = noise(sheet.high, sheet.wide, 60 * k, seed, 2) - 0.5
    left = -46 - np.clip(up, 0, None) * 0.105 + sag * 10
    right = 52 + np.clip(up, 0, None) * 0.165 + sag * 13
    middle, half = (left + right) * 0.5, (right - left) * 0.5
    round_by = np.clip((aside - middle) / half, -1.2, 1.2)
    # The hem bows round the wrist, and is not quite even.
    hem = 17 * np.sqrt(np.clip(1 - round_by**2, 0, 1)) + 2.4 * np.sin(round_by * 7 + 1) + 1.2 * np.sin(round_by * 17)
    inside = (np.abs(round_by) < 1) & (up > -hem) & (up < long)
    dome = np.sqrt(np.clip(1 - round_by**2, 0, 1)) * half * 0.62
    # Folds: from the elbow they fall to the hem, wider there; a few cross ones where the arm bends it.
    fan = round_by * (1 + 0.10 * np.sin(up / 40)) + 0.10 * np.sin(up / 33 + 1.4)
    folds = 6.2 * np.sin(fan * 8.2 + 0.7 + up / 95) + 3.6 * np.sin(fan * 15.5 - up / 60) * np.clip(1.2 - up / 230, 0.25, 1)
    cross = 7.5 * np.exp(-(((up - 120 - round_by * 46) / 11) ** 2)) + 6 * np.exp(-(((up - 150 - round_by * 60) / 9) ** 2)) - 5 * np.exp(-(((up - 135 - round_by * 52) / 8) ** 2))
    height = (dome + folds + cross) * k
    # The hem is turned up: a thick edge.
    off_hem = up + hem
    height += 4.0 * k * np.exp(-(((off_hem - 5) / 4.5) ** 4))
    top = np.where(inside, height, -np.inf)
    value = _lit(top, candle, 1.4 * k) * (1 - 0.6 * _shaded_from(top, candle, 40))
    value += (noise(sheet.high, sheet.wide, 3 * k, seed + 5, 1) - 0.5) * 0.06
    # The candle does not reach far up it.
    value -= np.clip((up - 40) / 300, 0, 1) * 0.75
    cloth = _cut(value, NIGHT, (0.02, 0.30, 0.60, 0.88))
    sheet.put(inside, cloth)
    # The thread: long stitches in gold along the hem, some gone, one end hanging.
    stitch = inside & (np.abs(off_hem - 15) < 1.5) & (np.mod(round_by * 9 + 0.3, 1) < 0.62) & ~((round_by > 0.12) & (round_by < 0.42))
    bright = value > 0.42
    sheet.put(stitch & bright, BRASS[3])
    sheet.put(stitch & ~bright, BRASS[1])
    for t in np.linspace(0, 1, 90):
        x, y = wrist[0] + (middle.mean() + half.mean() * 0.42 + 4 * np.sin(t * 5)) * k, wrist[1] + (4 + t * 34) * k
        sheet.put(np.hypot(xx - x, yy - y) < 0.75 * k, BRASS[2] if t < 0.7 else BRASS[3])
    # A patch, sewn on by someone in a hurry.
    patch = inside & (np.abs(aside - middle + 24 + up * 0.08) < 15) & (np.abs(up - 78) < 17 + 2 * np.sin(aside / 4))
    edge = patch & ~nd.binary_erosion(patch, iterations=max(1, int(k)))
    grey = _cut(value + 0.05, ramp("#1f1a26", "#3a3142", "#5a4b5c", "#7b6878", "#9c8794"), (0.02, 0.30, 0.60, 0.88))
    sheet.put(patch, grey)
    sheet.put(edge & (np.mod(np.floor((xx + yy) / (3 * k)), 2) == 0), BRASS[2])
    line = nd.binary_dilation(inside) & ~inside
    sheet.put(line, INK)


# The hand in the picture: how big it is over `Pose`'s measures, one frame's size and its wrist in it, and the frames:
# it feels its way (a loop: each finger in turn is lifted and set down a little further on), lays itself flat, and opens
# and closes on something small.
HAND_SIZE = 1.62
FRAME = (520, 560)
WRIST = (292.0, 66.0)
FEELING, PATTING, TAKING = 8, 3, 7
FRAMES = FEELING + PATTING + TAKING
ACROSS = 6
TURN = 2.0 * np.pi


def _feeling(at: int) -> Pose:
    """Frame `at` of the loop, the first FEELS itself but for the finger that is up."""
    turn = at / FEELING
    fingers = []
    for k, finger in enumerate(FEELS.fingers):
        up = max(0.0, np.cos((turn - 0.12 - k * 0.2) * TURN)) ** 3
        aside = 0.05 * np.sin((turn - k * 0.2) * TURN)
        fingers.append(bent(finger, (finger.bends[0] - 0.30 * up, finger.bends[1] - 0.10 * up, finger.bends[2] + 0.12 * up), finger.points + aside))
    up = max(0.0, np.cos((turn - 0.86) * TURN)) ** 3
    thumb = bent(FEELS.thumb, (FEELS.thumb.bends[0] - 0.20 * up, FEELS.thumb.bends[1], FEELS.thumb.bends[2]), FEELS.thumb.points + 0.10 * np.sin(turn * TURN))
    return Pose(tuple(fingers), thumb, FEELS.arch)


def pose_at(at: int) -> Pose:
    if at < FEELING:
        return _feeling(at)
    if at < FEELING + PATTING:
        return between(_feeling(0), PATS, (at - FEELING + 1) / PATTING)
    share = (at - FEELING - PATTING + 1) / TAKING
    return between(_feeling(0), OPENS, share / 0.57) if share <= 0.57 + 1e-6 else between(OPENS, TAKES, (share - 0.57) / 0.43)


def frame(at: int) -> Sheet:
    sheet = Sheet(*FRAME)
    draw(sheet, WRIST, pose_at(at), HAND_SIZE)
    return sheet


def sheet() -> Sheet:
    """Every frame of it, ACROSS a row."""
    out = Sheet(FRAME[0] * ACROSS, FRAME[1] * ((FRAMES + ACROSS - 1) // ACROSS))
    with ProcessPoolExecutor() as hands:
        drawn = list(hands.map(frame, range(FRAMES)))
    for at in range(FRAMES):
        out.paste(drawn[at], at % ACROSS * FRAME[0], at // ACROSS * FRAME[1])
    return out


def sleeve() -> Sheet:
    """His sleeve, its hem's middle at (240, 846): it lies over the wrist and goes up out of the picture."""
    out = Sheet(480, 900)
    drape(out, (240, 822), HAND_SIZE, 900)
    return out


# The hand held up before his face, the stem of something small between finger and thumb: ROLLS frames, as it rolls it
# from the one side to the other. The arm comes up from the left below, and is so long that it has left the picture on the
# left before its end: he takes it up out of the picture, and nobody must see where it stops.
HELD = (700, 1260)
HELD_WRIST = (420.0, 750.0)
ROLLS = 5
ARM = 0.35


def _rolls(share: float) -> Pose:
    """The grip, its fingertip before the stem and the thumb behind, slid past each other by
    `share` (-1 to 1), so that what is between them rolls."""
    index = replace(bent(_INDEX, (0.40 - 0.09 * share, 0.45, 0.0), -0.60, (0.0, -0.15, -0.10)), inked=0.35)
    thumb = replace(
        bent(_THUMB, (0.30, 0.06, 0.02), -0.515, (0.0, 0.12, 0.12)),
        root=(-50, 48), bones=tuple(bone * (1.086 - 0.022 * share) for bone in _THUMB.bones), sinks=0.30,
    )
    return Pose((index, bent(_MIDDLE, (0.35, 1.15, 0.70), -0.05 + 0.01 * share), bent(_RING, (0.55, 1.25, 0.80), 0.08), bent(_LITTLE, (0.62, 1.20, 0.80), 0.25)), thumb, 0.16)


def _held(at: int) -> tuple[np.ndarray, np.ndarray]:
    """Frame `at`: what is before the stem, and the thumb behind it."""
    out = Sheet(*HELD)
    candle = CANDLE * np.array([-1.0, -1.0, 1.0])
    whose = draw(out, HELD_WRIST, _rolls(at / (ROLLS - 1) * 2.0 - 1.0), HAND_SIZE, candle, ARM)
    drape(out, (HELD_WRIST[0] + 16 * np.sin(ARM), HELD_WRIST[1] - 16 * np.cos(ARM)), HAND_SIZE, 1000, 3, candle, ARM)
    pixels = out.pixels[::-1, ::-1]
    thumb = whose[::-1, ::-1] == 0
    others = nd.binary_dilation(whose[::-1, ::-1] > 0)
    behind = nd.binary_dilation(thumb) & ~others
    front, back = pixels.copy(), pixels.copy()
    front[behind] = 0
    back[~behind] = 0
    return front, back


@cache
def _held_all() -> tuple[tuple[np.ndarray, np.ndarray], ...]:
    with ProcessPoolExecutor() as hands:
        return tuple(hands.map(_held, range(ROLLS)))


def held_up(layer: int) -> Sheet:
    """Its frames side by side: `layer` 0 what goes before the stem, 1 what goes behind it."""
    out = Sheet(HELD[0] * ROLLS, HELD[1])
    for at, layers in enumerate(_held_all()):
        out.pixels[:, at * HELD[0]:(at + 1) * HELD[0]] = layers[layer]
    return out
