import wind10 as w, build6 as b6, warnings, time; from build6 import *; from acoustic import render,recipe; from src8 import one
SRC=dict(render.SOURCES); room=dict(A={"kind":"open","seconds":1.6,"mix":-12},B={"kind":"open","seconds":1.2,"mix":-20}); NAME=dict(A="wind_gaps",B="wind_open")
def new(k,s,held,v=1,**o): return st(render.sound(recipe.validate(one({"source":NAME[k],**o},s,"held" if held else "sfx",room=room[k]),{}),v))
def m(x): return w.wind_measure(x)
for k in "AB":
    render.SOURCES["wind_gaps"]=lambda l,n,p,t,r:w.W[k](n,r); old=st(render.sound(recipe.validate(one({"source":"wind_gaps"},8.,"held",room=room[k]),{}),1)); render.SOURCES.update(SRC)
    print(k,"heard ",m(old)); print(k,"engine",m(new(k,8.,True))); print(k,"short ",m(new(k,1.7,False,last=.7,calm=.35)),flush=True)
warnings.simplefilter("error"); bad=0; c=0
for src in NAME.values():
  for rate in (.05,6):
    for last in (.1,12):
      for calm in (.1,1):
        for extra in ([{}] if src=="wind_open" else [{"pitch":p,"sing":q} for p in (30,240) for q in (0,1)]):
          for kind,s in (("sfx",.03),("sfx",1.),("held",2.)):
            c+=1; t=time.time()
            try: x=render.sound(recipe.validate(one({"source":src,"rate":rate,"last":last,"calm":calm,**extra},s,kind),{}),1); why="" if np.isfinite(x).all() and np.abs(x).max()>1e-4 and time.time()-t<8 else "silent, nan or slow"
            except Exception as e: why=repr(e)[:120]
            if why: bad+=1; print(src,rate,last,calm,extra,kind,s,why)
print("cases",c,"bad",bad); warnings.simplefilter("default")
if bad==0:
    O=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen11'); O.mkdir(exist_ok=True); b6.OUT=O
    T=[]
    for k,t in (("A","past posts and gaps"),("B","over open ground")): T+=[(f"WIND {k}, IN THE ENGINE   {t}",ends(lv(new(k,10.,True),-24),.15,.8)),("   ",gap(.5)),(f"WIND {k}, IN THE ENGINE   short, twice",np.concatenate([np.concatenate([lv(new(k,1.7,False,v,last=.7,calm=.35),-21),gap(.4)]) for v in (1,2)])),("   ",gap(.6))]
    b6.go(T,"wind_round11.mp4",-23.)
