"""Concept: who lives in the cup. Each: eyes in the dark, peeking, out."""
import sys, math
sys.path.insert(0, "/home/user/spellmerge")
import numpy as np
from PIL import Image
from tools.castle_art.kit import *
from tools.castle_art import things
W, H, CX, CY = 300, 260, 100, 100      # the cup's sheet stands at (CX, CY)
MX, MY = CX + 30, CY + 77              # its mouth's middle
BONE = ramp("#a39fb8", "#d4d0e0", "#f4f1ea")
HONEY = ramp("#5c2c0e", "#9a5516", "#d58a22", "#f2bb48", "#ffe9a0")
SUGAR = ramp("#a08d86", "#cdbcae", "#ebdfcf", "#fbf4e6", "#ffffff")
CHAR = ramp("#100c10", "#1e171b", "#33282b", "#514244", "#7d6a66")
PALE = ramp("#5e4030", "#94694a", "#c99a6c", "#e6c391", "#f8e4bb")

def frame(a, b):
    """along a->b: helper to place things on a shaft"""
    d = np.array(b, float) - np.array(a, float); L = np.hypot(*d); u = d / L
    n = np.array([-u[1], u[0]])
    return lambda t, s=0: (a[0] + u[0] * t + n[0] * s, a[1] + u[1] * t + n[1] * s), L, math.atan2(u[1], u[0])

FACE = None
def eyes(sh, x, y, *a, **k):
    _eyes(sh, x, y, *a, **k)
    if FACE is not None: _eyes(FACE, x, y, *a, **{**k, 'brow': False})

def _eyes(sh, x, y, look=(1, 0), mood=0, r=(5.2, 6.6), gap=7, brow=True, lid=0.0, brows=WOOD[2]):
    for side in (-1, 1):
        ex = x + side * gap
        e = oval(sh.xx, sh.yy, ex, y, *r)
        sh.put(e < 1.2, INK); sh.put(e < 0, BONE[2]); sh.put((e < 0) & (e > -1.6) & (sh.yy > y + 2), BONE[1])
        sh.put(oval(sh.xx, sh.yy, ex + look[0] * 1.8, y + look[1] * 2.2, 2.4, 3.2) < 0, INK)
        sh.put((np.abs(sh.xx - ex - look[0] * 1.8 + 1) < .8) & (np.abs(sh.yy - y - look[1] * 2.2 + 1.4) < .8), BONE[2])
        if lid: sh.put((e < 0) & (sh.yy < y - r[1] + 2 * r[1] * lid), INK)
        if brow:
            c = capsule(sh.xx, sh.yy, ex - 5, y - r[1] - 5 - mood * side * -1.6, ex + 5, y - r[1] - 5 + mood * side * -1.6, 1.5, 1.5)
            sh.put(c < 1, INK); sh.put(c < 0, brows)

def dipper(sh, a, b, look, mood):
    at, L, turn = frame(a, b)
    solid(sh, capsule(sh.xx, sh.yy, *a, *b, 4, 4), WOOD * 1.1, 5)
    for k, (t, w) in enumerate(((-33, 9), (-25, 14), (-16, 17.5), (-7, 18.5), (2, 16), (10, 10))):
        solid(sh, block(sh, *at(L + t + 8), 7.4, 2 * w, turn, 3)[0], WOOD * 1.45, 4)
    # honey over its crown, a drip
    hon = union([capsule(sh.xx, sh.yy, *at(L + 15, -5), *at(L + 13, 7), 6, 5), capsule(sh.xx, sh.yy, *at(L + 11, -9), *at(L - 6, -13), 3.5, 3)], 3)
    solid(sh, hon, HONEY, 6)
    x, y = at(L - 7)
    # what stuck: a button, a coin, a paper corner
    p = at(L - 36, -2); solid(sh, np.hypot(sh.xx - p[0], sh.yy - p[1]) - 6.5, RED, 5)
    for q in (-1.8, 1.8): sh.put(np.hypot(sh.xx - p[0] - q, sh.yy - p[1]) < 1.1, INK)
    p = at(L - 14, 20); solid(sh, np.hypot(sh.xx - p[0], sh.yy - p[1]) - 6, BRASS, 5)
    p = at(L - 48, 6); solid(sh, block(sh, *p, 13, 10, turn + .5, 1)[0], PAPER, 4)
    eyes(sh, x, y, look, mood, brows=HONEY[1])

def stirrer(sh, a, b, look, mood):
    at, L, turn = frame(a, b)
    shaft = capsule(sh.xx, sh.yy, *a, *b, 3.6, 3.2)
    solid(sh, shaft, SILVER, 4)
    along = (sh.xx - a[0]) * math.cos(turn) + (sh.yy - a[1]) * math.sin(turn)
    sh.times((shaft < 0) & (along < L * .52), (0.78, 0.52, 0.34))        # tea up to where he held it
    lump = block(sh, *at(L + 2), 29, 31, turn + .1, 3)[0]
    solid(sh, lump, SUGAR, 7)
    g = noise(sh.high, sh.wide, 2.2, 7)
    sh.put((lump < -2) & (g > .69), SUGAR[1])
    corner = at(L + 16, 12); sh.clear(np.hypot(sh.xx - corner[0], sh.yy - corner[1]) < 6)
    # the tea bag's string for a scarf, its label
    p = at(L - 19); solid(sh, block(sh, *p, 5, 13, turn, 2)[0], PAPER, 3)
    q = at(L - 36, 15); s = capsule(sh.xx, sh.yy, *at(L - 19, 5), *q, .8, .8); sh.put(s < 0, PAPER[2])
    tag = block(sh, q[0], q[1] + 7, 15, 16, .15, 1)[0]; solid(sh, tag, RED, 3)
    sh.put(np.abs(np.hypot(sh.xx - q[0], sh.yy - q[1] - 8) - 3) < 1, BRASS[4])
    x, y = at(L + 1); eyes(sh, x, y, look, mood)

def match(sh, a, b, look, mood):
    at, L, turn = frame(a, b)
    body = block(sh, *at(L * .5), L, 8, turn, 1)[0]
    solid(sh, body, PALE, 3)
    along = (sh.xx - a[0]) * math.cos(turn) + (sh.yy - a[1]) * math.sin(turn)
    burnt = along + 5 * noise(sh.high, sh.wide, 5, 4) > L * .72
    solid(sh, np.where(burnt, body, 9), CHAR, 3, lined=False)
    # its head, burnt and curled over
    c, d = at(L + 2), at(L + 17, 6); e = at(L + 21, 17)
    solid(sh, union([capsule(sh.xx, sh.yy, *c, *d, 12, 9), capsule(sh.xx, sh.yy, *d, *e, 7, 3)], 3), CHAR, 8, (-.1, .25, .6, .92))
    for (t, s, r) in ((L + 12, 7, 2.4), (L + 20, 15, 1.6), (L - 8, -2, 1.5)):
        p = at(t, s); m = np.hypot(sh.xx - p[0], sh.yy - p[1]); sh.put(m < r, hx("#e0592f")); sh.put(m < r - 1.2, hx("#ffa23c"))
    # smoke, a thread of it
    for i in range(16):
        p = (e[0] + 4 * math.sin(i * .7) - 1, e[1] - 6 - i * 2.4); sh.put(np.hypot(sh.xx - p[0], sh.yy - p[1]) < (1.6 if i < 9 else 1), SILVER[2 if i % 5 else 1])
    x, y = at(L - 1); eyes(sh, x, y, look, mood, brows=PALE[2])

WHO = {"dipper": dipper, "stirrer": stirrer, "match": match}

def pose(who, step):
    cup = Sheet(W, H); cup.paste(things.cup(), CX, CY)
    mouth = oval(cup.xx, cup.yy, MX, MY, 22, 57) + 6
    him = Sheet(W, H)
    if step == 0:
        eyes(cup, MX + 3, MY - 2, (-.6, .4), 0, brow=False); return cup
    a = (MX + 8, MY + 30) if step == 2 else (MX + 10, MY + 46)
    b = (MX - 30, MY - 62) if step == 2 else (MX - 3, MY - 6)
    WHO[who](him, a, b, (-.7, .6) if step == 2 else (-1, 0), 1 if step == 1 else -.4)
    inside = him.drawn() & (mouth < 0)
    if step == 1: him.clear(mouth > 5)                                  # still in: the rim is before it
    him.clear((mouth > 0) & (him.xx > MX - 6) & (him.yy > MY - 30))     # the rim's near side hides its foot
    deep = np.clip((him.yy - (MY + 4)) / 34, 0, 1) if step == 2 else np.clip((him.yy - (MY + 12)) / 30, 0, 1)
    him.pixels[inside, :3] = him.pixels[inside, :3] * (1 - .75 * deep[inside, None])
    him.clear((mouth < 0) & (deep >= 1))
    cup.paste(him, 0, 0); return cup

if __name__ == "__main__":
    rows = []
    for who in WHO:
        row = []
        for s in range(3):
            FACE = Sheet(W, H)
            im = Image.fromarray(pose(who, s).rgba(), "RGBA"); im.save(f"{who}_{s}.png"); Image.fromarray(FACE.rgba(), "RGBA").save(f"{who}_{s}_eyes.png"); row.append(im)
        rows.append(row)
    out = Image.new("RGBA", (W * 3, H * 3), (52, 38, 42, 255))
    for j, row in enumerate(rows):
        for i, im in enumerate(row): out.alpha_composite(im, (i * W, j * H))
    out = out.resize((out.width * 2, out.height * 2), 0); out.save("poses.png")
