"""A fight as the game mixes it, for how far each sound stands out of what else plays. sim(root, players) -> events' stand-out and the mix's bands."""
import sys,pathlib,json; sys.path.insert(0,'/home/user/spellmerge/tools')
import numpy as np
from acoustic import analyse,meter
from acoustic.dsp import RATE,db
N=lambda s:int(s*RATE); mono=lambda x:x if x.ndim==1 else x.mean(1)
class Bank:
    def __init__(s,*roots): s.roots,s.c=[pathlib.Path(r) for r in roots],{}
    def get(s,i):
        if i not in s.c:
            for r in s.roots:
                p=next(iter(r.glob(f'audio/sfx/**/{i}.sound.json')),None) or next(iter(r.glob(f'content/**/{i}.sound.json')),None)
                if p: s.c[i]=[mono(analyse.read(q)) for q in sorted(p.parent.rglob('*.ogg'))]; break
            else: s.c[i]=[]
        return s.c[i]
GUNS=[("bolt_cast","bolt_hit",.45,"fire"),("cast","hit",.5,None),("atom_cast","atom_hit",.16,"lightning"),("rocket_cast","rocket_hit",1.1,"void"),("hammer_cast","hammer_hit",.9,"frost"),("chakram_throw","chakram_hit",.8,"storm"),("katana_cast","katana_hit",.6,"water")]
def sim(bank,players=2,seconds=40,seed=3,hint=-6,hit=-3,status=-4,elhit=True,music=None):
    r=np.random.RandomState(seed); ev=[]
    def at(t,i,v=0):
        X=bank.get(i)
        if X and 0<=t<seconds-1: ev.append((t,i,X[r.randint(len(X))]*db(v+r.uniform(-1.5,1.5)-abs(r.normal(0,2)))))
    for p in range(players):
        for g in ([0,1,4] if p==0 else [2,3,5] if p==1 else [6,2,0] if p==2 else [1,5,3]):
            c,h,every,el=GUNS[g]; t=r.uniform(0,1)
            while t<seconds:
                at(t,c)
                if el: at(t,el+"_hint",hint)
                if r.uniform()<.75:
                    q=t+.35*r.uniform(.5,1.4); at(q,h)
                    if el and elhit: at(q,el+"_hit",hit)
                t+=every*r.uniform(.9,1.15)
    for t in r.uniform(1,seconds-2,int(seconds*.5*players)): at(t,"enemy_death")
    for t in r.uniform(1,seconds-2,int(seconds*.25*players)): at(t+.6,"pickup_coin")
    for t in np.arange(4,seconds,6.): at(t,r.choice(["reaction_flare","reaction_overload","reaction_shatter","reaction_drown"]))
    for t in np.arange(6.5,seconds,7.): at(t,"blast_boom")
    for t in np.arange(3,seconds,9.): at(t-.3,"thunderbolt_charge"); at(t,"thunderbolt_crack"); at(t,"thunderbolt_hit")
    mix=np.zeros(N(seconds))
    for k,(t,i,x) in enumerate(ev): a=N(t); m=min(len(x),len(mix)-a); mix[a:a+m]+=x[:m]
    loops=np.zeros_like(mix)
    for nm,v in (("beam_hum",0),("fire_hum",status+3 if elhit else -99),("frost_hum",status if elhit else -99)):
        x=bank.get(nm); 
        if x: loops+=np.tile(x[0],len(mix)//len(x[0])+1)[:len(mix)]*db(v)
    mix+=loops
    M=music[:len(mix)] if music is not None else np.zeros_like(mix)
    edges=np.array([60,120,250,500,1000,2000,4000,8000,16000]); hz=np.fft.rfftfreq(1024,1/RATE)
    def bnd(x):
        w=np.lib.stride_tricks.sliding_window_view(np.pad(x,(0,1024)),1024)[::256]*np.hanning(1024)
        F=np.concatenate([np.abs(np.fft.rfft(p))**2@np.stack([(hz>=a)&(hz<b) for a,b in zip(edges,edges[1:])],1) for p in np.array_split(w,max(1,len(w)//2000))]); return F
    TB=bnd(mix+M); out={}
    for t,i,x in ev:
        a=N(t); m=min(len(x),N(.12),len(mix)-a); e=bnd(x[:m]); f=a//256; e=e[:len(TB)-f]
        # the background is what plays without this event; its loudest band-moment over the rest
        full=TB[f:f+len(e)]; rest=np.maximum(full-e,1e-9*e.max()+1e-12)
        out.setdefault(i,[]).append(10*np.log10(np.max(e.sum(0)/rest.sum(0))))
    F=np.abs(np.fft.rfft(mix))**2; h=np.fft.rfftfreq(len(mix),1/RATE); T=F.sum()
    s_=globals(); s_["LAST"]=(mix,M)
    print("  effects LUFS %.1f"%meter.integrated(mix),"music %.1f"%(meter.integrated(M) if music is not None else 0)," peak %.1f"%(20*np.log10(np.abs(mix+M).max())-3), "| shares", {k:round(100*F[(h>=a)&(h<b)].sum()/T) for k,a,b in(("<120",0,120),("120-500",120,500),("500-2k",500,2000),(">2k",2000,22050))})
    return {k:(np.median(v),np.percentile(v,20)) for k,v in out.items()}
