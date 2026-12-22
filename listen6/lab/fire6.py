"""Fire grown from F1: its own breaking and its own silence, only its density shaped in time. No burst of
air, no gusts; the flame's laps stay F1's (50 to 120 Hz, slow), never more than a few dB over its share."""
from fire4 import *
def burn(r,secs,dense,flame,start=(),deep=1.,after=2.4,wrap=False):
    """`dense(t)`: breaks a second that come by themselves (F1: 7). `flame(t)`: 1 is F1's. `start`: (time, size) of breaks that are placed."""
    tail=.5 if wrap else 0; n=N(secs+tail); w=dsp.wander(n,.5,r); mood=lambda t:.55+.45*w[min(n-1,N(t))]
    ev=[];t=0.
    while True:
        t+=r.exponential(1)/max(.5,dense(t))
        if t>=secs: break
        size=db(-r.uniform(0,7)) if r.uniform()<.19 else db(-r.exponential(7.)-3); size*=.75+.25*mood(t); ev.append((t,size))
        for _ in range(r.poisson(after*(.4+2.2*size))): ev.append((t+r.exponential(.012)+r.exponential(.05)*r.uniform(),size*db(-r.uniform(5,24))))
    for a,z in start:
        ev.append((a,z))
        for _ in range(r.poisson(9*z)): ev.append((a+r.exponential(.035),z*db(-r.uniform(4,20))))
    ev=sorted(e for e in ev if e[0]<secs); ck=crackles(n,r,ev,deep)
    lv=lambda t:.042*(.5+mood(t))*flame(t)*(1 if t<secs else 0)
    x=air(ck)+laps(n,r,lambda t:8+4*mood(t),lv,(50,120),.085)
    if wrap: m=N(secs); x[:n-m]+=x[m:]; x=x[:m]
    return fin(x)
E_=math.exp
def catch(r): return burn(r,.62,lambda t:9+60*E_(-t/.10),lambda t:1.6*min(1,t/.08),[(.0,.8),(.028,.5),(.07,.45)],1.1)
def hit6(r): return burn(r,.8,lambda t:8+75*E_(-t/.09),lambda t:2.2*E_(-t/.4),[(.0,1.),(.009,.8),(.03,.6),(.075,.5)],1.6)
def held6(r): return burn(r,6.,lambda t:11,lambda t:1.7,(),1.,2.4,True)
def ball6(r):
    p=.42
    return burn(r,3.4,lambda t:6+70*(t/p)**2 if t<p else 8+95*E_(-(t-p)/.16)+9*E_(-(t-p)/.9),lambda t:.6+1.2*t/p if t<p else 1+2.2*E_(-(t-p)/.6),[(p,1.),(p+.007,.9),(p+.022,.8),(p+.05,.7),(p+.11,.6),(p+.2,.5)],1.7)
if __name__=='__main__':
    import pathlib
    F=[("f1",f1,1),("catch",catch,4),("hit6",hit6,4),("held6",held6,1),("ball6",ball6,2)]
    for nm,f,c in F:
        xs=[np.load("f4_f1.npy")] if nm=="f1" else [f(dsp.dice("fire6",nm,i)) for i in range(c)]
        for i,x in enumerate(xs): np.save(f"f6_{nm}_{i}.npy",x)
        x=xs[0] if x.ndim==1 else xs[0].mean(1); m=analyse.measure(x); h=441; e=10*np.log10((x[:len(x)//h*h].reshape(-1,h)**2).mean(1)+1e-12); L=np.percentile(e,[50,90,99])
        lo=dsp.equalise(x,[{"type":"low","hz":200}]*2); print(nm,f"{len(x)/RATE:.1f}s p50 {L[0]-L[2]:.0f} p90 {L[1]-L[2]:.0f} centroid {m['centroid']:.0f} median {m['median']:.0f} crest {m['crest']:.0f} low share {10*np.log10(np.mean(lo*lo)/np.mean(x*x)):.1f} dB")
        analyse.picture(np.concatenate(xs),pathlib.Path(f"f6_{nm}.png"),1000,220)
