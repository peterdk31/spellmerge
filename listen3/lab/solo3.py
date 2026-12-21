from voice3 import *
import voice3 as v3, choir as h2, time
from concurrent.futures import ProcessPoolExecutor
CL=lines.Clock([(16,64)],.05,16)
CEL="mp < D3:1.5 E3:0.5 F3:1 A3:1 | > G3:3 F3:0.5 G3:0.5 mp | < F3:1.5 G3:0.5 A3:1 C4:1 | mf Bb3:1 > A3:3 p"
CH=["p < D3:4 | > C3:4 | < F3:4 | > D3:2 A2:2 p","p < A3:4 | > G3:4 | < A3:4 | > F3:2 E3:2 p","p < D4:4 | > C4:4 | < C4:4 | > Bb3:2 C#4:2 p","mp < D4:1.5 E4:0.5 F4:1 A4:1 | > G4:3 F4:0.5 G4:0.5 mp | < F4:1.5 G4:0.5 A4:1 C5:1 | mf Bb4:1 > A4:3 p"]
VW=lambda k:[("oo","oh","ah","oh","oh")[min(4,int(i*4/k))] for i in range(k)]
def nt(line,c=CL): return [x.moved(.35) for x in lines.timed(lines.voices(lines.parse(line,4,"x")[0])[0],c,110.)]
def vow(ns): return [("oo","oh","ah","oh")[min(3,int((x.start-.35)/3.7))] for x in ns]
SEC=17.
def old_choir(P,vowels,secs):
    """Round 2's method on any line, every setting of it untouched, in the light room it was played in."""
    import choir_old as o
    o.PARTS=[[(x.start,x.seconds,v,x.hz,x.level) for x,v in zip(ns,vs)] for ns,vs in zip(P,vowels)]; o.SECS=secs
    x=o.choir_b(); return x+space.wet(x,"chamber",.9)*db(-13)
if __name__=='__main__':
    W=sys.argv[1:] or ["cello","choir"]
    if "cello" in W:
        t0=time.time(); ns=nt(CEL); x=cello(ns,SEC); np.save("c3.npy",x); show("c3",x); y=cello_b(CEL,SEC,tempo=64); np.save("c3old.npy",y); show("c3old",y); print(time.time()-t0)
    if "choir" in W:
        t0=time.time(); P=[nt(l) for l in CH]
        with ProcessPoolExecutor(4) as p: x=choir(P,[vow(q) for q in P],SEC,7,"r3",p)
        np.save("h3.npy",x); show("h3",x); y=old_choir(P,[vow(q) for q in P],SEC); np.save("h3old.npy",y); show("h3old",y); print(time.time()-t0)
