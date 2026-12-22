import sys, math
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr
from sprite_rules import rod, ball, box, poly, ring, moved, Part, PALETTE, OUTLINE
R = sr.ROOT
ST = dict(material="Stone", raised=True)
G = PALETTE["Ice"][2]; GB = PALETTE["Ice"][1]
def save(path, parts, w, h, outline=True):
    c = sr.draw(parts, w, h, outline) if isinstance(parts, list) else parts
    p = R / path; p.parent.mkdir(parents=True, exist_ok=True); p.write_bytes(c.png()); print(path)
def line(pts, col=OUTLINE, r=0.32):
    return [rod(a, b, r, colour=col, seam=False) for a, b in zip(pts, pts[1:])]
def swirl(cx, cy, s=1.0, col=None):
    col = col or PALETTE["Stone"][0]
    pts = [(cx + s*(0.6+t*0.42)*math.cos(t*0.75), cy + s*(0.6+t*0.42)*math.sin(t*0.75)) for t in range(0, 11)]
    return line(pts, col, 0.4) + line([(cx + s*4.4, cy + s*4.0), (cx + s*4.4, cy + s*10)], col, 0.4)
# --- tombstones 32x40, foot at y 38
def mound(): return [ball((16, 36.6), 13.5, 2.9, material="Wood", surface="pores", seed=5)]
def tomb(kind, crack=0):
    cr = []
    if crack: cr = [(20.5, 5.5), (18.6, 10), (21, 14.5), (17.6, 19.5), (19.6, 24.5), (17.6, 31)]
    out = mound()
    if kind == 0:   # round top
        out += [box(5.4, 30.6, 26.6, 36.4, corner=0.8, bevel=0.9, surface="worn", seed=2, **ST)]
        out += [Part(lambda x, y, a=ball((16, 13), 9.2, 10.2, lean=0.25), b=box(6.8, 2, 25.2, 32, bevel=1.1): b.test(x, y) if y >= 13 else a.test(x, y), surface="worn", seed=3, **ST)]
        out += swirl(15.2, 13.2)
        out += line([(10, 27), (22, 27)], PALETTE["Stone"][0], .35) + line([(12, 29), (20, 29)], PALETTE["Stone"][0], .35)
    elif kind == 1: # slab with cut corners
        out += [box(6.4, 31, 25.6, 36.2, corner=0.8, bevel=0.9, surface="worn", seed=4, **ST)]
        out += [poly([(10.5, 5), (21.5, 5), (25, 9), (24.6, 32.4), (7.4, 32.4), (7, 9)], bevel=1.1, surface="worn", seed=6, **ST)]
        out += line([(11, 13), (21, 13)], PALETTE["Stone"][0], .4) + line([(11, 16.4), (21, 16.4)], PALETTE["Stone"][0], .4) + line([(13, 19.8), (19, 19.8)], PALETTE["Stone"][0], .4)
    else:           # a carved staff as the stone
        out += [box(7, 28, 25, 36.4, corner=0.8, bevel=1.0, surface="worn", seed=7, **ST), rod((16, 14), (16, 30), 3.4, 4.2, surface="worn", seed=8, **ST), ring((16, 9.4), 7.2, 3.0, surface="worn", seed=9, **ST)]
    if crack >= 1: out += line(cr, OUTLINE, 0.42) + line([(19.4, 24.5), (24, 27.4)], OUTLINE, 0.36)
    if crack >= 2:
        if kind != 2: out += line([(18, 19.6), (11, 22), (8, 20)], OUTLINE, .4)
        gone = poly([(0, 0), (14.4, 0), (12.6, 7), (10.6, 9), (9.6, 13), (4, 15)])
        for q in out: q.test = (lambda x, y, t=q.test: None if gone.test(x, y) else t(x, y))
    return out
def cut(c):
    for y, row in enumerate(c.pixels):
        for x, v in enumerate(row):
            if v == "CUT": row[x] = None
    return c
def rubble():
    def ch(cx, cy, w, h, t, s): return moved(box(-w/2, -h/2, w/2, h/2, corner=.7, bevel=.8, surface="worn", seed=s, **ST), cx, cy, 1, t)
    return mound() + [ch(9, 34, 9, 6, -.3, 1), ch(21, 34.6, 10, 5, .15, 2), ch(15, 31.4, 8, 6, .5, 3), ch(26.4, 36, 3.4, 2.6, .2, 4), ch(5, 37, 3, 2, 0, 5)]
# --- broken staffs
def dirt(cx, y, w=6): return [ball((cx, y), w, 1.9, material="Wood", surface="pores", seed=9)]
def splinters(x, y, w=2.0):  # a snapped end pointing up
    return [poly([(x-w, y+2.4), (x-w*.9, y-2.6), (x-w*.3, y-.2), (x+.3, y-3.6), (x+w*.7, y-.4), (x+w, y-1.8), (x+w, y+2.4)], material="Wood", bevel=.4)]
def stuck(kind, lit=None):
    """24x48, foot at 45"""
    gem = dict(material=lit, glint=True) if lit else dict(material="Stone", surface="speckle")
    out = [rod((13.6, 18), (12, 45), 1.9, 2.1, material="Wood", surface="grain", seed=20+kind, cracks=[[(12.6, 28), (13.4, 31), (12.4, 34)]])]
    if kind == 0:   # a crook with a lost tip
        pts = [(13.6, 19), (13.2, 12), (15, 7), (19, 5.4), (21.6, 8)]
        out += [rod(a, b, 1.9, material="Wood", surface="grain", seed=30) for a, b in zip(pts, pts[1:])] + [ball((17.6, 11), 2.6, 2.6, **gem)]
    elif kind == 1: # a forked head, one prong gone
        out += [rod((13.6, 18), (8, 7), 1.8, 1.1, material="Wood", surface="grain", seed=31), rod((13.6, 18), (17.6, 13), 1.8, 1.5, material="Wood", surface="grain", seed=32), ball((13.2, 11.6), 2.8, 2.8, **gem)]
    else:           # a ring, chipped
        out += [Part(lambda x, y, r=ring((13.6, 11), 7, 4.2): None if (x > 17 and y < 9) else r.test(x, y), material="Bone", surface="pores", seed=3), ball((13.6, 11), 2.5, 2.5, **gem)]
    out += [box(10.6, 20.4, 16.2, 23, corner=.6, material="Bone", surface="wrap")]
    return out + dirt(12, 45.4, 7)
def shaft_stub():  # only a snapped shaft standing, 16x32
    return [rod((9.4, 10), (7.6, 28), 1.8, 2.0, material="Wood", surface="grain", seed=41)] + splinters(9.6, 9) + dirt(7.6, 29, 5.6)
def lying(kind):  # 56x24
    p = [rod((6, 15), (30, 12.6), 1.9, 1.9, material="Wood", surface="grain", seed=50+kind), moved(splinters(0, 0)[0], 31, 12.5, 1, math.pi/2-.1), rod((37, 15.6), (50, 17.4), 1.9, 1.4, material="Wood", surface="grain", seed=53), moved(splinters(0, 0)[0], 36, 15.5, 1, -math.pi/2+.1)]
    if kind == 0: p += [ring((6, 14.4), 5.2, 2.8, material="Bone", surface="pores")]
    else: p += [poly([(1.4, 9), (8, 9.4), (10, 15), (7, 20), (2, 19)], material="Stone", surface="speckle", bevel=.8), ball((5.6, 14.4), 2, 2, material="Stone")]
    return p + [box(18, 11.6, 22, 16, corner=.5, material="Bone", surface="wrap")]
def grave():  # open grave 64x40
    W = PALETTE["Wood"]
    return [ball((32, 20), 29, 17, lean=.3, material="Wood", surface="pores", seed=61), box(13, 9, 51, 31, corner=2.4, bevel=1.2, material="Wood", surface="board"), box(15, 10.4, 49, 30, corner=1.8, colour=OUTLINE), box(15, 10.4, 49, 15, corner=1.4, colour=W[0], seam=False),
      ball((56, 13), 6.5, 7, lean=.7, material="Wood", surface="pores", seed=62), ball((56.6, 25), 5.4, 6, lean=.7, material="Wood", surface="pores", seed=63)]
def fence(broken=False):  # 32x28 railing
    out = [rod((0, 13), (32, 13), .8, **ST), rod((0, 23), (32, 23), .8, **ST)]
    for i, x in enumerate((3, 9.5, 16, 22.5, 29)):
        top = 5.4 if not (broken and i in (2, 3)) else (15 if i == 2 else 11)
        out += [rod((x, top), (x, 26.6), .95, **ST)] + ([poly([(x-1.7, top+.6), (x, top-3.6), (x+1.7, top+.6)], bevel=.4, **ST)] if top < 9 else [])
    return out
def tree():  # 72x88 dead tree
    W = dict(material="Wood", surface="grain", seam=False)
    def limb(pts, r0, r1, s):
        n = len(pts)-1
        return [rod(a, b, r0+(r1-r0)*i/n, r0+(r1-r0)*(i+1)/n, seed=s, **W) for i, (a, b) in enumerate(zip(pts, pts[1:]))]
    return limb([(36, 40), (22, 28), (14, 26), (6, 16)], 3, .7, 1)+limb([(22, 28), (20, 14), (13, 5)], 1.8, .6, 2)+limb([(37, 38), (48, 26), (58, 24), (66, 12)], 3, .7, 3)+limb([(48, 26), (47, 12), (54, 4)], 1.8, .6, 4)+limb([(37, 40), (35, 24), (39, 8)], 2.4, .7, 5)+limb([(34, 82), (38, 62), (34, 48), (37, 38)], 6.4, 3.8, 6)+limb([(33, 80), (23, 85)], 3, 1.2, 7)+limb([(37, 80), (48, 85)], 3, 1.2, 8)
def lantern():  # 16x40 grave lamp on a post
    return [rod((8, 14), (8, 37), 1.3, 1.6, **ST), box(4, 35.6, 12, 38.6, corner=.6, **ST), box(3.6, 4.6, 12.4, 14.6, corner=1, **ST), box(5.2, 6.2, 10.8, 13.2, colour=G, seam=False), box(6.6, 8, 9.4, 12.6, colour=PALETTE["Bone"][2], seam=False), poly([(2.6, 5), (8, .9), (13.4, 5)], bevel=.5, **ST)]
# --- the boss, three looks, 80x120, middle 40
B = dict(material="Bone", surface="pores")
def broke(x, y0, y1, r, s, lean=0.0, up=True, down=True):
    a, b = (x-lean, y0), (x+lean, y1)
    out = [rod(a, b, r, material="Bone", surface="grain", seed=s)]
    if up: out += [poly([(a[0]-r, y0+2), (a[0]-r*.8, y0-3.4), (a[0]-.2*r, y0-.6), (a[0]+.25*r, y0-4.6), (a[0]+.6*r, y0-1), (a[0]+r, y0-2.6), (a[0]+r, y0+2)], bevel=.5, seam=False, **B)]
    if down: out += [poly([(b[0]-r, y1-2), (b[0]-r*.7, y1+3), (b[0]-.1*r, y1+.6), (b[0]+.4*r, y1+4.4), (b[0]+r, y1+.4), (b[0]+r, y1-2)], bevel=.5, seam=False, **B)]
    return out
def eyes(cx, cy, d, rx, ry, slant=0.0, col=None):
    out = []
    for m in (-1, 1):
        out += [ball((cx+m*d, cy), rx, ry, colour=col or GB, seam=False), ball((cx+m*d, cy+.3), rx*.62, ry*.62, colour=G, seam=False)]
        if slant: out += [poly([(cx+m*(d-rx-1), cy-ry-1), (cx+m*(d+rx+1), cy-ry-1), (cx+m*(d+rx+1), cy-ry+.2), (cx+m*(d-rx-1), cy-ry+slant)], colour=OUTLINE, seam=False)]
    return out
def rag(pts, s, mat="Stone"):
    return [poly(pts, bevel=.8, material=mat, raised=mat == "Stone", surface="streak" if mat != "Stone" else "worn", seed=s)]
def folds(lines): return sum((line(l, PALETTE["Stone"][0], .5) for l in lines), [])
def veil():
    out = broke(40, 98, 110, 2.4, 71, 0, True, False) + [poly([(37.6, 109), (42.4, 109), (40, 116)], bevel=.5, **B)] + broke(40.6, 80, 90, 2.7, 72, -1.2)
    # crown: a crescent of bone standing out of the veil
    L = [(40, 24), (30, 21), (24, 15), (23, 8), (28, 2)]
    for m in (1, -1):
        pts = [(40+m*(x-40), y) for x, y in L]
        out += [rod(a, b, 3.4-.6*i, 3.4-.6*(i+1), seed=73, seam=False, **B) for i, (a, b) in enumerate(zip(pts, pts[1:]))]
    out += [ball((40, 9), 3.6, 3.6, material="Ice", glint=True)]
    out += rag([(40, 14), (30, 18), (23, 30), (18, 50), (13, 68), (10, 82), (16, 76), (19, 90), (24, 78), (29, 94), (34, 80), (40, 92), (46, 80), (51, 95), (56, 78), (61, 89), (64, 76), (70, 81), (67, 68), (62, 50), (57, 30), (50, 18)], 74)
    out += folds([[(25, 42), (21, 60), (18, 78)], [(31, 56), (28, 72), (28, 84)], [(49, 56), (52, 72), (51, 84)], [(55, 42), (59, 60), (62, 74)], [(40, 60), (40, 82)]])
    out += [ball((40, 37), 11.6, 14.6, material="Bone", lean=.9), ball((40, 38), 9.8, 12.8, colour=OUTLINE, seam=False)] + eyes(40, 37, 4.2, 2.3, 3.2, 2.0)
    return out
def crook():
    out = broke(34, 100, 110, 2.4, 81, 0, True, False) + [poly([(31.6, 109), (36.4, 109), (34, 116)], bevel=.5, **B)] + broke(34.6, 76, 91, 2.8, 82, 1) + broke(34, 32, 67, 3.1, 83, 0, False)
    pts = [(34, 33), (33, 20), (37, 10), (46, 5), (56, 7), (62, 15), (61, 21)]
    out += [rod(a, b, 3.5-.25*i, 3.5-.25*(i+1), seed=84, seam=False, **B) for i, (a, b) in enumerate(zip(pts, pts[1:]))]
    out += rag([(31, 40), (38, 40), (37, 47), (28, 58), (24, 74), (21, 66), (15, 76), (16, 62), (8, 66), (20, 50)], 85) + rag([(37, 42), (39, 46), (46, 60), (44, 72), (40, 62), (36, 66), (34, 50)], 86) + [box(29.6, 38.6, 38.6, 43, corner=.8, material="Bone", surface="wrap")]
    out += [ring((61, 23.6), 2.6, 1.4, material="Stone", raised=True), poly([(50, 31), (61, 25), (72, 31)], bevel=.9, **ST), box(51, 30.6, 71, 52, corner=1.6, bevel=1, **ST), box(53.4, 33, 68.6, 49.6, colour=PALETTE["Ice"][0], seam=False), ball((61, 42), 6.8, 7.4, colour=GB, seam=False)]
    out += eyes(61, 41.6, 3.2, 1.7, 2.6, 1.6, OUTLINE) + [box(50, 51.4, 72, 54.6, corner=.8, **ST), poly([(58, 54), (64, 54), (61, 59)], bevel=.5, **ST)]
    return out
def spade():
    out = [rod((30, 112), (50, 112), 2.4, seed=91, **B)] + broke(40, 96, 111, 2.5, 92, 0, True, False) + broke(40.8, 72, 88, 2.9, 93, -1) + broke(40, 46, 63, 3.3, 94, 0, False)
    out += rag([(36, 50), (30, 56), (20, 58), (12, 68), (15, 72), (8, 84), (20, 76), (24, 82), (32, 66), (38, 58)], 95, "Bone") + rag([(44, 50), (50, 58), (62, 60), (70, 72), (64, 72), (68, 84), (58, 76), (52, 80), (46, 64), (42, 58)], 96, "Bone")
    out += [poly([(40, 1.4), (47, 6), (53, 14), (57, 25), (59, 38), (63, 38), (63, 42), (47, 43), (45, 47), (35, 47), (33, 43), (17, 42), (17, 38), (21, 38), (23, 25), (27, 14), (33, 6)], bevel=1.7, surface="worn", seed=97, **ST)]
    out += line([(40, 5), (40, 14)], PALETTE["Stone"][0], .6) + line([(50, 9.6), (47, 13), (50, 17), (48, 20)], OUTLINE, .5)
    out += [poly([(28, 12.4), (34, 5.2), (36.4, 7.6), (33, 11), (30, 16)], material="Wood", surface="pores", bevel=.4, seam=False)]
    out += [ball((32, 28), 5.6, 5, colour=OUTLINE, seam=False), ball((48, 28), 5.6, 5, colour=OUTLINE, seam=False)] + eyes(40, 28.4, 8, 2.6, 2.6, 1.8) + line([(33, 38), (36, 36.6), (40, 38), (44, 36.6), (47, 38)], OUTLINE, .7)
    out += [box(33.6, 44, 46.4, 51, corner=1, material="Bone", surface="wrap")]
    return out
if __name__ == "__main__":
    P = "content/props/tombstone"
    for k in range(3):
        for c in range(3): save(f"{P}_{k}/stone{c}@2x.png", cut(sr.draw(tomb(k, c), 32, 40)), 32, 40)
        save(f"{P}_{k}/rubble@2x.png", rubble(), 32, 40)
        save(f"art/mock/stuck{k}@2x.png", stuck(k), 24, 48)
    for k, m in enumerate(("Fire", "Ice", "Arc")): save(f"art/mock/fallen{k}@2x.png", stuck(k, m), 24, 48)
    save("art/mock/stub@2x.png", shaft_stub(), 16, 32)
    for k in range(2): save(f"art/mock/lying{k}@2x.png", lying(k), 56, 24)
    save("art/mock/grave@2x.png", grave(), 64, 40); save("art/mock/fence0@2x.png", fence(), 32, 28); save("art/mock/fence1@2x.png", fence(True), 32, 28)
    save("art/mock/tree@2x.png", tree(), 72, 88); save("art/mock/lantern@2x.png", lantern(), 16, 40)
    for n, f in (("veil", veil), ("crook", crook), ("spade", spade)): save(f"art/mock/boss_{n}@2x.png", f(), 80, 120)
