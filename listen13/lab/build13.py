"""Listening round 13: the elements and reactions, before and after, at the game's levels (a hint 6 dB down over the Bolt's cast, an element's hit 3 dB down over the Bolt's hit)."""
import build6 as b6; from build6 import *
O=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen13'); O.mkdir(exist_ok=True); b6.OUT=O
A=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/old'); B=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/batchc')
def get(root,i):
    d=next(p for p in root.rglob(f'{i}.sound.json')).parent; return [analyse.read(p) for p in sorted(d.rglob('*.ogg'))]
mono=lambda x:x if x.ndim==1 else x.mean(1)
def lay(parts,s):
    y=np.zeros(N(s))
    for at,x,g in parts: x=mono(x)*db(g); a=N(at); m=min(len(x),len(y)-a); y[a:a+m]+=x[:m]
    return st(y)
bc,bh=get(B,"bolt_cast"),get(B,"bolt_hit")
def bolt(root,e,hit): # two bolts of the element: cast, then its hit
    h=get(root,e+"_hint"); q=get(B,e+"_hit") if hit else None
    return lay([z for k in (0,1) for z in [(k*1.0,bc[k],0),(k*1.0,h[k],-6),(k*1.0+.4,bh[k],0)]+([(k*1.0+.4,q[k],-3)] if hit else [])],2.1)
def hum(root,e): return ends(st(mono(get(root,e+"_hum")[0])[:N(4)]),.05,.4)
T=[]
for e,n in dict(frost="FROST",lightning="LIGHTNING",storm="STORM",void="VOID",water="WATER").items():
    T+=[(f"{n} BOLT   before",bolt(A,e,False)),(f"{n} BOLT   new, heard in the hit",bolt(B,e,True)),(f"{n} ON A BODY   before (beams only)",hum(A,e)),(f"{n} ON A BODY   new",hum(B,e)),("   ",gap(.4))]
two=lambda root,i:lay([(0,get(root,i)[0],0),(.8,get(root,i)[1],0)],1.7)
T+=[("MEND CAST   before",lay([(0,get(A,"mend_hint")[0],0),(.8,get(A,"mend_hint")[1],0)],1.7)),("MEND CAST   new",two(B,"mend_hint")),("MEND BEAM   new",hum(B,"mend"))]
for i,n in dict(daze="DAZED",fizzle="FIZZLE").items(): T+=[(f"{n}   before",two(A,i)),(f"{n}   new",two(B,i))]
R_=dict(thaw="fire, frost",shatter="frost, storm",rift="storm, void",drown="water, void",rime="water, frost",stillness="frost, void",kindle="fire, void",overload="fire, lightning",squall="water, storm",superconduct="frost, lightning",discharge="lightning",flare="fire, storm",current="water, lightning",douse="fire, water")
for i,n in R_.items(): T+=[(f"{i.upper()} ({n})   before",two(A,"reaction_"+i)),(f"{i.upper()} ({n})   new",two(B,"reaction_"+i)),("   ",gap(.25))]
b6.go(T,"elements_round13.mp4",-22.)
