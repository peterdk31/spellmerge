import sys,json,math,pathlib,time; T='/tmp/claude-0/s/502369666628/scratchpad/src/tools'; sys.path.insert(0,T)
import numpy as np
from acoustic import recipe,render,analyse,score,meter
def one(layers,s,kind="sfx",**k): return {"version":2,"kind":kind,"family":"held" if kind=="held" else "combat","seconds":s,"variants":1,"layers":layers if isinstance(layers,list) else [layers],"notes":"x",**k}
D={
"gust":one({"source":"gale","pitch":420,"rate":.3,"last":.9},1.6),"gale":one({"source":"gale","pitch":360,"rate":.55,"last":1.5,"howl":.5},9,"held"),
"splash":one({"source":"splash"},1.1),"pebble":one({"source":"splash","size":.2,"spray":.3},.6),"big":one({"source":"splash","size":4,"spray":.9},2.),
"surge":one({"source":"surge","rate":.6,"last":1.2},9,"held"),
"void":one({"source":"hollow","pitch":62,"last":.7,"rate":.3},1.2),"voidheld":one({"source":"hollow","pitch":55,"last":1.3,"rate":.45},9,"held"),
"growl":one({"source":"throat","pitch":{"from":58,"to":44},"size":2.2,"rough":.8,"gape":.15},1.3),"roar":one({"source":"throat","pitch":{"from":70,"to":120,"curve":"arch"},"size":2,"rough":.7,"gape":1},1.7),
"groan":one({"source":"throat","pitch":{"from":95,"to":60},"size":1.4,"rough":.3,"gape":.4},1.5),"yelp":one({"source":"throat","pitch":{"from":420,"to":260},"size":.6,"rough":.4,"gape":.9},.35)}
def play(src,line,s=8,**k): return one({"source":src,"line":line,**k},s,room={"kind":"hall","seconds":1.8,"mix":-9})
TUNE="p D3:0.8 F3:0.4 G3:0.4 < A3:1.2 G3:0.4 F3:0.8 | f D3:0.4a F3:0.4a A3:1.6 > G3:1.2 p"
D|={"trombones":play("blown",TUNE),"horns":play("blown",TUNE,pipe="horn",players=4),"bassoon":play("blown",TUNE,pipe="bassoon",players=1),"clarinet":play("blown",TUNE,pipe="clarinet",players=1),"flute":play("blown",TUNE.replace("3:","4:"),pipe="flute",players=1),
"trembling":play("trembling","pp < D3:2 F3:2 f > E3:2 pp",7.5),"pluck":play("pluck","mf D2:0.4 A2:0.4 D3:0.4 F3:0.4 E3:0.4 C3:0.4 A2:0.8 f D3+A3:0.8 C#3+G3:0.8 D3:1.2",7.5)}
if __name__=="__main__":
    for k in sys.argv[1:] or D:
        t0=time.time(); x=render.sound(recipe.validate(D[k],{}),1); np.save(f"s8_{k}.npy",x); m=analyse.measure(x); h=441; e=10*np.log10((x[:len(x)//h*h].reshape(-1,h)**2).mean(1)+1e-12); L=np.percentile(e,[10,50,99])
        analyse.picture(x,pathlib.Path(f"s8_{k}.png"),500,170); print(k.ljust(10),f"{time.time()-t0:4.1f}s finite {np.isfinite(x).all()} p10 {L[0]-L[2]:.0f} p50 {L[1]-L[2]:.0f} centroid {m['centroid']:.0f} median {m['median']:.0f} crest {m['crest']:.0f}",flush=True)
