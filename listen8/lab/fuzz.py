import sys,warnings; warnings.simplefilter("error"); sys.path.insert(0,'/tmp/claude-0/s/502369666628/scratchpad/src/tools')
import numpy as np,time,traceback
from acoustic import recipe,render
cases=[{"source":"gale","pitch":p,"rate":r,"last":l,"howl":h} for p in(60,4000) for r in(.05,6) for l in(.1,12) for h in(0,1)]
cases+=[{"source":"splash","size":z,"spray":s} for z in(.1,6) for s in(0,1)]
cases+=[{"source":"surge","pitch":p,"rate":r,"last":l,"spray":s} for p in(60,1200) for r in(.05,6) for l in(.1,12) for s in(0,1)]
cases+=[{"source":"hollow","pitch":p,"rate":r,"last":l,"sink":k,"cold":c} for p in(20,800) for r in(.05,8) for l in(.05,12) for k in(-24,24) for c in(0,1)]
cases+=[{"source":"throat","pitch":p,"size":z,"rough":g,"gape":a} for p in(15,1200) for z in(.3,6) for g in(0,1) for a in(0,1)]
cases+=[{"source":"crackle","rate":r,"deep":d} for r in(.5,200,[[0,200]]) for d in(.5,3)]+[{"source":"flame","rate":r} for r in(.2,3)]+[{"source":"crackle","rate":.5,"snaps":[[0,.05],[59,1]]}]
cases+=[{"source":"blown","pipe":p,"players":1,"line":f"{a} {n}:0.02{t} {n}:0.3"} for p in("trombone","horn","bassoon","clarinet","flute") for a in("ppp","ff") for n in("A0","B6") for t in("","s","m")]
cases+=[{"source":s,"players":1,"line":f"ff {n}:0.02s {n}:0.3","body":b} for s in("trembling","pluck") for n in("A0","E6") for b in("cello","bass","viola")]
bad=0
for c in cases:
  for kind,sec in (("sfx",.03),("sfx",1.),("held",2.)):
    if "line" in c and (sec<.1): continue
    d={"version":2,"kind":kind,"family":"held" if kind=="held" else "combat","seconds":sec,"layers":[c],"notes":"x"}
    t=time.time()
    try:
        x=render.sound(recipe.validate(d,{}),1); 
        why="nan" if not np.isfinite(x).all() else "silent" if np.abs(x).max()<1e-6 else "slow" if time.time()-t>8 else ""
    except Exception as e: why=type(e).__name__+" "+str(e)[:90]+" @"+traceback.extract_tb(e.__traceback__)[-1].filename.split("/")[-1]+":"+str(traceback.extract_tb(e.__traceback__)[-1].lineno)
    if why: bad+=1; print(kind,sec,c,why,flush=True)
print("cases",len(cases),"bad",bad)
