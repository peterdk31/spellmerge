"""Art for the hub-awakening prototype (throwaway, never in a PR): the rune field (ground + mask),
the Runekeeper and the great rune circle, at 2x detail (2 art px per world unit), docs/STYLE.md's
palette. Writes PNGs to proto/hub_awakening/."""
import math, random, sys
import numpy as np
from PIL import Image
REPO, OUT = sys.argv[1], sys.argv[2]
VARIANT = sys.argv[3] if len(sys.argv) > 3 else 'small'
def hexc(s): s = s.lstrip('#'); return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))
P = {k: hexc(v) for k, v in dict(outline='14121f', stone_s='2b2840', stone='4a4663', stone_l='7a7694',
     bone_s='a39fb8', bone='d4d0e0', bone_l='f4f1ea', wood_s='3d2a2e', wood='7a4a35', wood_l='b27a4a',
     fire='e0592f', fire_l='ffa23c', spark='f2c230', spark_l='fff3a6', arc='b4e82a', arc_l='eeffa6',
     ice='4fd6dc', ice_l='c4f6f2', void='a0309a', void_l='e08ad8', mana_l='6f86f0').items()}
W, H = 3200, 2176
floor = np.array(Image.open(f'{REPO}/art/grounds/hub/hub_ground_floor@2x.png').convert('RGBA'))
TURF = [(38, 54, 29), (47, 66, 35), (51, 72, 42), (91, 114, 51), (26, 38, 20), (47, 64, 34), (160, 173, 85)]
turf = np.zeros((H, W), bool)
for c in TURF:
    turf |= np.all(floor[:, :, :3] == c, axis=2) & (floor[:, :, 3] > 0)
rng = np.random.default_rng(7)
# ---- the ground: plain dark, a speck of grain
ground = np.zeros((H, W, 4), np.uint8)
ground[turf] = (17, 15, 28, 255)
g = rng.random((H, W))
ground[turf & (g < 0.006)] = (21, 19, 34, 255)
# ---- micro glyphs: 5x5 bitmaps (1 art px strokes)
GL = ["01110 10001 10001 10001 01110", "00100 00100 11111 00100 00100", "10001 01010 00100 01010 10001",
      "11111 00000 01110 00000 00100", "00100 01010 10001 00000 11111", "10100 10100 11111 00101 00101",
      "01000 01000 01110 01010 01010", "11100 00100 00111 00100 11100", "00100 01110 10101 00100 00100",
      "10001 11011 10101 10001 10001", "01110 00010 00100 01000 01110", "11000 01000 01111 00010 00011",
      "00000 01110 01010 01110 00000", "10101 00000 11111 00000 10101"]
GLY = [np.array([[c == '1' for c in row] for row in gl.split()]) for gl in GL]
mask = np.zeros((H, W, 4), np.uint8)
CX, CY = 800, 548
KX, KY = 800, 430   # the Runekeeper
CCX, CCY = 800, 560  # the great rune circle
def band_of(x, y):  # the coast's five colours by angle round the centre (world units)
    return int(((math.atan2(y - CY, x - CX) + math.pi) / (2 * math.pi)) * 5) % 5
count = 0
def put_rune(ax, ay, k=None, rot=None, flag=255):
    """ax, ay: art px of the glyph's corner."""
    global count
    k = rng.integers(len(GLY)) if k is None else k
    gm = GLY[k]
    r = rng.integers(4) if rot is None else rot
    gm = np.rot90(gm, r)
    if rng.random() < 0.5: gm = gm[:, ::-1]
    ax, ay = int(ax), int(ay)
    if ax < 2 or ay < 2 or ax > W - 8 or ay > H - 8: return
    if not turf[ay:ay + 5, ax:ax + 5].all(): return
    if mask[ay - 1:ay + 6, ax - 1:ax + 6, 3].any(): return
    fam = band_of(ax / 2, ay / 2); ph = rng.integers(1, 255)
    ys, xs = np.nonzero(gm)
    for y, x in zip(ys, xs):
        mask[ay + y, ax + x] = (flag, fam * 60, ph, 255)
        ground[ay + y, ax + x] = (27, 24, 42, 255)
    count += 1
# the compact island's places: the Runekeeper, the Armory, the dummies, the campfire, the altar, the circle
places = [(KX, KY, 26), (595, 525, 58), (1010, 560, 62), (640, 690, 32), (960, 690, 40), (CCX, CCY, 70)]
if VARIANT == 'subs':
    places += [(300, 215, 30), (1330, 290, 30), (1300, 905, 34), (290, 890, 28)]
# patterns: concentric rings of aligned runes round each place (denser, ordered)
for (px, py, r0) in places:
    for ring in range(4):
        rad = r0 + 10 + ring * 7
        n = int(2 * math.pi * rad / 5.5)
        k = rng.integers(len(GLY))
        for i in range(n):
            a = i / n * 2 * math.pi
            x, y = px + rad * math.cos(a), py + rad * math.sin(a) * 0.82
            put_rune(x * 2 - 2, y * 2 - 2, k=(k + i) % len(GLY) if ring % 2 else k, rot=0, flag=200)
# paths: denser along winding curves between places (the old ways)
def curve(pts, n=40):
    out = []
    for i in range(len(pts) - 1):
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append((pts[i][0] * (1 - t) + pts[i + 1][0] * t, pts[i][1] * (1 - t) + pts[i + 1][1] * t))
    return out
ways = [[(770, 440), (700, 470), (650, 500)], [(830, 440), (900, 470), (960, 520)], [(730, 600), (690, 640), (665, 670)],
        [(870, 600), (910, 640), (940, 665)], [(800, 640), (795, 700), (805, 770)], [(660, 540), (700, 556), (725, 560)],
        [(875, 560), (920, 560), (950, 560)]]
for w in ways:
    for (x, y) in curve(w, 60):
        for _ in range(2):
            put_rune((x + rng.normal(0, 6)) * 2, (y + rng.normal(0, 4)) * 2)
# the field: blue-ish noise over the whole island, density falling off toward the coast a little
cell = 13
for cy in range(0, H, cell):
    for cx in range(0, W, cell):
        if rng.random() < 0.6:
            put_rune(cx + rng.integers(0, cell - 5), cy + rng.integers(0, cell - 5))
print('runes', count)
Image.fromarray(ground).save(f'{OUT}/ground_dark.png')
# ---- the mote field option (the owner's idea, 2026-12-03): the ground all black, a hidden dense field
# of single-pixel motes on it (one in about 6 by 6 art px, jittered), each with its family and phase
black = np.zeros((H, W, 4), np.uint8)
black[turf] = (13, 11, 22, 255)
Image.fromarray(black).save(f'{OUT}/ground_black.png')
motes = np.zeros((H, W, 4), np.uint8)
mr = np.random.default_rng(31)
mc = 0
for cy in range(0, H, 6):
    for cx in range(0, W, 6):
        if mr.random() < 0.85:
            x, y = cx + mr.integers(0, 6), cy + mr.integers(0, 6)
            if y < H and x < W and turf[y, x]:
                motes[y, x] = (255, band_of(x / 2, y / 2) * 60, mr.integers(1, 255), 255)
                mc += 1
print('motes', mc)
Image.fromarray(motes).save(f'{OUT}/mote_mask.png')
# ---- the hybrid (the owner's pick, 2026-12-03): the motes, plus the places' rune rings (pattern runes)
hybrid = motes.copy()
pat = mask[:, :, 0] == 200
ys, xs = np.nonzero(pat)
for y, x in zip(ys, xs):
    hybrid[max(0, y - 1):y + 2, max(0, x - 1):x + 2] = 0
hybrid[pat] = mask[pat]
Image.fromarray(hybrid).save(f'{OUT}/hybrid_mask.png')
print('hybrid pattern px', int(pat.sum()))
Image.fromarray(mask).save(f'{OUT}/rune_mask.png')

# ---- the Runekeeper (2x): a bent old staff, carved runes, a rune disc on its crook
def canvas(w, h): return np.zeros((h, w, 4), np.uint8)
def rect(a, x0, y0, x1, y1, c):
    a[max(0, y0):y1, max(0, x0):x1] = c + (255,)
def keeper(lit):
    a = canvas(48, 112)
    gl = canvas(48, 112)  # emissive layer
    # shaft: leaning a little left as it rises, knots
    for i, y in enumerate(range(110, 40, -2)):
        x = 22 + int(round(2.5 * math.sin(i * 0.17))) - i // 12
        rect(a, x - 1, y - 2, x + 9, y, P['outline'])
        rect(a, x, y - 2, x + 8, y, P['wood'])
        rect(a, x, y - 2, x + 2, y, P['wood_l'])
        rect(a, x + 6, y - 2, x + 8, y, P['wood_s'])
        if i % 9 == 4:  # a knot
            rect(a, x + 2, y - 2, x + 4, y, P['wood_s'])
        if i % 5 == 2 and 6 < i < 32:  # carved runes down it
            rect(a, x + 2, y - 2, x + 4, y - 1, P['wood_s'])
            if lit: rect(gl, x + 2, y - 2, x + 4, y - 1, P['ice_l'])
            else: rect(gl, x + 2, y - 2, x + 4, y - 1, (0, 0, 0))
    # the crook: curling over to the right, a carved disc in it
    for (x, y) in [(17, 40), (15, 36), (14, 31), (15, 26), (18, 22), (22, 20), (27, 20), (31, 22), (33, 26), (33, 30)]:
        rect(a, x - 1, y - 1, x + 6, y + 5, P['outline'])
    for (x, y) in [(17, 40), (15, 36), (14, 31), (15, 26), (18, 22), (22, 20), (27, 20), (31, 22), (33, 26), (33, 30)]:
        rect(a, x, y, x + 5, y + 4, P['wood']); rect(a, x, y, x + 2, y + 1, P['wood_l'])
    # the rune disc hanging in the curl
    yy, xx = np.mgrid[0:112, 0:48]
    d = np.sqrt((xx - 25.5) ** 2 + (yy - 31.5) ** 2)
    a[(d <= 6.5)] = P['outline'] + (255,)
    a[(d <= 5.5)] = P['stone_s'] + (255,)
    a[(d <= 5.5) & (yy < 30)] = P['stone'] + (255,)
    rune = ["0010100", "0111110", "0010100", "0010100", "0101010"]
    for j, row in enumerate(rune):
        for i, ch in enumerate(row):
            if ch == '1':
                a[29 + j, 22 + i] = P['stone_l'] + (255,)
                gl[29 + j, 22 + i] = (P['arc_l'] if lit else P['arc']) + (255,)
    gl[gl[:, :, :3].sum(axis=2) == 0] = 0
    # eyes over the grip, heavy-lidded, grey brows
    for ex in (16, 28):
        rect(a, ex - 1, 45, ex + 6, 55, P['outline'])
        rect(a, ex, 47, ex + 5, 54, P['bone'])
        rect(a, ex, 48, ex + 5, 54, P['bone_l'])
        rect(a, ex, 46, ex + 5, 49, P['wood_s'])  # the heavy lid
        rect(a, ex + 2, 50, ex + 4, 53, P['outline'])  # pupil
        rect(a, ex - 1, 43, ex + 6, 45, P['bone_s'])  # brow
    # a band of tarnished brass
    rect(a, 21, 74, 30, 77, P['spark'] if False else (184, 128, 31))
    return a, gl
for lit in (False, True):
    a, gl = keeper(lit)
    Image.fromarray(a).save(f'{OUT}/keeper{"_lit" if lit else ""}.png')
    Image.fromarray(gl).save(f'{OUT}/keeper_glow{"_lit" if lit else ""}.png')
    # the eyes alone (drawn above the dark): bright when stirred, dim asleep
    eyes = np.zeros_like(a)
    for ex in (16, 28):
        eyes[45:55, ex - 1:ex + 6] = a[45:55, ex - 1:ex + 6]
    Image.fromarray(eyes).save(f'{OUT}/keeper_eyes.png')
    dim = eyes.copy(); dim[:, :, :3] = (dim[:, :, :3] * 0.45).astype(np.uint8)
    Image.fromarray(dim).save(f'{OUT}/keeper_eyes_dim.png')

# ---- the great rune circle (2x): 260 x 234, carved; awake glow layer; a column
BANDS = [P['fire_l'], P['spark_l'], P['arc_l'], P['ice_l'], P['void_l']]
BASE = [P['fire'], P['spark'], P['arc'], P['ice'], P['void']]
def circle(state, t=0.0):
    w, h = 268, 242
    a = canvas(w, h); gl = canvas(w, h)
    cx, cy = w / 2, h / 2
    yy, xx = np.mgrid[0:h, 0:w]
    q = np.sqrt((xx - cx) ** 2 + ((yy - cy) / 0.9) ** 2)
    ang = np.arctan2((yy - cy) / 0.9, xx - cx)
    carve = (30, 27, 46, 255); carve_l = (40, 36, 60, 255)
    # rims: two rings 2px wide (outer at 124, inner at 92), and a ring of ticks at 80
    for r0 in (124, 92):
        m = (q >= r0) & (q < r0 + 2)
        a[m] = carve_l
        if state != 'asleep':
            band = (((ang + math.pi) / (2 * math.pi)) * 5).astype(int) % 5
            for b in range(5):
                gl[m & (band == b)] = BASE[b] + (255,)
    ticks = (q >= 76) & (q < 82) & ((np.floor((ang + math.pi) / (2 * math.pi) * 72) % 2) == 0)
    a[ticks] = carve
    if state != 'asleep':
        gl[ticks] = P['bone'] + (255,)
    # glyphs round the band between the rims (24 of the micro glyphs, scaled x2)
    for k in range(24):
        aa = k / 24 * 2 * math.pi
        gx, gy = cx + 108 * math.cos(aa), cy + 108 * 0.9 * math.sin(aa)
        gm = np.kron(GLY[k % len(GLY)], np.ones((2, 2), bool))
        b = int(((aa + math.pi) / (2 * math.pi)) * 5) % 5
        ys, xs = np.nonzero(gm)
        for y, x in zip(ys, xs):
            X, Y = int(gx - 5 + x), int(gy - 5 + y)
            a[Y, X] = carve_l
            if state != 'asleep':
                gl[Y, X] = BANDS[b] + (255,)
    # the disc: carved rings asleep; light in turning bands awake
    disc = q < 70
    a[disc & ((np.floor(q) % 10) == 0)] = carve
    if state != 'asleep':
        bands = (np.floor(q / 7 + (ang + t) * 0.8 * 3 / math.pi)).astype(int) % 5
        cols = [P['bone_l'], P['spark_l'], P['bone_l'], P['ice_l'], P['bone']]
        for b in range(5):
            gl[disc & (bands == b)] = cols[b] + (255,)
        gl[q < 18] = P['bone_l'] + (255,)
        # an edge of base colours just inside the disc
        e = (q >= 64) & (q < 70)
        band = (((ang + math.pi) / (2 * math.pi)) * 5).astype(int) % 5
        for b in range(5):
            gl[e & (band == b)] = BASE[b] + (255,)
    return a, gl
for st in ('asleep', 'awake'):
    a, gl = circle(st, 0.6)
    Image.fromarray(a).save(f'{OUT}/circle_{st}.png')
    Image.fromarray(gl).save(f'{OUT}/circle_glow_{st}.png')
# the column of light (lit): banded, stepping narrower, no fade
col = canvas(120, 220)
for y in range(150):
    half = 40 - y // 6
    if half < 2: break
    for x in range(-half, half + 1):
        X = 60 + x
        if abs(x) < max(1, half // 5):
            c = P['bone_l']
        elif (x % 5 == 0):
            c = P['spark_l'] if (y // 10) % 2 == 0 else P['ice_l']
        else:
            continue
        if 0 <= X < 120 and ((y + x) % 3 != 0 or abs(x) < half // 3):
            col[219 - y, X] = c + (255,)
Image.fromarray(col).save(f'{OUT}/circle_column.png')


# ---- stand-ins the plan has but the game has not yet: the Armory's stands and the campfire (2x)
def stand(colour, colour_l):
    a = canvas(24, 64)
    rect(a, 3, 54, 21, 60, P['outline']); rect(a, 4, 55, 20, 59, P['stone']); rect(a, 4, 55, 20, 56, P['stone_l'])
    rect(a, 10, 6, 14, 55, P['outline']); rect(a, 11, 8, 13, 54, P['wood']); rect(a, 11, 8, 12, 54, P['wood_l'])
    rect(a, 7, 2, 17, 12, P['outline']); rect(a, 8, 3, 16, 11, colour); rect(a, 9, 4, 12, 7, colour_l)
    gl = canvas(24, 64); rect(gl, 9, 4, 15, 10, colour_l)
    return a, gl
for i, (c, cl) in enumerate([(P['fire'], P['fire_l']), (P['ice'], P['ice_l']), (P['arc'], P['arc_l']), (P['void'], P['void_l'])]):
    a, gl = stand(c, cl)
    Image.fromarray(a).save(f'{OUT}/stand_{i}.png'); Image.fromarray(gl).save(f'{OUT}/stand_glow_{i}.png')
fp = canvas(56, 40)
for (x, y) in [(4, 26), (12, 30), (22, 32), (32, 32), (42, 30), (48, 26), (40, 22), (26, 21), (12, 22)]:
    rect(fp, x - 1, y - 1, x + 7, y + 7, P['outline']); rect(fp, x, y, x + 6, y + 6, P['stone']); rect(fp, x, y, x + 6, y + 2, P['stone_l'])
rect(fp, 14, 26, 42, 30, P['wood_s']); rect(fp, 16, 24, 40, 27, P['wood'])
Image.fromarray(fp).save(f'{OUT}/campfire.png')
fl = canvas(56, 56)
for (y0, half, c) in [(46, 12, P['fire']), (38, 9, P['fire_l']), (30, 6, P['spark']), (22, 3, P['spark_l']), (16, 1, P['bone_l'])]:
    for y in range(y0 - 10, y0):
        hw = half - (y0 - y) // 4
        if hw > 0: rect(fl, 28 - hw, y, 28 + hw, y + 1, c)
Image.fromarray(fl).save(f'{OUT}/campfire_flame.png')

# ---- the void (2x, 3600 x 2600 to spare round the room): its depth in layers
VW, VH = 3600, 2600
vr = np.random.default_rng(21)
def save(a, name): Image.fromarray(a).save(f'{OUT}/{name}.png')
# far: tiny stars, most 1 px and dim, a few brighter crosses, in the void's cool colours
far = canvas(VW, VH)
for _ in range(2600):
    x, y = vr.integers(2, VW - 3), vr.integers(2, VH - 3)
    c = [(46, 40, 78), (58, 50, 98), (40, 52, 90), (70, 48, 92)][vr.integers(4)]
    far[y, x] = c + (255,)
for _ in range(90):
    x, y = vr.integers(3, VW - 4), vr.integers(3, VH - 4)
    c = [P['mana_l'], P['void_l'], P['ice_l'], P['bone']][vr.integers(4)]
    far[y, x] = c + (255,)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        far[y + dy, x + dx] = tuple(int(v * 0.45) for v in c) + (255,)
save(far, 'void_far')
# huge slow shapes: two colossal rune rings far behind, barely lighter than the void, and slabs of
# far debris (rock silhouettes with a thin rim of the coast's colours), smaller the farther
shapes = canvas(VW, VH)
yy, xx = np.mgrid[0:VH, 0:VW]
for (cx, cy, r, w, col) in [(700, 600, 520, 6, (30, 25, 54)), (2900, 2000, 700, 8, (27, 23, 50))]:
    q = np.sqrt((xx - cx) ** 2 + ((yy - cy) / 0.8) ** 2)
    ang = np.arctan2(yy - cy, xx - cx)
    ring = (q >= r) & (q < r + w) & ((np.floor((ang + math.pi) / (2 * math.pi) * 96) % 3) != 0)
    shapes[ring] = col + (255,)
    ring2 = (q >= r - 40) & (q < r - 36)
    shapes[ring2] = (18, 15, 33, 255)
    for k in range(48):
        aa = k / 48 * 2 * math.pi
        gx, gy = cx + (r - 20) * math.cos(aa), cy + (r - 20) * 0.8 * math.sin(aa)
        gm = np.kron(GLY[k % len(GLY)], np.ones((3, 3), bool))
        ys, xs = np.nonzero(gm)
        for y, x in zip(ys, xs):
            X, Y = int(gx + x), int(gy + y)
            if 0 <= X < VW and 0 <= Y < VH: shapes[Y, X] = col + (255,)
def rock(a, cx, cy, rx, ry, seed, rim):
    rr = np.random.default_rng(seed)
    n = 18; pts = []
    for i in range(n):
        t = i / n * 2 * math.pi
        k = 1 + rr.normal(0, 0.12)
        pts.append((cx + rx * k * math.cos(t), cy + ry * k * math.sin(t) * (0.6 if math.sin(t) < 0 else 1.4)))
    from PIL import ImageDraw
    im = Image.fromarray(a); d = ImageDraw.Draw(im)
    d.polygon(pts, fill=(30, 26, 48, 255))
    low = [(x, y + ry * 0.35) for (x, y) in pts if y > cy]
    if len(low) > 2: d.polygon([(cx - rx, cy)] + low + [(cx + rx, cy)], fill=(22, 19, 37, 255))
    top = [p for p in pts if p[1] <= cy]
    d.line(top, fill=rim + (255,), width=2 if rx > 30 else 1)
    d.polygon([(x, y + 2) for (x, y) in top] + [(cx + rx * 0.8, cy), (cx - rx * 0.8, cy)], fill=(40, 36, 62, 255))
    a[:] = np.array(im)
cols = [P['fire'], P['spark'], P['arc'], P['ice'], P['void']]
for i, (cx, cy, rx) in enumerate([(300, 1500, 70), (3300, 500, 90), (2500, 300, 36), (1100, 2350, 40), (3350, 1500, 28), (520, 320, 22), (2000, 2450, 26), (180, 2300, 50), (2350, 1250, 0)]):
    if rx: rock(shapes, cx, cy, rx, rx * 0.45, 40 + i, cols[i % 5])
save(shapes, 'void_shapes')
# near: drifting motes, bigger and sparse, in the coast's colours
near = canvas(VW, VH)
for _ in range(260):
    x, y = vr.integers(3, VW - 4), vr.integers(3, VH - 4)
    c = cols[vr.integers(5)]
    near[y, x] = c + (255,); near[y, x + 1] = c + (255,); near[y + 1, x] = c + (255,); near[y + 1, x + 1] = c + (255,)
save(near, 'void_near')
if VARIANT == 'subs':
    # bridges of light between the main island and the islets: a winding band of runes over the void
    br = canvas(3200, 2176)
    for (a0, a1) in [((520, 330), (430, 300)), ((1130, 400), (1210, 360)), ((1080, 760), (1150, 830)), ((520, 760), (410, 830))]:
        pass
    links = [[(500, 330), (440, 285), (380, 250)], [(1110, 400), (1180, 350), (1250, 320)], [(1080, 770), (1150, 820), (1215, 865)], [(520, 780), (430, 830), (360, 860)]]
    for w in links:
        pts = curve(w, 80)
        for j, (x, y) in enumerate(pts):
            for off in (-12, -6, 0, 6, 12):
                gx, gy = int(x * 2 + off), int(y * 2 + (off * 0.4))
                if j % 3 == 0 and 0 < gx < 3194 and 0 < gy < 2170:
                    gm = GLY[(j + off) % len(GLY)]
                    ys, xs = np.nonzero(gm)
                    for yv, xv in zip(ys, xs):
                        br[gy + yv, gx + xv] = (P['ice_l'] if off == 0 else P['void_l']) + (255,)
            gx, gy = int(x * 2), int(y * 2)
            br[gy - 16:gy + 20, gx - 16:gx + 20][(br[gy - 16:gy + 20, gx - 16:gx + 20, 3] == 0)] = (36, 32, 64, 255)
    save(br, 'bridges')
print('done', VARIANT)
