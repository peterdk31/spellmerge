# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Favourite, the King: the players' own curl, as it would dream of itself. The one staff the wizard
still holds."""
from __future__ import annotations
import math

from finish import dressed
from shapes import *  # noqa: F403

SIZE = (190, 220)
FLOOR = 213.0


def _planes(part: Part, shade: Callable[[float, float], int]) -> Part:
    """`part` in flat planes: `shade` (0 dark, 1, 2 light) of each point, where it is drawn."""
    inner = part.test

    def test(x: float, y: float) -> Hit | None:
        hit = inner(x, y)
        return None if hit is None else Hit(hit.normal, shade(x, y), 0.0)

    part.test, part.surface = test, "planes"
    return part


# Where the lacquer comes off: the share up the shaft, how far to the side, how long and wide the chip is.
CHIPS = ((0.72, -2.5, 9.0, 5.0), (0.93, 3.0, 9.0, 5.0), (0.36, 3.0, 8.0, 4.4), (0.83, 3.5, 7.0, 4.0), (0.27, -3.0, 6.0, 4.2), (0.44, -3.0, 5.0, 3.6))
# The turns of its gold ribbon (shares up the shaft), and those that are gone once it is worn.
TURNS, LOST_TURNS = (0.22, 0.33, 0.44, 0.76, 0.88), (0.33, 0.76)


def _chipped(line: list[Point], grown: float) -> Where:
    """Where the lacquer is off, `grown` (0 to 1) of the way: long chips along the wood, one after another, and the
    bare track of each turn of ribbon that is gone."""
    chips = []
    for i, (t, side, high, wide) in enumerate(CHIPS):
        size = min(1.0, max(0.0, grown * 1.6 - i * 0.12))
        if size > 0.0:
            (x, y), (dx, dy) = along(line, t)
            x, y, high, wide = x - dy * side, y + dx * side, high * size, wide * size
            chips.append(inside([(x - wide * 0.3, y - high), (x + wide * 0.5, y - high * 0.5), (x + wide, y + high * 0.2), (x + wide * 0.2, y + high), (x - wide * 0.7, y + high * 0.6), (x - wide, y - high * 0.3)], smooth=False))
    tracks = [band(line, t, 9.0, 2.0, 5.0).test for t in LOST_TURNS] if grown > 0.5 else []
    return lambda px, py: any(chip(px, py) for chip in chips) or any(track(px, py) is not None for track in tracks)


def _shaft(line: list[Point], worn: float) -> list[Part]:
    """White lacquer wound with a gold ribbon from the neck to a gold foot; under it, plain wood like everybody's.
    `worn` (0 to 1): how far that comes through."""
    radii = [6.6, 6.8, 7.0, 7.4]
    parts = [relit(limb(line, radii, material="Bone"), 0.34, 0.66)]
    if worn > 0.0:
        parts.append(clip(limb(line, radii, material="Wood", surface="wood", seed=3), _chipped(line, worn)))
    held = limb(line, [r + 0.9 for r in radii]).test
    for t in TURNS:
        if worn > 0.5 and t in LOST_TURNS:
            continue
        parts.append(clip(band(line, t, 9.0, 2.3, 5.0, material="Spark", surface="calm"), lambda px, py: held(px, py) is not None))
    # Where the wizard's hand goes: a sleeve of its cloak's velvet, wound on in broad turns.
    grip = stretch(line, 0.52, 0.66, 8.2, material="Mana", surface="calm")
    sleeve = grip.test
    folds = [clip(band(line, t, 9.0, 0.45, 4.0, colour=sr.PALETTE["Mana"][0], seam=False), lambda px, py: sleeve(px, py) is not None) for t in (0.555, 0.59, 0.625)]
    parts += [grip, *folds] + [band(line, t, 8.6, 2.2, material="Spark", surface="calm") for t in (0.51, 0.67)]
    # Its foot, never once put down hard: a clean point in three planes.
    x, y = line[0]
    foot = mass([(x - 8, y - 11), (x + 8, y - 11), (x + 6, y - 2), (x + 2.4, y + 8), (x, y + 12), (x - 2.4, y + 8), (x - 6, y - 2)], rim=3, smooth=False, material="Spark")
    across = lambda px, py: (px - x) / max(1.0, 8.0 * (y + 13 - py) / 24.0)  # noqa: E731
    parts += [ball((x, y - 13), 10.4, 5.0, material="Spark", surface="calm"), _planes(foot, lambda px, py: 2 if across(px, py) < -0.35 else 1 if across(px, py) < 0.4 else 0)]
    return parts


def _porcelain(c: Point, mood: str) -> dict[str, list[Part]]:
    """A powdered face, brow up, looking down at you: the powder in the light, one shadow round its far side."""
    x, y = c
    plate = mass([(x - 27, y - 14), (x - 14, y - 25), (x + 12, y - 25), (x + 27, y - 13), (x + 27, y + 6), (x + 14, y + 24), (x, y + 29), (x - 14, y + 24), (x - 27, y + 6)], rim=6, material="Bone")
    lit = lambda px, py, ox, oy, r: ((px - x - ox) / 27) ** 2 + ((py - y - oy) / 27) ** 2 < r * r  # noqa: E731
    out: dict[str, list[Part]] = {"face": [_planes(plate, lambda px, py: 2 if lit(px, py, -7, -6, 1.02) else 1 if lit(px, py, -4.5, -4, 1.12) else 0)], "eyes": [], "lids": [], "brows": []}
    parts = out["eyes"]
    for side in (-1, 1):
        e = (x + side * 12.4, y - 1)
        out["face"].append(ball((x + side * 17, y + 14), 4.6, 3.2, colour="#f5cfa8", seam=False))
        if mood == "admire":
            parts.append(limb([(e[0] - 9, y - 2), (e[0], y + 4), (e[0] + 9, y - 2)], [1.6, 2.0, 1.6], colour=OUTLINE, seam=False))
        else:
            lid = {"cast": (0.24, 0.34), "undone": (0.15, 0.25) if side < 0 else (0.5, 0.4)}.get(mood, (0.5, 0.6) if side < 0 else (0.6, 0.5))
            parts += eye(e, 10.4, 10.0, (0.35, 0.5))
            out["lids"] += upper_lid(e, lid)
        out["lids"] += lashes(side, e)
        up = 6 if side > 0 and mood != "undone" else 0
        out["brows"].append(limb([(x + side * 3, y - 14 - up * 0.3), (x + side * 13, y - 20 - up), (x + side * 24, y - 14 - up)], [2.0, 3.2, 1.2], material="Oil", surface="calm"))
    out["face"].append(ball((x + 9, y + 18), 1.4, 1.4, colour=OUTLINE, seam=False))
    return out


def upper_lid(e: Point, lid: tuple[float, float]) -> list[Part]:
    """A painted lid with one flat edge, down to these shares of the eye's height at its left and right side."""
    (x, y), (left, right) = e, lid
    edge = lambda px: y - 10.0 + 20.0 * (left + (right - left) * (px - x + 10.4) / 20.8)  # noqa: E731
    painted = lidded(e, 10.4, 10.0, lid, "Void")[0]
    painted.surface = "calm"
    return [painted, clip(ball(e, 10.4, 10.0, colour=OUTLINE, seam=False), lambda px, py: edge(px) <= py < edge(px) + 1.0)]


def lashes(side: int, e: Point) -> list[Part]:
    """What it does its eyes up with: two long strokes."""
    x, y = e
    return [rod((x + side * (8.4 + k), y - 1 - k * 2.6), (x + side * (15.5 + k * 0.2), y - 3.6 - k * 5.0), 1.5, 0.4, colour=OUTLINE, seam=False) for k in (0, 1)]


def crown_leaf() -> list[Part]:
    """A leaf of its crown, about its root: flat gold, dark where it goes in under the curl and along its fold. (It
    sits on the curl at any turn, so it has no lit side.)"""
    edge = [(-3, 5), (2, -6), (14, -11), (24, -5), (19, 0), (17, -4), (10, 0), (6, 7)]
    fold = limb([(4, 0), (12, -5.4), (19, -5)], [1.0, 0.9, 0.5]).test
    return [_planes(mass(edge, rim=3, material="Spark"), lambda x, y: 0 if x - y * 0.5 < 3.0 or fold(x, y) else 1)]


def stud() -> Part:
    """What rivets the crown to the curl: gold in gold."""
    return ball((0, 0), 3.4, 3.4, material="Spark", surface="calm")


def jewel() -> list[Part]:
    """Its one jewel, table cut: a flat middle, the facets toward the light and those away from it."""
    corners = lambda r: [(math.cos(k * math.pi / 4 + 0.39) * r, math.sin(k * math.pi / 4 + 0.39) * r) for k in range(8)]  # noqa: E731
    table = inside(corners(4.6), smooth=False)
    cut = _planes(poly(corners(8.6), material="Ice"), lambda x, y: 1 if table(x, y) else 2 if x + y < 0 else 0)
    return [ball((0, 0), 10.6, 10.6, material="Spark", surface="calm"), cut]


def _curl(c: Point, limp: bool) -> list[Part]:
    """The great gold curl, sprung from the neck and round the face; undone, it hangs."""
    parts: list[Part] = []
    x, y = c
    if limp:
        line = [(x - 2, y + 40), (x - 32, y + 26), (x - 42, y - 6), (x - 22, y - 38), (x + 16, y - 44), (x + 42, y - 22), (x + 50, y + 8), (x + 46, y + 28)]
        gem = (x + 45, y + 36)
        parts.append(relit(limb(line, [9, 10, 10, 9.6, 8.6, 7.4, 6, 4.6], material="Spark"), 0.36, 0.8))
    else:
        spiral = [(x + math.cos(t) * r, y + math.sin(t) * r) for t, r in ((2.2 + i * 0.36, 43 - i * 0.55) for i in range(16))]
        line = [(x - 1, y + 46), (x - 12, y + 42)] + spiral
        for i in range(3, 13, 2):
            px, py = spiral[i - 1]
            a = math.atan2(py - y, px - x)
            parts += turned(crown_leaf(), (0, 0), a + 0.55, (px + math.cos(a) * 7, py + math.sin(a) * 7), 0.95)
        parts.append(relit(limb(line, [9, 10, 10.4, 10.2, 9.6, 8.8, 7.8, 6.6, 5.0], material="Spark"), 0.36, 0.8))
        parts += [part for i in (1, 4, 9) for part in turned([stud()], (0, 0), 0.0, spiral[i])]
        gem = spiral[6]
    parts += turned(jewel(), (0, 0), 0.0, gem)
    return parts


# The folds of half its cloak, from its outer edge in: where each hangs at the hem (a share of its width), and how wide
# its lit side and its shadow are there.
FOLDS = ((0.1, 0.13, 0.12), (0.45, 0.12, 0.17), (0.8, 0.0, 0.16))


def _velvet(shape: list[Point], side: int) -> Part:
    """Cloth hung from its collar: a few big folds that open toward the hem, each a shadow with its lit side to the left."""
    outer, inner = [shape[1], shape[2], shape[3], shape[4]], [shape[0], shape[-1], shape[-2]]
    top, foot = shape[0][1], max(y for _, y in shape)

    def across(points: list[Point], y: float) -> float:
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            if y <= by:
                return ax + (bx - ax) * max(0.0, y - ay) / ((by - ay) or 1.0)
        return points[-1][0]

    def shade(x: float, y: float) -> int:
        down = (y - top) / (foot - top)
        a, b = across(outer, y), across(inner, y)
        share = (x - a) / ((b - a) or 1.0)
        for at, light, dark in FOLDS:
            # A fold leans a little on its way down, and starts lower the further in it is.
            at += 0.05 * math.sin(down * 3.0 + at * 4.0)
            wide = min(1.0, max(0.0, (down - 0.06 - at * 0.16) * 1.5))
            off = (share - at) * -side
            if 0.0 < off < dark * wide:
                return 0
            if -light * wide < off <= 0.0:
                return 2
        return 1

    return _planes(mass(shape, rim=5, smooth=False, material="Mana"), shade)


def _cape(x: float, y: float, fling: float, torn: bool) -> dict[str, list[Part]]:
    """A short cloak of night blue velvet with an ermine edge, off its shoulders: the shaft goes on
    below it."""
    f = fling
    left = [(x - 4, y - 3), (x - 22, y - 1), (x - 31 - f * 0.4, y + 16), (x - 40 - f, y + 40), (x - 25 - f * 0.8, y + 46), (x - 14 - f * 0.5, y + 40), (x - 8, y + 18)]
    right = [(x + 4, y - 3), (x + 22, y - 1), (x + 29 - f * 0.1, y + 16), (x + 36 - f * 0.3, y + 38), (x + 23 - f * 0.2, y + 45), (x + 13, y + 39), (x + 8, y + 18)]
    rag = [(x + 4, y - 3), (x + 22, y - 1), (x + 27, y + 12), (x + 22, y + 13), (x + 24, y + 24), (x + 16, y + 17), (x + 10, y + 26), (x + 8, y + 12)]
    halves: dict[str, list[Part]] = {"cloak_left": [], "cloak_right": []}
    for side, shape, out in ((-1, left, halves["cloak_left"]), (1, right, halves["cloak_right"])):
        cloth = _velvet(shape, side)
        if torn and side > 0:
            # What is left of the same cloth, its folds where they were.
            out.append(clip(cloth, inside(rag, smooth=False)))
            continue
        out.append(cloth)
        fur = [shape[6], shape[5], shape[4], shape[3]]
        out.append(relit(limb(fur, [3.6, 4.4, 4.8, 4.4], material="Bone"), 0.34, 0.6))
        # Ermine's black tails, hung in a row.
        edge = curve(fur)
        for i in (4, 10, 16):
            out.append(limb([(edge[i][0], edge[i][1] - 1.5), (edge[i][0] - 0.6, edge[i][1] + 2.6)], [0.7, 1.5], colour=OUTLINE, seam=False))
    return halves


def _ruff(c: Point, flat: bool) -> list[Part]:
    """Starched linen in seven deep pleats, each lit on the side to the light; limp, it hangs."""
    parts: list[Part] = []
    for i in (0, 6, 1, 5, 2, 4, 3):
        k = (i - 3) / 3
        x, y = c[0] + k * 24, c[1] + k * k * (7 if flat else -3)
        lean = k * 3.0
        pleat = mass([(x - 4.6 - lean, y - 7.4), (x + 4.6 - lean, y - 7.4), (x + 6.4 + lean, y + 6.6), (x + lean, y + 9.6), (x - 6.4 + lean, y + 6.6)], rim=2, material="Bone")
        middle = lambda px, py, x=x, y=y, lean=lean: px - x - lean * (py - y) / 8.0  # noqa: E731
        parts.append(_planes(pleat, lambda px, py, m=middle: 2 if m(px, py) < -2.6 else 1 if m(px, py) < 2.6 else 0))
    return parts


def king(pose: str = "still") -> Staff:
    """The gold curl with a powdered face in it, a ruff and a short cloak, on a long white staff."""
    line, turn, fling = {
        "cast": ([(78, 201), (86, 168), (92, 134), (102, 104)], 0.2, 14.0),
        "admire": ([(96, 201), (98, 168), (94, 134), (90, 104)], -0.18, 0.0),
        "undone": ([(84, 201), (98, 168), (88, 134), (98, 106)], 0.2, 0.0),
    }.get(pose, ([(88, 201), (94, 168), (90, 134), (95, 104)], 0.04, 0.0))
    undone = pose == "undone"
    neck = line[-1]
    c = (neck[0], neck[1] - 48)
    held = lambda parts, k=0.87: turned(parts, neck, turn, None, k)  # noqa: E731
    pieces = {"shaft": _shaft(line, 1.0 if undone else 0.0)} | _cape(neck[0], neck[1] + 5, fling, undone)
    pieces |= {"curl": held(_curl(c, undone))} | {name: held(turned(piece, c, 0.0, None, 0.98)) for name, piece in _porcelain(c, pose).items()}
    pieces["ruff"] = held(_ruff((neck[0], neck[1] + 1), undone), 0.86)
    pieces = {name: [dressed(part) for part in piece] for name, piece in pieces.items()}
    up = lambda dy: spot((0, dy), turn, neck, 0.87)  # noqa: E731
    foot = (line[0][0], FLOOR)
    points = {"foot": foot, "ground": foot, "grip": along(line, 0.62)[0], "neck": neck, "tip": up(-92), "face": up(-48)}
    return Staff(pieces, points, {"shaft": (min(p[0] for p in line) - 8, neck[1], max(p[0] for p in line) + 8, FLOOR), "head": around(up(-48), 100, 96)})
