"""Listening round 12. Fights: Godot's own gain (a placed sound is -6 dB at the picture's middle), falloff and pan, the game's volumes and jitter."""
import build6 as b6; from build6 import *; import new12 as w, pathlib
O=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen12'); O.mkdir(exist_ok=True); b6.OUT=O
rr=np.random.RandomState(12); mono=lambda x:x if x.ndim==1 else x.mean(1)
mom=lambda x:meter.momentary_max(st(np.concatenate([x,np.zeros(N(.45))])))
OLD=lambda i:[mono(x) for x in files(i)]
NEW={k:[w.make(k,v) for v in range(1,(2 if k.startswith("burn") else 5))] for k in w.S}
IDS=dict(dash="dash_cast",coin="pickup_coin",cast="cast",hit="hit",bcast="bolt_cast",bhit="bolt_hit",death="enemy_death")
LV={k:float(np.mean([mom(x) for x in OLD(i)])) for k,i in IDS.items()}; HINT=float(np.mean([mom(x) for x in OLD("fire_hint")])); HUM=meter.integrated(st(OLD("fire_hum")[0]))
print({k:round(v,1) for k,v in LV.items()},"hint",round(HINT,1),"hum",round(HUM,1))
solo=lambda x:st(np.concatenate([x*db(-30-mom(x)),np.zeros(max(N(.75)-len(x),N(.25)))]))
twice=lambda v:np.concatenate([solo(v[0]),solo(v[1%len(v)])])
T=[]
for k,name in dict(dash="DASH",coin="COIN",cast="BASIC CAST",hit="BASIC HIT",bcast="BOLT CAST",bhit="BOLT HIT",death="ENEMY DEATH").items():
    T.append((f"{name}   in the game now",twice(OLD(IDS[k]))))
    for i in "123": T.append((f"{name} {i}   new",twice(NEW[k+i])))
    T.append(("   ",gap(.35)))
burn=lambda x:ends(st(x)*db(-33-meter.integrated(st(x))),.05,.5)
camp=OLD("fire_hint"); IDEA=dict(A="a flame that catches",B="a few clean snaps",C="a sear and a flare")
T+=[("FIRE CAST   in the game now",twice(camp)),*[(f"FIRE CAST {i}   {IDEA[i]}",twice(NEW["fc"+i])) for i in "ABC"],("FIRE HIT   the game has none",gap(1.6)),*[(f"FIRE HIT {i}   {IDEA[i]}",twice(NEW["fh"+i])) for i in "ABC"],
    ("FIRE BURN   now, beams only",burn(OLD("fire_hum")[0][:N(4)])),*[(f"FIRE BURN {i}   {IDEA[i]}",burn(NEW["burn"+i][0])) for i in "ABC"],("   ",gap(.5))]
def place(y,t,x,vol,at):                              # core/audio/voices.gd and Godot's 2D player, measured
    p=rr.uniform(1/1.04,1.04); x=np.interp(np.arange(0,len(x)-1,p),np.arange(len(x)),x)*db(vol+rr.uniform(-1.5,1.5))*max(1-abs(at)/1600,0)**.7; q=np.clip(.5+at/1280*.5,0,1); a=N(t); m=min(len(x),len(y)-a)
    if m>0: y[a:a+m]+=x[:m,None]*np.array([1-q,q])
def fight(s,bank,fire=None,seed=3):
    global rr; rr=np.random.RandomState(seed); y=np.zeros((N(s)+N(.6),2)); pick=lambda k:(lambda v:v[rr.randint(len(v))])(bank[k]); lv=lambda k,x:LV[k]-mom(x)
    def one(t,k,at): x=pick(k); place(y,t,x,lv(k,x),at)
    t=.3; n=0; g=-260
    while t<s-.6:
        one(t,"bcast",-40); at=[320,-380,180][n//5%3]
        if fire: place(y,t,fire["cast"][n%len(fire["cast"])],fire["cl"]-mom(fire["cast"][n%len(fire["cast"])]),-40)
        one(t+.3,"bhit",at)
        if fire and fire.get("hit"): x=fire["hit"][n%len(fire["hit"])]; place(y,t+.3,x,fire["hl"]-mom(x),at)
        if n%5==4:
            one(t+.32,"death",at); [one(t+.75+.13*j,"coin",at*.4) for j in range(3)]
        n+=1; t+=.42
    for t in np.arange(.55,s-.4,.93): one(t,"cast",430); one(t+.35,"hit",-60 if rr.uniform()<.5 else 300)
    for t in np.arange(1.35,s-.3,2.7): one(t,"dash",-20)
    if fire and fire.get("burn") is not None:
        b=fire["burn"]; b=np.tile(b,int(np.ceil(len(y)/len(b))))[:len(y)]*db(fire["bl"]-meter.integrated(st(b))); y+=b[:,None]*np.clip(np.arange(len(y))/RATE-.6,0,.3)[:,None]/.3*.5*(1-320/1600)**.7*np.array([.75,1.25])
    return ends(y,.01,.3)
bank_old={k:OLD(i) for k,i in IDS.items()}; S_={i:{k:NEW[k+i] for k in IDS} for i in "123"}
hold=dict(cl=LV["bcast"],hl=LV["bhit"]+2,bl=-34.)
fires={"now":dict(cast=camp,cl=HINT-6),"camp":dict(cast=camp,hit=camp,burn=OLD("fire_hum")[0],**hold),**{i:dict(cast=NEW["fc"+i],hit=NEW["fh"+i],burn=NEW["burn"+i][0],**hold) for i in "ABC"}}
F=[("A FIGHT   in the game now",fight(7.5,bank_old))]+[(f"A FIGHT   all the {i}s",fight(7.5,S_[i])) for i in "123"]
F+=[("A FIRE BOLT   in the game now",fight(6.5,bank_old,fires["now"])),("A FIRE BOLT   now, not buried",fight(6.5,bank_old,fires["camp"]))]+[(f"A FIRE BOLT {i}   and the {j}s",fight(6.5,S_[j],fires[i])) for i,j in (("A","1"),("B","2"),("C","3"))]
music=mono(files("crypt_halls")[0]); M=st(files("crypt_halls")[0]); M=M[N(30):N(37)]
G=[]
for nm,b,f in (("now",bank_old,"now"),("fire A, the 1s",S_["1"],"A")): y=fight(6.4,b,fires[f]); m=M[:len(y)]; G.append((f"WITH THE MUSIC   {nm}",ends(m+y[:len(m)],.2,.4)))
lift=lambda P,to:[(n,x*db(to)) for n,x in P]
E1=np.concatenate([x for _,x in F]); up=-27-meter.integrated(E1); print("fights lifted by",round(up,1),"dB; levels as heard, now vs 1s:",[round(meter.integrated(x),1) for _,x in F])
print("music",round(meter.integrated(M),1)); gm=-21-meter.integrated(M)
b6.go(T+[("   ",gap(.5))]+sum([[p,("   ",gap(.35))] for p in lift(F,up)],[])+lift(G,gm),"sharp_round12b.mp4",-28.5)
from crisp import measure
print("\n%-22s >2k%%  >5k%%  median  front ms  95%% in ms  events"%"all variants, median")
def row(n,v): q=[measure(x) for x in v]; g=lambda k:np.median([a[k] for a in q]); print(f"{n:22s} {g('over2k'):5.1f} {g('over5k'):5.1f} {g('median'):7.0f} {g('attack_ms'):8.1f} {g('t95_ms'):9.0f} {g('events'):7.0f}")
for k,i in IDS.items(): row(k+" now",OLD(i)); [row(k+j,NEW[k+j]) for j in "123"]
row("fire cast now",camp); [row(a+j,NEW[a+j]) for a in("fc","fh") for j in "ABC"]
for n,x in F: P=np.abs(np.fft.rfft(x.mean(1)))**2; f=np.fft.rfftfreq(len(x),1/RATE); print(f"{n:45s} above 2 kHz {100*P[f>2000].sum()/P.sum():.1f}%")
