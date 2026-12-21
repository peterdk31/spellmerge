"""Three choirs: A single singers (harmonics through a throat that moves), B grains of the throat's own ringing
at every closing of the cords, C many far voices blurred together."""
from cello import *
import time as _t
# formants: Hz, bandwidth, dB for a man's voice; a woman's throat is shorter (x1.16)
V={"ah":[(620,90,0),(1040,100,-6),(2450,130,-16),(2800,140,-18),(3300,180,-24)],
   "oh":[(430,80,0),(780,90,-10),(2400,130,-24),(2750,140,-26),(3250,180,-32)],
   "oo":[(320,70,0),(640,90,-16),(2250,130,-34),(2600,140,-36),(3200,180,-42)]}
PROG=[ # beats, vowel, notes low to high (men and altos)
 (4,"oo",["D3","A3","D4","F4"]),(4,"oh",["C3","G3","E4","G4"]),(4,"ah",["Bb2","F3","D4","Bb4"]),(3,"ah",["A2","E3","C#4","A4"]),(5,"oo",["D3","A3","D4","F4"])]
BEAT=.62
def chords():
    at=.2; out=[]
    for b,vw,n in PROG: out.append((at,b*BEAT,vw,n)); at+=b*BEAT
    return out,at+1.2
def formant_gain(f,F):
    """The throat's answer (parallel resonances summed in power), F arrays (k, m)."""
    g=0
    for (c,b,a) in F: g=g+10**(a/10)/(1+((f-c)/(b))**2)
    return np.sqrt(g)
def singer(part,name,secs,rate=250):
    """pitch, level, formants of one singer through the piece"""
    ch,_=chords(); r=dsp.dice(name); m=int(secs*rate); t=np.arange(m)/rate
    size=(1.0 if part<2 else 1.15)*r.uniform(.94,1.07)
    t0=[c[0]+r.normal(0,.03) for c in ch]; semi=[12*math.log2(lines.hz(c[3][part]))+r.normal(0,.055) for c in ch]
    p=smooth(list(zip(t0,semi)),t,[.05]+[r.uniform(.09,.2) for _ in ch[1:]])
    rate_v=r.uniform(4.7,5.9); ph=np.cumsum(rate_v*(1+.12*wander(m,.8,rate,r)))/rate+r.uniform()
    dep=np.zeros(m)
    for a,(s,d,_,_) in zip(t0,ch): dep=np.where(t>=a,S((t-a-r.uniform(.25,.6))/.7),dep)
    vib=r.uniform(.18,.42)*dep*np.sin(2*np.pi*ph)*(1+.4*wander(m,.7,rate,r))
    p=p+vib+.05*wander(m,1.5,rate,r)+.035*wander(m,9,rate,r)-.6*r.uniform(.2,1)*np.exp(-np.maximum(t-t0[0],0)/.06)
    F=[]
    for i in range(5):
        c=smooth([(a,V[x[2]][i][0]) for a,x in zip(t0,ch)],t,[.1]+[.22]*4)*size*(1+.03*wander(m,1.2,rate,r))
        b=np.full(m,V["ah"][i][1]*1.1); a=smooth([(q,V[x[2]][i][2]) for q,x in zip(t0,ch)],t,[.1]+[.22]*4)+r.normal(0,1.5)
        F.append((c,b,a))
    lev=smooth([(a,l) for a,l in zip(t0,(.45,.6,.85,.8,.5))],t,[.1]+[.5]*4)
    end=ch[-1][0]+ch[-1][1]+r.normal(0,.05)
    env=S((t-t0[0])/r.uniform(.18,.32))*S((end-t)/r.uniform(.3,.5)+.5); 
    for a in t0[1:]: env=env*(1-r.uniform(.05,.3)*np.exp(-((t-a)/.06)**2))
    env=env*(1+.07*wander(m,3,rate,r)+.05*wander(m,18,rate,r))
    return r,2.0**(p/12),env*lev,lev,F,dep*np.sin(2*np.pi*ph)
def place(x,side): return players_pan(x,side)
from acoustic.players import pan as players_pan
def choir_a(per=4):
    _,secs=chords(); n=int(secs*RATE); out=np.zeros((n,2)); R=250
    for part in range(4):
        for q in range(per):
            r,f0,env,lev,F,sh=singer(part,f"A{part}{q}",secs,R); ph=np.cumsum(expand(f0,n,RATE/R))/RATE; x=np.zeros(n)
            K=int(min(60,5000/f0.max()))
            for k in range(1,K+1):
                src=10**(-(1.05-.35*lev)*np.log10(k)*20*.9/20)*(k**-.15)
                a=formant_gain(f0*k,F)*src*env*(1+.10*wander(len(env),14,R,r)*k**.3)
                x+=expand(a,n,RATE/R)*np.sin(2*np.pi*k*ph+r.uniform(0,6.28))
            # breath through the same throat, let out while the cords are open
            nz=r.normal(size=n)*(.35+np.maximum(0,np.sin(2*np.pi*ph)))*expand(env,n,RATE/R); y=np.zeros(n)
            for c,b,a in F: y+=dsp.sweep(nz,"band",expand(c,n,RATE/R),8.)*expand(dsp.db(1)**0*10**(a/20),n,RATE/R)
            x+=y*np.sqrt(np.mean(x**2)/np.mean(y**2))*dsp.db(-24)
            out+=place(x,((q+.5)/per*2-1)*.7+(part-1.5)*.08)
    return out
def choir_b(per=5):
    """Every closing of the cords rings the throat afresh: one dying tone a formant, each closing a little unlike the last."""
    _,secs=chords(); n=int(secs*RATE); out=np.zeros((n,2)); R=250; G=int(.022*RATE); tg=np.arange(G)/RATE
    for part in range(4):
        for q in range(per):
            r,f0,env,lev,F,sh=singer(part,f"B{part}{q}",secs,R); fo=expand(f0,n,RATE/R)
            ph=np.cumsum(fo)/RATE; k=np.arange(1,int(ph[-1])); at=np.interp(k,ph,np.arange(n)); T=at/RATE*R
            at=at+r.normal(0,.0035,len(k))*RATE/np.interp(T,np.arange(len(f0)),f0); at=np.clip(at,0,n-G-2)
            amp=np.interp(T,np.arange(len(env)),env)*(1+.09*r.normal(size=len(k)))
            i0=np.floor(at).astype(int); fr=(at-i0)/RATE; x=np.zeros(n+G)
            bright=np.interp(T,np.arange(len(lev)),lev)
            for i,(c,b,a) in enumerate(F):
                cc=np.interp(T,np.arange(len(c)),c); bb=b[0]*(1.0 if i else .9)*(1+.15*np.interp(T,np.arange(len(sh)),sh))
                aa=10**((np.interp(T,np.arange(len(a)),a)-(1-bright)*3*i)/20)
                tt=np.maximum(tg[None,:]-fr[:,None],0); ex=.0016 if i==0 else .0008
                g=(aa*amp)[:,None]*np.exp(-np.pi*bb[:,None]*tt)*np.sin(2*np.pi*cc[:,None]*tt)*np.where(tt<ex,.5-.5*np.cos(np.pi*tt/ex),1)*np.linspace(1,0,G)**.5
                idx=(i0[:,None]+np.arange(G)[None,:]).ravel(); x+=np.bincount(idx,g.ravel(),n+G)[:n+G]
            x=x[:n]; x=dsp.equalise(x,[{"type":"high","hz":70}]); x+=0
            nz=dsp.equalise(r.normal(size=n)*expand(env,n,RATE/R),[{"type":"band","hz":1500,"q":.7}]); x+=nz*np.sqrt(np.mean(x**2)/np.mean(nz**2))*dsp.db(-27)
            out+=place(x,((q+.5)/per*2-1)*.7)
    return out
def choir_c():
    ch,secs=chords(); out=np.zeros((int(secs*RATE)+RATE*2,2)); r=dsp.dice("Cc")
    for (at,d,vw,ns),lev in zip(ch,(.5,.65,.9,.85,.5)):
        for part,nm in enumerate(ns):
            sz=1.0 if part<2 else 1.15
            for hz_,g in ((lines.hz(nm),1.),(lines.hz(nm)*.5,.35 if part<2 else 0)):
                if not g: continue
                y=blurred(hz_,d+1.4,lambda f,k:np.sqrt(sum(10**(a/10)/(1+((f-c*sz)/(b*1.8))**2) for c,b,a in V[vw]))*k**-1.15,19,r,top=4200)
                y/=np.sqrt(np.mean(y**2)); t=np.arange(len(y))/RATE
                e=S(t/.6)*np.exp(-np.maximum(t-d+.1,0)/.3)*lev*(1+.12*dsp.wander(len(y),2.5,r)); s=int((at-.1)*RATE)
                y=y*e[:,None]*g; L=min(len(y),len(out)-s); out[s:s+L]+=y[:L]
    return out*.35+space.wet(out,"hall",3.4)*1.4
if __name__=='__main__':
    for n_,f in (("choir_a",choir_a),("choir_b",choir_b),("choir_c",choir_c)):
        if sys.argv[1:] and n_ not in sys.argv[1:]: continue
        t0=_t.time(); x=f(); np.save(n_+'.npy',x); show(n_,x); print(round(_t.time()-t0,1),'s')
