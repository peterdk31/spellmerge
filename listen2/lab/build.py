import tempfile,pathlib
from fx2 import *
import sound_compare as sc
sc.LOUD=-22.
OUT=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen2'); OUT.mkdir(exist_ok=True)
st=sc.stereo
def music(f,secs=None,room=-13):
    x=st(np.load(f)); x=x[:N(secs)] if secs else x
    if room: x=x+space.wet(x,"chamber",.9)*db(room)
    k=N(.8); x=x.copy(); x[-k:]*=np.linspace(1,0,k)[:,None]; return x*db(-22-meter.integrated(x))
gap=lambda s:np.zeros((N(s),2))
def fx(name,c): 
    v=[even(x,-21) for x in many(name,c)]; return np.concatenate([p for x in v for p in (st(x),gap(.4))])
T1=[]
for t,f,d,s,r in (("CELLO A","cello_a","a simulated bow and string",15.6,-13),("CELLO B","cello_b","one player built overtone by overtone",15.6,-13),("CELLO C","cello_c","a whole section, far off",15.6,None),
                  ("CHOIR A","choir_a","sixteen singers, close",None,-13),("CHOIR B","choir_b","twenty singers, voice made pulse by pulse",None,-13),("CHOIR C","choir_c","many voices, far off in a hall",None,None)):
    T1+=[(f"{t}\n{d}",np.concatenate([music(f+".npy",s,r),gap(.9)]))]
for it,c,ds in (("FIRE",3,("a jet set alight, burning in chugs","made of thousands of tiny bursts","a fireball that explodes")),
              ("HIT",4,("something solid struck: bone and wood","body blow, no ringing at all","a simulated hide struck, rattling")),
              ("CAST",4,("the staff goes off like a gun","a heavy cord let go, the shaft fluttering","drawn in, then let go")),
              ("THUNDERBOLT",3,("real lightning, a few metres away","an explosion, one hammer blow","torn open: running cracks, then the boom"))):
    k={"THUNDERBOLT":"bolt"}.get(it,it.lower())
    for l,d in zip("abc",ds): T1+=[(f"{it} {l.upper()}\n{d}",np.concatenate([fx(f"{k}_{l}",c),gap(.7)]))]
print("takes",round(sum(len(x) for _,x in T1)/RATE),"s")
th=[(n,np.concatenate([st(np.load(f)),gap(1)])) for n,f in (("HUB THEME (new)\npiano, then the cello","theme_hub.npy"),("BOSS THEME (new)\nthe Old Broom","theme_boss.npy"))]
with tempfile.TemporaryDirectory() as d:
    sc.video(T1,OUT/"takes_abc.mp4",pathlib.Path(d))
    sc.LOUD=-18.; sc.video(th,OUT/"themes.mp4",pathlib.Path(d))
a=np.concatenate([x for _,x in T1]); print("limited?",round(20*np.log10(np.abs(a*db(-22-meter.integrated(a))).max()),1))
