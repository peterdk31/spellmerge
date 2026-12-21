"""Three ways each to a hit, a cast, a fire and a thunderbolt."""
from cello import *
from acoustic import struck,weather
N=lambda s:int(s*RATE)
db=dsp.db
def T(n): return np.arange(n)/RATE
def texture(n,r,rate,deep):
    """Uneven loudness at every scale: gusts, flaps, spits. deep 0..1.5"""
    return np.exp(deep*(dsp.turbulence(n,rate,r))-.3*deep*deep)
def bands(n,rows,r,grain=0.,rate=60.):
    """A burst with no note in it: noise in bands, each with its own level, start, rise and time to die.
    rows: (hz, q, dB, start s, attack s, t60 s)"""
    out=np.zeros(n); t=T(n)
    for hz,q,g,at,a,d in rows:
        x=dsp.equalise(r.normal(size=n),[{"type":"band","hz":hz,"q":q}]*2); x/=np.sqrt(np.mean(x*x))
        u=t-at; e=np.where(u>0,(1-np.exp(-np.maximum(u,0)/max(a,1e-4)*3))*np.exp(-6.9*np.maximum(u,0)/d),0)
        out+=x*e*db(g)*(texture(n,r,rate,grain) if grain else 1)
    return out
def snap(n,r,ms,top,at=0.,hits=3):
    """The first touch: a few broadband clicks inside `ms`, none like another."""
    out=np.zeros(n); 
    for k in range(hits):
        s=N(at+ (0 if k==0 else r.uniform(0,ms*2.2)/1000)); m=min(n-s,N(ms*.006)); 
        out[s:s+m]+=r.normal(size=m)*np.exp(-np.arange(m)/RATE/(ms/3000*r.uniform(.5,1.4)))*(1 if k==0 else r.uniform(.3,.8))
    return dsp.equalise(out,[{"type":"low","hz":top,"q":.6}])
def low(n,r,f0,f1,fall,t60,rough=.35,at=0.):
    """The body of a blow: an uneven low push, not a sweep: it drops within `fall` and its pressure wavers."""
    t=np.maximum(T(n)-at,0); f=(f1+(f0-f1)*np.exp(-t/fall))*(1+.05*dsp.wander(n,22,r))
    x=np.sin(2*np.pi*np.cumsum(f*(T(n)>=at))/RATE+.25)*np.exp(-6.9*t/t60)*(1+rough*dsp.wander(n,35,r))
    nz=dsp.equalise(r.normal(size=n),[{"type":"band","hz":f1*1.5,"q":.8}]*2); nz/=np.sqrt(np.mean(nz**2))
    return (x+rough*nz*np.exp(-6.9*t/(t60*.7)))*(T(n)>=at)*np.clip((T(n)-at)/.0012,0,1)
def unit(x): 
    k=N(.03); c=np.cumsum(np.concatenate([[0],x*x])); return x/np.sqrt((c[k:]-c[:-k]).max()/k)
def finish(x,drive=3,crest=11,hp=38,fade=.3):
    x=dsp.equalise(x,[{"type":"high","hz":hp}]); x=dsp.saturate(x,drive)
    k=N(.05); c=np.cumsum(np.concatenate([[0],x*x])); x=dsp.limit(x,np.sqrt((c[k:]-c[:-k]).max()/k)*db(crest))
    f=int(len(x)*fade); x[-f:]*=.5+.5*np.cos(np.pi*np.arange(f)/f); return x
def small(x,mix,kind="close",s=.3): return x+space.wet(x,kind,s)*db(mix)
# ---------------------------------------------------------------- the hit
def hit_a(r):
    n=N(.42); x=unit(struck.strike("bone",r.uniform(138,155),.62,.75,n,r))*.75
    # the touch is many small contacts, and they are what wakes it
    ex=snap(n,r,3,6500); wood=dsp.convolve(ex,struck.strike("wood",r.uniform(98,112),.85,.30,n,r)*dsp.ends(np.ones(n)))
    y=unit(wood)*1.0+dsp.saturate(x,9)*1.25+unit(low(n,r,150,82,.014,.12))*.55+unit(snap(n,r,2.5,6000))*.5+unit(bands(n,[(210,.9,0,0,.001,.09),(420,.8,-3,0,.001,.06)],r,.5,110))*.8
    return finish(small(y,-15),4)
def hit_b(r):
    n=N(.42); s=r.uniform(.9,1.1)
    y=bands(n,[(78*s,1.1,0,0,.002,.18),(135*s,1.0,4,0,.0015,.15),(250*s,.9,4,0,.001,.10),(480*s,.9,2,.001,.001,.07),(950*s,.8,-2,.001,.0005,.045),
      (2000,.8,-11,0,.0004,.028),(4200,.8,-15,0,.0003,.014)],r,.35,90)
    crunch=bands(n,[(700*s,1.2,-9,.016,.001,.05),(1500*s,1.2,-14,.024,.001,.04)],r,.9,170)
    return finish(small(unit(y)+crunch*.7+unit(snap(n,r,2,6500))*.35,-15),5)
def mesh(r,secs,f0,size=22,hard=.5,barrier=.0,t60=.25,stiff=.0,push=1.):
    """A sheet simulated point by point: struck by a mass, pulled tighter where it is stretched, rattling on what is under it."""
    n=N(secs); M=size; u=np.zeros((M,M)); v=u.copy(); out=np.empty(n)
    c2=(2*np.pi*f0/RATE*M/(np.pi*math.sqrt(2)))**2; sub=1
    cx,cy=r.uniform(.3,.45,2)*M; yy,xx=np.mgrid[0:M,0:M]; spot=np.exp(-((xx-cx)**2+(yy-cy)**2)/(2*(1.1+2.2*(1-hard))**2)); spot/=spot.sum()
    rough=np.clip(1+.18*r.normal(size=(M,M)),.6,1.4); k1=math.exp(-6.9/(t60*RATE)); mic=r.normal(size=(M,M))*.35+1; mic/=mic.size
    ball=1.; bv=-.05*push; K=.012+.10*hard; mass=26.; top=0.; hits=0
    for i in range(n):
        l=-4*u; l[1:]+=u[:-1]; l[:-1]+=u[1:]; l[:,1:]+=u[:,:-1]; l[:,:-1]+=u[:,1:]
        ten=1+min(4.,14*float((u*u).mean()))
        a=c2*ten*l*rough
        gap=float((u*spot).sum())-ball if ball<3 else -1
        if gap>0: fo=K*gap**1.5; bv+=fo/mass*4; a-=spot*fo*8
        ball+=bv
        v=(v+a)*k1; 
        if i%3==0: v+=.003*(np.roll(v,1,0)+np.roll(v,-1,0)+np.roll(v,1,1)+np.roll(v,-1,1)-4*v)
        u=u+v
        if barrier:
            low_=u<-barrier*rough
            if low_.any(): hits+=1; v=np.where(low_,-.35*v,v); u=np.where(low_,-barrier*rough,u)
        top=max(top,float(np.abs(u).max())) if i%8==0 else top; out[i]=float((v*mic).sum())
    mesh.log=(top,hits)
    return out
def hit_c(r):
    n=N(.42); meat=unit(bands(n,[(95,1,2,0,.002,.17),(190,.9,1,0,.0015,.12),(380,.9,-3,0,.001,.07)],r,.4,70)); y=mesh(r,.42,r.uniform(84,94),20,.8,.35,.085,push=1.2); z=mesh(r,.42,r.uniform(180,205),14,.9,.12,.075)
    return finish(small(unit(y)*.75+unit(z)*.95+meat*.7+unit(snap(n,r,2,6000))*.32,-15),5)
# ---------------------------------------------------------------- the cast
def blast(n,at,ms,r,edge=.00012):
    """A shock wave: the air jumps up at once, falls straight through and is sucked back."""
    out=np.zeros(n); s=N(at); m=N(ms/1000); u=np.arange(m)/m; e=np.minimum(np.arange(m)/(edge*RATE),1)*np.minimum(np.arange(m)[::-1]/(edge*2.5*RATE),1)
    k=min(m,n-s); out[s:s+k]=((1-2.1*u)*e*(1+.12*dsp.wander(m,1500,r)))[:k]; return out
def cast_a(r):
    # a staff that goes off like a gun: the shock, its bounces off the floor and walls, the staff kicking in the hand
    n=N(.5); t=T(n); y=np.zeros(n)
    for at,ms,g in ((0,4.6*r.uniform(.9,1.1),1.),(.0017,3.,.4),(.0061*r.uniform(.8,1.2),5.5,-.5),(.0135*r.uniform(.8,1.2),7.,.34),(.024*r.uniform(.8,1.2),9.,-.24)): y+=g*blast(n,at,ms,r,.00012+at*.02)
    staff=struck.strike("wood",r.uniform(172,196),.9,.8,n,r)
    gas=dsp.sweep(r.normal(size=n),"low",np.clip(3200*np.exp(-t/.022),140,4000),.7)*np.exp(-t/.032)*(1-np.exp(-t/.0008))
    gone=dsp.sweep(r.normal(size=n),"band",np.clip(620*np.exp(-t/.16),170,700),1.6)*np.exp(-t/.075)*S(t/.01)*(1+.5*np.sin(2*np.pi*np.cumsum(46*np.exp(-t/.4))/RATE))
    return finish(small(unit(y)*1.0+unit(staff)*.45+unit(gas)*.75+unit(gone)*.28,-14),7)
def cast_b(r):
    n=N(.5); t=T(n); f0=r.uniform(76,84); h=np.arange(1,26)  # a heavy cord let go, and the shaft fluttering as it leaves
    cord=struck.ring(n,f0*h*np.sqrt(1+.0006*h*h),np.abs(np.sin(np.pi*h*.23))/h**.8,.26*(1+.35*h)**-1.0,r.uniform(-.5,.5,25),.05,.02)
    body=dsp.convolve(cord,modal([(70,0),(400,0),(1200,-6),(4000,-24)],"stock",55,(6,14),4096))
    slap=unit(snap(n,r,3,3200))*.42; fl=22+34*np.exp(-t/.12); flap=np.maximum(0,np.sin(2*np.pi*np.cumsum(fl*(1+.12*dsp.wander(n,9,r)))/RATE))**2.2
    air=dsp.equalise(r.normal(size=n),[{"type":"band","hz":290,"q":.8}])*flap*np.exp(-t/.09)*S(t/.012)*texture(n,r,60,.5)
    return finish(small(unit(body)+slap*.8+unit(low(n,r,120,72,.015,.16))*.6+unit(air)*.5,-15),4)
def cast_c(r):
    n=N(.62); t=T(n); g=.13  # drawn in, then let go
    inn=dsp.sweep(r.normal(size=n),"band",np.clip(110*(1+3.2*(np.clip(t/g,0,1))**2),90,700),1.3)*np.clip(t/g,0,1)**2.4*np.where(t<g,1,np.exp(-(t-g)/.006))*texture(n,r,40,.5)
    y=bands(n,[(62,1.1,4,g,.002,.32),(118,1.,3,g,.002,.2),(260,.9,2,g,.001,.12),(560,.8,-4,g,.001,.06),(2200,.8,-13,g,.0004,.022)],r,.45,60)
    v=.0; tail=bands(n,[(190,3,-9,g,.02,.4),(330,3,-13,g,.03,.34)],r,.8,14)
    return finish(small(unit(y)+unit(inn)*.4+unit(snap(n,r,2.5,4200,g))*.28+tail*.4,-13),5)
# ---------------------------------------------------------------- fire
def crackle(n,r,rate,env,size=1.):
    """Wood bursting: each crack a click, a tick of its own splinter, now and then a pop with weight."""
    out=np.zeros(n)
    for s in np.sort(r.uniform(0,n,r.poisson(rate*n/RATE))).astype(int):
        if r.uniform()>env[s]: continue
        big=r.uniform()**4; m=min(n-s,N(.004+.03*big)); 
        if m<20: continue
        tt=T(m); f=r.uniform(500,2600)*(1-.72*big)
        g=r.normal(size=m)*np.exp(-tt/(.0007+.003*big))+.8*np.sin(2*np.pi*f*tt)*np.exp(-tt/(.0016+.006*big))
        out[s:s+m]+=dsp.ends(g,.0002)*(.10+.9*big)*size
    return dsp.equalise(out,[{"type":"low","hz":5200,"q":.6}])
def fire_a(r):
    # a jet set alight: gas hisses for an instant, takes with a bang, then burns in hard uneven chugs until it starves
    n=N(1.1); t=T(n); on=.045; u=np.maximum(t-on,0)
    gas=dsp.sweep(r.normal(size=n),"band",np.full(n,1500.),.8)*np.clip(t/on,0,1)**2*np.where(t<on,1,np.exp(-u/.004))
    take=bands(n,[(75,1.,3,on,.002,.22),(150,.9,3,on,.0015,.16),(330,.8,1,on,.001,.1),(900,.7,-4,on,.0006,.05),(2600,.7,-9,on,.0004,.025)],r,.4,60)
    # each chug is the flame blowing itself nearly out and catching again: quick in, slow out, never on time
    chug=np.zeros(n); at=on
    while at<1.0:
        d=r.uniform(.017,.052)*(1+1.2*u[N(at)]); k=np.maximum(t-at,0); chug=np.maximum(chug*np.where(t>=at,.86,1),np.where(t>=at,(1-np.exp(-k/.0018))*np.exp(-k/(d*.55)),0)*np.exp(.45*r.normal())); at+=d
    e=np.exp(-np.maximum(u-.22,0)/.17)*(t>=on)
    core=dsp.saturate(dsp.sweep(r.normal(size=n),"low",np.clip(260+1500*chug*e,90,2400),.9)*(.18+chug)*e,16)
    chest=dsp.equalise(r.normal(size=n)*(.1+chug**1.3)*e,[{"type":"band","hz":120,"q":.8}]*2)
    return finish(small(unit(gas)*.16+unit(take)*.95+unit(core)*.8+unit(chest)*.75,-14),6)
def fire_b(r):
    n=N(1.15); t=T(n); e=S(t/.02)*np.exp(-np.maximum(t-.05,0)/.24); x=np.zeros(n+4000)  # made only of small explosions
    k=int(5200*.62); at=np.sort(r.choice(n,k,p=e/e.sum())); gust=texture(n,r,13,1.)
    for s in at:
        sz=min(1.,.012*(1/(1-r.uniform()*.9995))**.62); m=int(RATE*(.0007+.019*sz**.75)); u=np.arange(m)/m
        x[s:s+m]+=((1-u)**2*np.minimum(u*m/6,1)-.33*u*(1-u)*2)*sz**.85*gust[s]**.7*r.choice((1,1,1,-.4))
    y=dsp.equalise(x[:n],[{"type":"high","hz":42},{"type":"peak","hz":130,"gain":5,"q":.6},{"type":"low","hz":4800,"q":.6}])
    return finish(small(unit(y)+unit(low(n,r,95,52,.05,.4,.7))*.5,-14),5)
def fire_c(r):
    n=N(1.3); t=T(n)  # a fireball bursting: blow, belch, then things burning
    blow=bands(n,[(48,1.1,4,0,.004,.55),(90,1.,3,0,.003,.38),(180,.9,0,0,.002,.26),(380,.8,-4,0,.002,.17),(850,.8,-8,0,.001,.11),(2000,.7,-13,0,.0006,.06),(4500,.8,-19,0,.0004,.03)],r,.5,45)
    e=S((t-.03)/.06)*np.exp(-np.maximum(t-.12,0)/.3); belch=dsp.sweep(r.normal(size=n),"low",np.clip(620*e*texture(n,r,9,.8),60,1400),.8)*e*texture(n,r,26,.9)
    return finish(small(unit(blow)*1.1+unit(belch)*.55+unit(snap(n,r,3,6000))*.3+crackle(n,r,60,np.clip(S((t-.1)/.1)*np.exp(-(t-.1)/.35),0,1))*.8,-12),7)
# ---------------------------------------------------------------- the thunderbolt
def boom(n,r,at,t60,f=44):
    y=bands(n,[(f*.8,1.2,5,at,.004,t60),(f*1.5,1.1,5,at,.003,t60*.75),(f*2.8,1.,2,at,.002,t60*.5),(f*5.5,.9,1,at,.002,t60*.3)],r,.22,18)
    return dsp.saturate(unit(y)+unit(low(n,r,120,f,.028,t60*.8,.5,at))*.9,12)
def bolt_a(r):
    n=N(2.1)  # the real thing: shock waves from every part of a channel a few metres away
    near=weather.thunder({"distance":5,"channel":160,"pieces":900,"crooked":2.2,"pitch":190,"fade":1.0},n,1,1,r)
    far=weather.thunder({"distance":70,"channel":900,"pieces":500,"crooked":1.8,"pitch":58,"fade":.5},n,1,1,r)
    y=unit(near)*.7+unit(bands(n,[(420,.8,1,0,.0005,.12),(1100,.7,1,0,.0003,.09),(2800,.7,0,.001,.0002,.06),(6000,.8,-5,.001,.0002,.03)],r,.8,190))*.85+unit(boom(n,r,.004,1.0,44))*1.1+unit(far*S(T(n)/.1))*.5*np.exp(-T(n)/.9)+unit(snap(n,r,2,9000,hits=5))*.55
    return finish(small(y,-13,"open",1.4),7,12,32)
def bolt_b(r):
    n=N(1.7)  # an explosion: one hammer blow, ground breaking, hard pressed together
    y=bands(n,[(150,.9,2,0,.001,.3),(330,.8,1,0,.0008,.2),(750,.7,0,0,.0005,.13),(1700,.7,-3,0,.0003,.08),(3800,.7,-6,0,.0002,.05),(8000,.8,-12,0,.0002,.025)],r,.7,140)
    st=struck.debris({"material":"stone","pitch":{"from":120,"to":900},"count":34,"over":.7,"hardness":.6,"bunch":1.6},n,1,1,r)
    y=unit(y)*1.15+unit(boom(n,r,0,.85,47))*1.15+unit(st)*.4+unit(snap(n,r,2.5,11000,hits=6))*.7
    y=dsp.compress(y,-2,3,.004,.09)
    return finish(small(y,-13,"open",1.2),9,10,34)
def bolt_c(r):
    n=N(2.2); y=np.zeros(n); at=0.; k=0; lead=.17  # torn open: cracks running at you, the last the biggest, then the boom
    while at<lead:
        g=(.12+.88*(at/lead)**2.2); m=n-N(at)
        z=bands(min(m,N(.09)),[(500,.8,0,0,.0004,.05),(1500,.7,0,0,.0003,.03),(4200,.7,-3,0,.0002,.016),(230,.9,-1,0,.0006,.06)],r,.6,260)
        y[N(at):N(at)+len(z)]+=z*g*r.uniform(.5,1.1); at+=.026*(1-.72*at/lead)*r.uniform(.5,1.7)
    big=bands(n,[(260,.9,2,lead,.0006,.2),(700,.7,1,lead,.0004,.14),(1900,.7,-1,lead,.0003,.09),(5000,.7,-5,lead,.0002,.05)],r,.8,120)
    far=weather.thunder({"distance":60,"channel":1100,"pieces":500,"crooked":1.9,"pitch":52,"fade":.45},n,1,1,r)
    y=unit(y)*.5+unit(big)*1.15+unit(snap(n,r,2,10000,lead,5))*.6+unit(boom(n,r,lead+.012,1.25,38))*1.35+unit(np.concatenate([np.zeros(N(lead+.08)),far])[:n])*.5
    return finish(small(y,-12,"open",1.6),8,11,30)
ALL=[f"{k}_{c}" for k in("fire","hit","cast","bolt") for c in "abc"]
def many(name,c=3): return [globals()[name](dsp.dice(name,i)) for i in range(c)]
def even(x,to=-16.): return x*db(to-meter.momentary_max(x))
if __name__=='__main__':
    import pathlib
    for name in sys.argv[1:] or ALL:
        v=[even(x) for x in many(name)]; np.save(name+'.npy',np.concatenate([np.concatenate([x,np.zeros(N(.25))]) for x in v]))
        analyse.picture(np.concatenate([np.concatenate([x,np.zeros(4000)]) for x in v]),pathlib.Path(name+'.png'),520,260)
        for x in v[:2]:
            m=analyse.measure(x); print(name,' '.join(f"{k}={m[k]:.0f}" for k in ('centroid','median','60-120','120-250','250-500','500-1000','1000-2000','2000-4000','4000-22050','peak','crest','top','attack_ms','fall20_ms')))
