import tempfile,pathlib
from fire4 import *
import sound_compare as sc
OUT=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen4'); OUT.mkdir(exist_ok=True); st=sc.stereo; gap=lambda s:np.zeros((N(s),2))
def lv(x,l): return st(x)*db(l-meter.momentary_max(x))
def go(T,name,loud):
    sc.LOUD=loud
    with tempfile.TemporaryDirectory() as d: sc.video(T,OUT/name,pathlib.Path(d))
    x=np.concatenate([y for _,y in T]); print(name,round(len(x)/RATE,1),"peak before the limiter",round(20*math.log10(np.abs(x*db(loud-meter.integrated(x))).max()),1),bool(np.isfinite(x).all()))
R_=lambda *k:dsp.dice("listen4",*k)
hits=lambda f,c,step,l:np.concatenate([lv(f(R_(f.__name__,i)),l) if step is None else lv(f(R_(f.__name__,i)),l)[:N(step)] for i in range(c)])
h=held(R_("held")); 
F=[("F1   a small campfire, close",np.concatenate([lv(np.load("f4_f1.npy"),-24),gap(.8)])),("F2   a torch, swung three times",np.concatenate([lv(np.load("f4_f2.npy"),-22),gap(.8)])),
   ("F3   a fireball: catches, bursts, burns on",np.concatenate([hits(f3,3,None,-20),gap(.8)])),("F4   in the game: the hint on a cast\nfour casts",np.concatenate([hits(hint,4,None,-22),gap(.8)])),
   ("F4   in the game: a hit\nfour hits",np.concatenate([hits(hitf,4,None,-20),gap(.8)])),("F4   in the game: a burning beam, held\nthe loop, twice round",np.concatenate([lv(np.concatenate([h,h]),-24)*np.minimum(1,np.arange(2*len(h))[::-1]/N(.3))[:,None],gap(.6)]))]
def m(x,l=-20): x=st(x).copy(); k=N(.5); x[-k:]*=np.linspace(1,0,k)[:,None]; x[:200]*=np.linspace(0,1,200)[:,None]; return np.concatenate([x*db(l-meter.integrated(x)),gap(.8)])
c=lines.Clock([(60,64),(26,65),(6,60),(4,50)],.05,16); A=np.load("hub_before.npy"); B=np.load("hub_after.npy"); cut=lambda x,a,b:x[N(c.at(a*4)):N(c.at(b*4))]
S_=[("CELLO   before",m(np.load("c3.npy"))),("CELLO   static gone",m(np.load("c4.npy"))),("CHOIR   before",m(np.load("h3.npy"))),("CHOIR   static gone",m(np.load("h4.npy"))),
    ("IN THE PIECE, cello   before",m(cut(A,8,12))),("IN THE PIECE, cello   static gone",m(cut(B,8,12))),("IN THE PIECE, choir   before",m(cut(A,16,20))),("IN THE PIECE, choir   static gone",m(cut(B,16,20)))]
go(F,"fire_round4.mp4",-29.); go(S_,"static_round4.mp4",-19.)
