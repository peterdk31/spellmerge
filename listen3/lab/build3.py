import tempfile,pathlib,pickle
from fx3 import *
import sound_compare as sc, themes3 as th
from solo3 import CL
OUT=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen3'); OUT.mkdir(exist_ok=True)
st=sc.stereo; gap=lambda s:np.zeros((N(s),2))
hub=np.load("theme_hub3.npy"); c=lines.Clock([(60,64),(26,65),(6,60),(4,50)],.05,16); quiet=hub[N(c.at(16)):N(c.at(28))]; quiet=quiet*db(-33-meter.integrated(quiet))
def row(v,step,bed=None,k0=0):
    out=np.zeros((N(step*len(v)+1.6),2)) if bed is None else np.zeros((N(step*len(v)+1.4),2))
    for i,x in enumerate(v): s=N(.25*(bed is not None)+i*step); y=st(x)[:len(out)-s]; out[s:s+len(y)]+=y
    if bed is not None: b=bed[:len(out)].copy(); f=N(.5); b[:f]*=np.linspace(0,1,f)[:,None]; b[-f:]*=np.linspace(1,0,f)[:,None]; out+=b
    return out
SAY={"jet":{"w":"a bigger flame, slow heavy chugs","s":"sharper, faster, more hiss"},"blast":{"w":"a cannon: low and heavy","s":"a whip-sharp crack"},
 "fire":{"w":"bigger and lower, burns longer","s":"sharper, brighter, more crackle","t":"short burst, quick to take, quick to die"},
 "hit":{"w":"a bigger, heavier thing struck","s":"sharper snap, more splinters","t":"a dry, short knock"},
 "cast":{"w":"a big slow wall of air","s":"harder edge, grit carried in it","t":"a quick punch of air"},
 "bolt":{"w":"the deepest blow, long roll","s":"sharpest crack, more tearing cracks","t":"one hard blow, short tail"}}
T1=[]; step={"jet":.6,"blast":.5,"fire":.55,"hit":.4,"cast":.5,"bolt":1.0}
for it,t in (("fire","FIRE, ROARING GOUT"),("jet","FIRE, GAS JET"),("hit","HIT"),("cast","CAST, SHOVE OF AIR"),("blast","CAST, LIKE A GUN"),("bolt","THUNDERBOLT")):
    for k,n_ in (("old","last round"),("w","1"),("s","2"),("t","3")):
        if k=="t" and it not in("hit","bolt"): continue
        v=pickle.load(open(f"r3_{it}_{k}.pkl","rb")); head=f"{t}   {n_}" if k=="old" else f"{t} {n_}   {SAY[it][k]}"
        one=np.concatenate([st(v[0]),gap(max(.35,.9-len(v[0])/RATE))])
        T1.append((head+"\nalone",one))
        if k=="old" : T1.append((head+"\nfive in a row",np.concatenate([row(v,step[it]),gap(.3)]))); continue
        T1.append((head+"\nfive in a row",row(v,step[it]))); T1.append((head+"\nover quiet music",np.concatenate([row(v[1:4],step[it]*1.3,quiet),gap(.5)])))
def m(x,l=-20,secs=None): x=st(x); x=x[:N(secs)] if secs else x; k=N(.6); x=x.copy(); x[-k:]*=np.linspace(1,0,k)[:,None]; x[:200]*=np.linspace(0,1,200)[:,None]; return np.concatenate([x*db(l-meter.integrated(x)),gap(.8)])
cold=np.load("c3old.npy"); cold=st(cold); cold=cold+space.wet(cold,"chamber",.9)*db(-13)
E_=lambda f:m(np.load(f))
ex=lambda a,b:hub[N(c.at(a*4)):N(c.at(b*4))]
T2=[("CELLO   last round\nalone",m(cold)),("CELLO   now\nalone",m(np.load("c3.npy"))),("CELLO   last round\nin the piece",E_("theme_excerpt_cold.npy")),("CELLO   now\nin the piece",m(ex(8,12))),
    ("CHOIR   last round\nalone",m(np.load("h3old.npy"))),("CHOIR   now\nalone",m(np.load("h3.npy"))),("CHOIR   last round\nin the piece",E_("theme_excerpt_hold.npy")),("CHOIR   now\nin the piece",m(ex(16,20)))]
T3=[("HUB THEME\nthe whole piece",np.concatenate([hub,gap(1)])),("BOSS 1\na heavy stamping dance in three",np.concatenate([np.load("theme_boss1.npy"),gap(1)])),("BOSS 2\na fast hunt in seven",np.concatenate([np.load("theme_boss2.npy"),gap(1)]))]
from concurrent.futures import ProcessPoolExecutor
def one(a):
    T,name,loud=a; sc.LOUD=loud
    with tempfile.TemporaryDirectory() as d: sc.video(T,OUT/name,pathlib.Path(d))
    x=np.concatenate([y for _,y in T]); return name,len(x)/RATE,20*math.log10(np.abs(x*db(loud-meter.integrated(x))).max()),bool(np.isfinite(x).all())
with ProcessPoolExecutor(3) as p:
    for r_ in p.map(one,[(T1,"effects_round3.mp4",-25.5),(T2,"cello_choir_round3.mp4",-18.),(T3,"themes_round3.mp4",-18.)]): print(r_)
