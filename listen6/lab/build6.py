from build5 import *
OUT=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen6'); OUT.mkdir(exist_ok=True)
gap=lambda s:np.zeros((N(s),2))
def go(T,name,loud):
    sc.LOUD=loud
    with tempfile.TemporaryDirectory() as d: sc.video([(t.replace("   ","\n"),x) for t,x in T],OUT/name,pathlib.Path(d))
    x=np.concatenate([y for _,y in T]); print(name,round(len(x)/RATE,1),"s, peak before limiter",round(20*math.log10(np.abs(x*db(loud-meter.integrated(x))).max()),1),flush=True)
L=lambda k:np.load(f"m6_{k}.npy").astype(float)
def ends(x,a=.02,b=2.): x=x.copy(); x[:N(a)]*=np.linspace(0,1,N(a))[:,None]; x[-N(b):]*=np.linspace(1,0,N(b))[:,None]**1.5; return x
def lv(x,l): x=st(x); return x*db(l-meter.momentary_max(x))
def il(x,l): return x*db(l-meter.integrated(x))
if __name__=="__main__":
    if 0: go([("HUB, IDEA A   the hearth: a felt piano alone, a cello once",il(ends(L("hub_a")),-23)),("   ",gap(1.2)),("HUB, IDEA B   the lantern walk: a harp turning over, a cello far off",il(ends(L("hub_b")),-23)),("   ",gap(.5))],"hub_round6.mp4",-20.)
    a,A,B=L("broom_base"),L("broom_a"),L("broom_b"); n=len(a); t0=10*3*60/138; e=np.clip((np.arange(n)/RATE-t0+1.5)/1.5,0,1)[:,None]
    TA=a+A*db(-5.8)*e; TB=a*np.sqrt(1-e)+B*db(-4.5)*np.sqrt(e); k=N(t0)
    for nm,x in (("A",TA),("B",TB)): print("take",nm,"lift over phase 1",round(meter.integrated(x[k:])-meter.integrated(x[:k]),1),"LU; crest",round(20*math.log10(np.abs(x).max())-meter.integrated(x),1))
    w=meter.integrated(a[:k]); c=lambda x:ends(x*db(-22-w)); 
    x,y=c(TA),c(TB); go([("OLD BROOM, TAKE A   the first phase",x[:k]),("OLD BROOM, TAKE A   it burns: drums, low strings and trombones join",x[k:]),("   ",gap(1.2)),("OLD BROOM, TAKE B   the first phase",y[:k]),("OLD BROOM, TAKE B   it burns: the whole orchestra plays another version",y[k:]),("   ",gap(.5))],"boss_round6.mp4",-17.)
    f=lambda n_,i:np.load(f"f6_{n_}_{i}.npy"); s=lambda n_,c_,l,g:np.concatenate([np.concatenate([lv(f(n_,i),l),gap(g)]) for i in range(c_)])
    h=st(f("held6",0)); H=np.concatenate([h,h]); 
    if 0: go([("F1   the campfire you chose, for comparison",np.concatenate([lv(f("f1",0),-24),gap(1)])),("A SPELL CATCHING   four casts",s("catch",4,-23,.35)),("A FIRE HIT   four hits",s("hit6",4,-21,.4)),("A HELD BURN   the loop, twice round",np.concatenate([ends(lv(H,-24),.02,.4),gap(.8)])),("A FIREBALL   catches, bursts, burns down: two of them",s("ball6",2,-20,.6))],"fire_round6.mp4",-26.)
