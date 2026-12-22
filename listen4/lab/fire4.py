"""Fire, from nothing: it is made of events. No noise runs on under it anywhere."""
from fx3 import *
def ring_(m,f,t60,r): tt=T(m); return np.sin(2*np.pi*f*tt+r.uniform(0,.6))*np.exp(-6.9*tt/t60)
def tick(r,size):
    """The smallest breaks: a grain of wood letting go, a fraction of a millisecond, each its own colour."""
    m=N(r.uniform(.0025,.006)); w=r.uniform(.00006,.00022); tt=T(m); x=tt/w*np.exp(1-tt/w)*np.where(tt<w*9,1,0); x=x-np.exp(1-tt/(w*2.6))*tt/(w*2.6)*.42
    x+=.35*ring_(m,r.uniform(1800,5200),r.uniform(.0015,.004),r)*np.exp(-tt/.001); return x/np.abs(x).max()*size
def pop(r,size,deep=1.):
    """A pocket of steam bursting its cell: two to five snaps inside a few milliseconds, the splinter and the log answering, short."""
    m=N(.06); x=np.zeros(m); at=0.; L=r.choice((.45,.8,1.3,2.0),p=(.35,.35,.2,.1))
    for k in range(r.randint(2,6)):
        g=(1 if k==0 else r.uniform(.2,.9)); w=r.uniform(.00012,.0004)*(1+.5*size); s=N(at); tt=T(m-s); x[s:]+=g*(tt/w*np.exp(1-tt/w)-.5*tt/(w*2.4)*np.exp(1-tt/(w*2.4))); at+=r.exponential(.0014)
    nz=r.normal(size=m)*np.exp(-T(m)/(r.uniform(.0008,.0025)*L*1.3)); nz=dsp.equalise(nz,[{"type":"band","hz":r.uniform(1500,4500),"q":.7}]); x+=nz/np.abs(nz).max()*.55
    wood=np.zeros(m); thock=r.uniform()<.13
    for f,g,q in ((r.uniform(260,520)/deep,(.75 if thock else .16)*size,.034 if thock else .016),(r.uniform(700,1200),.6,.018),(r.uniform(1300,2300),.45,.011),(r.uniform(2400,3600),.25,.006)): wood+=g*ring_(m,f*r.uniform(.95,1.05),q*L*r.uniform(.7,1.3),r)
    x=x/np.abs(x).max()+wood*.6; return dsp.ends(x,.0001)/np.abs(x).max()*size
def spit(r,size):
    """Sap boiling out of a crack, only now and then: a brief hiss that sputters out."""
    m=N(r.uniform(.05,.22)); t=T(m)/ (m/RATE); f=r.uniform(3000,5500); x=dsp.equalise(r.normal(size=m),[{"type":"band","hz":f,"q":1.4}]); sp=np.maximum(0,dsp.wander(m,55,r)+.35)**1.5
    x=x*sp*np.minimum(t/.12,1)*(1-t)**1.6; return x/np.abs(x).max()*size
def events(r,secs,calm,big,after=2.2,quiet=.0):
    """When things break: rarely by themselves, mostly because something beside them just did."""
    out=[]; t=0.
    while t<secs:
        t+=r.exponential(1/calm)*(2.2 if r.uniform()<quiet else 1.); 
        if t>=secs: break
        size=db(-r.exponential(7.)-3); 
        if r.uniform()<big/calm: size=db(-r.uniform(0,7))
        out.append((t,size))
        for _ in range(r.poisson(after*(.4+2.2*size))): out.append((t+r.exponential(.012)+r.exponential(.05)*r.uniform(),size*db(-r.uniform(5,24))))
    return sorted(q for q in out if q[0]<secs)
def crackles(n,r,ev,deep=1.,sap=.16,lead=0.):
    out=np.zeros(n+N(.4))
    for t,z in ev:
        s=N(t+lead); 
        if s>=n: continue
        x=pop(r,z,deep) if z>.16 or r.uniform()<.12 else tick(r,z); out[s:s+len(x)]+=x
        if z>.3 and r.uniform()<sap: y=spit(r,z*.10); s+=N(r.uniform(.004,.03)); out[s:s+len(y)]+=y[:len(out)-s]
    return out[:n]
def lap(r,f,secs,size):
    """The flame's tongue folding over once: the air it holds goes out with a soft push. Low, round, quick in, slower out."""
    m=N(secs*4.5); t=T(m); x=r.normal(size=m+800); x=dsp.equalise(x,[{"type":"low","hz":f*1.7,"q":.6},{"type":"low","hz":f*2.6,"q":.6},{"type":"high","hz":f*.5,"q":.6}])[800:]; x/=np.sqrt(np.mean(x*x))*2.6
    e=(1-np.exp(-t/(secs*.2)))**1.5*np.exp(-t/(secs*.6)); return dsp.ends(x*e,.004)*size
def laps(n,r,rate,level,f=(48,130),long=.05):
    """`rate` and `level` are functions of time: tongues at uneven times, some in quick runs, some with a gap."""
    out=np.zeros(n+N(.6)); t=0.
    while t<n/RATE:
        rt=max(.5,rate(t)); t+=r.gamma(2.2,1/2.2)/rt
        if t>=n/RATE: break
        z=level(t)*math.exp(.5*r.normal()); 
        if z<.003: continue
        x=lap(r,r.uniform(*f),long*r.uniform(.6,1.5),z); s=N(t); out[s:s+len(x)]+=x
    return out[:n]
def air(x,far=.0):
    """Outdoors at night: the ground and a few things near give it back once, softly."""
    y=x.copy()
    for d,g,c in ((.0031,.30,5200),(.0083,.17,3000),(.021,.09,1900)): s=N(d); y[s:]+=dsp.equalise(x,[{"type":"low","hz":c}])[:-s]*g
    return y
def fin(x,crest=24): 
    x=dsp.equalise(x,[{"type":"high","hz":34}]); return x/np.abs(x).max()*.9
def f1(r,secs=9.):
    n=N(secs); w=dsp.wander(n,.5,r); mood=lambda t:.55+.45*w[min(n-1,N(t))]
    ev=[(t,z*(.75+.5*mood(t))) for t,z in events(r,secs,7.,1.3,2.4,.25)]
    ck=crackles(n,r,ev); bed=laps(n,r,lambda t:8+4*mood(t),lambda t:.042*(.5+mood(t)),(50,120),.085)
    return fin(air(ck)+bed)
def swing(n,at,wide): t=T(n); return sum(np.exp(-((t-a)/wide)**2) for a in at)
def f2(r,secs=6.):
    """A torch: it burns, is swung, and the wind of the swing beats the flame flat and lets it up again."""
    n=N(secs); at=[1.5,3.0,4.0]; sw=swing(n,at,.17); g=lambda t:sw[min(n-1,N(t))]
    bed=laps(n,r,lambda t:9+15*g(t),lambda t:.14+.48*g(t),(55,130),.06)+laps(n,r,lambda t:6+30*g(t),lambda t:.03+.50*g(t)**1.2,(150,340),.030)+laps(n,r,lambda t:4+44*g(t),lambda t:.34*g(t)**1.7,(380,800),.014)
    ev=events(r,secs,4.5,.8,1.8); 
    for a in at: ev+= [(a+q-.1,z*.8) for q,z in events(r,.55,12,2.5,1.4)]
    ck=crackles(n,r,sorted(ev))
    return fin(air(ck)*.62+bed*.8)
def whoomp(r,big=1.):
    """It catches: air drawn in, low and soft, then the whole breath goes up at once. No click anywhere in it."""
    pre=.10*big; n=N(1.5*big+pre); t=T(n); u=t-pre; f0=r.uniform(52,60)/big**.5
    e=np.where(u<0,.22*np.clip(t/pre,0,1)**2.5,0)+np.where(u>=0,(1-np.exp(-np.maximum(u,0)/.030))*np.exp(-np.maximum(u,0)/(.24*big)),0)
    x=dsp.equalise(r.normal(size=n),[{'type':'band','hz':f0*1.25,'q':1.0},{'type':'low','hz':f0*3}]); x/=np.sqrt(np.mean(x*x))*1.5; x=x*.75+.5*np.sin(2*np.pi*np.cumsum(f0*(1+.12*dsp.wander(n,9,r)))/RATE)
    puff=dsp.sweep(r.normal(size=n),"low",np.clip(90+620*np.exp(-np.abs(u)/.07),90,800),.8); puff/=np.sqrt(np.mean(puff[N(pre):N(pre+.1)]**2))
    return dsp.saturate(x*e+.42*puff*e**1.5*(1+.5*dsp.wander(n,24,r)),7),pre
def ball(r,secs=3.2,big=1.,burn=1.):
    n=N(secs); wh,pre=whoomp(r,big); y=np.zeros(n); m=min(n,len(wh)); y[:m]=wh[:m]*.55
    e=lambda t:0 if t<pre+.03 else math.exp(-(t-pre-.03)/(.30*big))
    body=laps(n,r,lambda t:10+18*e(t),lambda t:.60*e(t)+.13*burn*math.exp(-max(0,t-pre)/1.7)*(t>pre),(60,150),.05*big)+laps(n,r,lambda t:6+34*e(t),lambda t:(.46*e(t)**1.2+.03*burn*math.exp(-max(0,t-pre)/1.2))*(t>pre),(150,380),.024)+laps(n,r,lambda t:4+48*e(t),lambda t:.36*e(t)**1.5,(450,1100),.011)
    ev=[(pre+.02+a,min(1,z*1.25)) for a,z in events(r,.45*big,34,7.,2.)]+[(pre+.35+a,z*math.exp(-a/2.4)) for a,z in events(r,max(.1,secs-pre-.45),13.*burn,3.2*burn,2.6,.1)]
    ck=crackles(n,r,sorted(ev),1.15)
    f=min(N(.25),n//4); y=y+body*.8+air(ck)*.95; y[-f:]*=np.linspace(1,0,f); return fin(dsp.saturate(y,3))
def f3(r): return ball(r)
def hint(r): return ball(r,.62,.55,.7)
def hitf(r): return ball(r,.95,.8,1.)
def held(r,secs=4.):
    """The burning beam: a loop, its end wrapped into its start."""
    n=N(secs); x=np.zeros(n+N(.6)); t2=len(x)
    bed=laps(t2,r,lambda t:13,lambda t:.30*(1 if t<secs else 0),(55,140),.045)+laps(t2,r,lambda t:17,lambda t:.10*(1 if t<secs else 0),(150,320),.024); ck=crackles(t2,r,events(r,secs,15,2.2,2.4))
    y=bed+air(ck)*.5; y[:t2-n]+=y[n:]; return fin(y[:n])
# --- not fire: what it must not be taken for
def rain(r,secs=9.):
    n=N(secs); x=np.zeros(n+4000)
    for s in np.sort(r.uniform(0,n,int(900*secs))).astype(int): m=N(.004); tt=T(m); x[s:s+m]+=np.sin(2*np.pi*r.uniform(1500,7000)*tt)*np.exp(-tt/.0008)*r.exponential(.15)
    return fin(x[:n]+dsp.equalise(r.normal(size=n),[{"type":"band","hz":3500,"q":.5}])*.10)
def static(r,secs=9.):
    n=N(secs); x=r.normal(size=n)*.07
    for s in r.randint(0,n-400,r.poisson(22*secs)): x[s:s+r.randint(3,60)]+=r.normal()*.35
    return fin(x)
def wind(r,secs=9.): n=N(secs); g=np.exp(.8*dsp.turbulence(n,.5,r)); return fin(dsp.sweep(r.normal(size=n),"band",np.clip(380*g,120,1600),1.2)*g)
def engine(r,secs=9.):
    n=N(secs); f=31*(1+.06*dsp.wander(n,.6,r)); p=np.cumsum(f)/RATE; k=np.arange(1,int(p[-1])); at=np.interp(k,p,np.arange(n)); x=np.zeros(n+4000)
    for a in at.astype(int): m=N(.03); tt=T(m); x[a:a+m]+=np.sin(2*np.pi*r.uniform(85,95)*tt)*np.exp(-tt/.009)*r.uniform(.8,1.1)
    return fin(x[:n]+dsp.equalise(r.normal(size=n),[{"type":"band","hz":900,"q":.8}])*.04)
def footsteps(r,secs=9.):
    n=N(secs); x=np.zeros(n+N(.5)); t=.4
    while t<secs-.4: 
        for _ in range(60): s=N(t+abs(r.normal(0,.05))); y=tick(r,r.uniform(.05,.35)); x[s:s+len(y)]+=y
        t+=r.uniform(.5,.6)
    return fin(x[:n])
def stats(x):
    """What its events are like: found as sudden rises over the quiet between them."""
    h=dsp.equalise(x,[{"type":"high","hz":1000}]); k=44; e=np.sqrt(np.convolve(h*h,np.ones(66)/66,'same'))[::k]; E=20*np.log10(e+1e-7); q=np.percentile(E,20); pk=[]; last=-99
    for i in range(3,len(E)-3):
        if E[i]>=E[i-3:i+4].max() and E[i]-E[max(0,i-6):i].min()>8 and E[i]>E.max()-55 and i-last>3: pk.append(i); last=i
    pk=np.array(pk); g=np.diff(pk)*k/RATE; L=E[pk]-E.max() if len(pk) else np.array([0]); lo=dsp.equalise(x,[{"type":"low","hz":200}]*2); el=np.sqrt(np.convolve(lo*lo,np.ones(2205)/2205,'same'))[::2205]; s=analyse.measure(x)
    return dict(events_a_second=round(len(pk)/(len(x)/RATE),1),gap_cv=round(float(np.std(g)/np.mean(g)),2) if len(g)>3 else None,event_levels_dB_10_50_90=[round(float(v)) for v in np.percentile(L,[10,50,90])],quiet_floor_above_1k_under_loudest_event_dB=round(float(q-E.max())),time_near_floor_pct=round(float(np.mean(E<q+6)*100)),kurtosis_above_1k=round(float(np.mean(h**4)/np.mean(h*h)**2)),low_under_200_level_against_all_dB=round(float(10*np.log10(np.mean(lo*lo)/np.mean(x*x))),1),low_swell_sd_dB=round(float(np.std(20*np.log10(el+1e-6))),1),centroid=round(s['centroid']),decay_of_events_ms=round(float(np.median([next((j for j in range(1,60) if E[min(len(E)-1,p+j)]<E[p]-15),60) for p in pk])) if len(pk) else 0))
if __name__=='__main__':
    import pathlib
    for nm in sys.argv[1:] or ["f1","f2","f3","hint","hitf","held"]:
        x=globals()[nm](dsp.dice("fire4",nm)); np.save(f"f4_{nm}.npy",x); analyse.picture(x,pathlib.Path(f"f4_{nm}.png"),1100,300); print(nm,stats(x))
