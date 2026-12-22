import sys,tempfile; sys.path.insert(0,"/home/user/spellmerge/tools")
import numpy as np, sound_compare as sc
from pathlib import Path
from acoustic import analyse,dsp
R=Path("/home/user/spellmerge/audio"); N=dsp.size_of; db=dsp.db; RATE=dsp.RATE
f=lambda i,v=1:(lambda p:analyse.read(p if p.exists() else R/f"sfx/{i}/variants/{v}.ogg"))(R/f"sfx/{i}/{i}.ogg")
st=sc.stereo; gap=lambda s:np.zeros((N(s),2))
if __name__=="__main__" and "env" in sys.argv:
    for i,s in (("broom_scrape",.8),("broom_big_scrape",1.2),("broom_swish",.5),("bound_heave",1),("bound_rattle",.9)):
        x=f(i); print(i,[round(20*np.log10(np.sqrt(np.mean(p*p))+1e-6)) for p in np.array_split(x[:N(s)],int(s*20))])
    sys.exit()
SECS={"broom_scrape":.8,"broom_big_scrape":1.2,"broom_swish":.45,"bound_heave":1.1,"bound_rattle":.95}
CUE={"broom_big_scrape":4.0}
DUCK={"broom_ignite":-4,"broom_swat":-3,"broom_crunch":-4,"bound_slam":-4,"bound_strain":-4,"boss_intro":-4}
def one(i,title,parts):
    name=i.upper().replace("_"," ")
    if i in SECS:
        s=SECS[i]; x=np.concatenate([f(i)]*4); a=[]
        for _ in range(2): y=x[:N(s+.12)].copy(); k=N(.12); y[-k:]*=np.linspace(1,0,k); a+=[y,np.zeros(N(.5))]
        y=x[:N(4)].copy(); y[-N(.3):]*=np.linspace(1,0,N(.3)); parts+=[(f"{name}\n{title}\nas long as the game plays it, twice",st(np.concatenate(a))*db(CUE.get(i,0))),(f"{name}\n{title}\nthe loop, held longer",np.concatenate([st(y)*db(CUE.get(i,0)),gap(.6)]))]
    elif i=="broom_burning": parts.append((f"{name}\n{title}\nthe loop, 11 seconds",np.concatenate([st(dsp.ends(np.concatenate([f(i)]*2)[:N(11)],.3)),gap(.6)])))
    else: parts+=[(f"{name}\n{title}\nvariant {v}",np.concatenate([st(f(i,v)),gap(.45)])) for v in (1,2,3)]
NAMES={"broom_creak":"in the dark, before it is seen","broom_intro_reveal":"it is seen","broom_scrape":"warning: the Sweep winds up","broom_swish":"the Sweep crosses the room","broom_crunch":"it hits the wall","broom_swat":"the Swat","broom_big_scrape":"warning: the Big Sweep winds up",
"broom_ignite":"the bristles catch fire","broom_burning":"burning, all through phase 2","broom_splinter":"it dies","boss_intro":"a boss without an intro of its own enters","bound_rattle":"warning: a throw","bound_heave":"warning: a slam","bound_slam":"the slam lands","bound_strain":"the cord is pulled to its end","bound_snap":"the cord snaps","bound_clatter":"one freed staff dies","bound_fall":"the last one falls"}
def mix(music,seconds,events,holds=()):
    n=N(seconds); m=music[:n].copy(); m[-N(2):]*=np.linspace(1,0,N(2))[:,None]; out=np.zeros((n,2)); duck=np.zeros(n)
    def put(x,t,g=0):
        a=N(t) if t else 0; x=x[:n-a]; out[a:a+len(x)]+=st(x)*db(g)
    for t,i,v in events:
        put(f(i,v),t)
        if i in DUCK: a=N(t); e=min(n,a+N(.9)); duck[a:e]=np.minimum(duck[a:e],np.interp(np.arange(e-a)/RATE,[0,.05,.35,.9],[0,DUCK[i],DUCK[i],0]))
    for t,i,s,g in holds:
        x=np.concatenate([f(i)]*4)[:N(s+.12)].copy(); x[-N(.12):]*=np.linspace(1,0,N(.12)); put(x,t,g)
    return m*10**(duck/20)[:,None]+out
def broom():
    a=st(analyse.read(R/"music/boss_broom/boss_broom.ogg")); b=st(analyse.read(R/"music/boss_broom/boss_broom_fire.ogg")); s=40; t=np.arange(len(a))/RATE; m=a+b*np.clip((t-21)/1.5,0,1)[:,None]
    ev=[(1.2,"broom_creak",1),(1.9,"broom_intro_reveal",1),(6.8,"broom_crunch",1),(10.75,"broom_crunch",2),(13.0,"broom_swat",1),(16.9,"broom_crunch",3),(19.5,"broom_swat",2),(21,"broom_ignite",1),(26.05,"broom_crunch",1),(27.05,"broom_crunch",2),(29.5,"broom_swat",3),(33.2,"broom_crunch",3),(36,"broom_splinter",1)]
    ho=[(5.6,"broom_scrape",.8,0),(6.4,"broom_swish",.4,0),(9.55,"broom_scrape",.8,0),(10.35,"broom_swish",.4,0),(15.2,"broom_big_scrape",1.2,4),(16.4,"broom_swish",.5,0),(25.05,"broom_scrape",.6,0),(25.65,"broom_swish",.4,0),(26.65,"broom_swish",.4,0),(31.5,"broom_big_scrape",1.2,4),(32.7,"broom_swish",.5,0),(21.1,"broom_burning",14.9,0)]
    return mix(m,s,ev,ho),[(0,"THE OLD BROOM, over its music\nthe intro"),(5,"THE OLD BROOM, over its music\ntwo Sweeps: warning, sweep, wall"),(12.5,"THE OLD BROOM, over its music\na Swat"),(15,"THE OLD BROOM, over its music\nthe Big Sweep, and a Swat"),(21,"THE OLD BROOM, over its music\nit catches fire"),(25,"THE OLD BROOM, over its music\nthe Double Sweep, burning"),(31,"THE OLD BROOM, over its music\nthe Big Sweep, burning"),(36,"THE OLD BROOM, over its music\nit dies")]
def bound():
    a=st(analyse.read(R/"music/boss_bound_three/boss_bound_three.ogg")); b=st(analyse.read(R/"music/boss_bound_three/boss_bound_three_burst.ogg")); s=30; t=np.arange(len(a))/RATE; m=a+b*np.clip((t-13.4)/1.5,0,1)[:,None]
    ev=[(.3,"boss_intro",1),(4.1,"bound_slam",1),(9.1,"bound_slam",2),(12,"bound_strain",1),(13.4,"bound_snap",1),(17.9,"bound_slam",3),(20,"bound_clatter",1),(23,"bound_clatter",2),(26,"bound_fall",1)]
    ho=[(1.8,"bound_rattle",.9,0),(3.0,"bound_heave",1.1,0),(5.8,"bound_rattle",1.0,-2),(8.0,"bound_heave",1.1,0),(17.0,"bound_heave",.9,0),(21.5,"bound_rattle",.8,-2)]
    return mix(m,s,ev,ho),[(0,"THE BOUND THREE, over their old music\nit enters; throws and slams"),(12,"THE BOUND THREE, over their old music\nthe cord strains, and snaps"),(15,"THE BOUND THREE, over their old music\nthe freed staffs fall, one by one")]
parts=[]
for i,t in NAMES.items(): one(i,t,parts)
for x,cards in (broom(),bound()):
    at=[N(c[0]) if c[0] else 0 for c in cards]+[len(x)]
    parts+=[(c[1],x[a:b]) for c,a,b in zip(cards,at,at[1:])]
    parts.append((" ",gap(1)))
sc.LOUD=-18.0
with tempfile.TemporaryDirectory() as d: sc.video(parts,Path("bosses_batch9.mp4"),Path(d))
print(round(sum(len(x) for _,x in parts)/RATE),"s")
