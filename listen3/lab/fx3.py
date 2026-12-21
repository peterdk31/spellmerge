"""Round 3: the four picked effects taken further, three refinements each: w heavier, s sharper, t tighter."""
from fx2_v1 import *
import fx2_v1 as old2
CR=500  # control points a second
def paint(n,r,surface,depth=.4,rate=12.,share=.6,sparse=0.,lo=32.,hi=14000.,per=3,lag=.0):
    """Noise painted on time and pitch: `surface(hz, t)` in dB. Each third of an octave wavers by itself and with
    the rest (`share`), faster the higher it is; `sparse` makes the high bands come in bursts, as real turbulence does."""
    k=int(math.log2(hi/lo)*per)+1; hz=lo*2**(np.arange(k)/per); m=int(n/RATE*CR)+3; t=np.arange(m)/CR; out=np.zeros(n)
    size=dsp.fast_size(n+4096); f=np.fft.rfftfreq(size,1/RATE); lf=np.log2(np.maximum(f,1)); W=np.fft.rfft(r.normal(size=size))
    flick=lambda h:sum(dsp.wander(m,h*2**o*RATE/CR,r)*.72**o for o in range(4))/1.6
    com=flick(rate)
    for i,h in enumerate(hz):
        win=np.maximum(0,np.cos(np.clip((lf-math.log2(h))*per,-1,1)*np.pi/2)); x=np.fft.irfft(W*win,size)[2048:2048+n]
        x/=np.sqrt(np.mean(x*x)); own=flick(min(120,rate*(h/200)**.45)); c=com if not lag else np.interp(t-lag*math.log2(h/lo)/8,t,com)
        g=share*c+math.sqrt(1-share**2)*own; d=depth*(1+sparse*max(0,math.log2(h/250))/5)
        d=d*np.clip(.25+t/.09,0,1); L=surface(h,t)+8.7*(d*g-.5*(d*.55)**2)+ (-14*sparse*np.maximum(0,.35-g) if h>700 else 0)
        out+=x*np.interp(np.arange(n)/RATE*CR,np.arange(m),10**(np.clip(L,-90,20)/20))
    return out
def dying(t,at,attack,t60): u=t-at; return np.where(u>0,-60*u/t60+20*np.log10(1-np.exp(-np.maximum(u,1e-5)/attack*3)+1e-5),-90)
def shape(points):
    lx=[math.log2(a) for a,_ in points]; ly=[b for _,b in points]; return lambda h:float(np.interp(math.log2(h),lx,ly))
def fall_at(f,points): return shape(points)(f)
def shock(n,at,ms,r,edge=.00008,rough=.15):
    out=np.zeros(n); s=N(at); m=N(ms/1000); u=np.arange(m)/m; e=np.minimum(np.arange(m)/(edge*RATE),1)*np.minimum(np.arange(m)[::-1]/(edge*4*RATE),1)
    k=min(m,n-s); 
    if k>0: out[s:s+k]=((1-2*u)*e*(1+rough*dsp.wander(m,2500,r)))[:k]
    return out
def ticks(n,r,times,sizes,lo=700,hi=4500,sharp=1.):
    """Small dry breaks: each a click of its own colour with a splinter's short note in it."""
    out=np.zeros(n)
    for a,z in zip(times,sizes):
        s=N(a); m=min(n-s,N(.003+.022*z)); 
        if m<30: continue
        tt=T(m); f=lo*(hi/lo)**r.uniform()*(1-.6*z); x=r.normal(size=m)*np.exp(-tt/(.00035+.0022*z)/1.)*sharp
        for j in range(3): x+=r.uniform(.2,.7)*np.sin(2*np.pi*f*(1,1.58,2.41)[j]*r.uniform(.95,1.05)*tt+r.uniform(0,6))*np.exp(-tt/(.0012+.0045*z)*(1+j*.6))
        out[s:s+m]+=dsp.ends(x,.00012)*z
    return out
def power(r,k,a=1.1,least=.04): return np.minimum(1,least*(1-r.uniform(size=k)*.9998)**(-1/a/1.4))
# -------------------------------------------------------------------------------------------------- fire
def fire(r,w=0,s=0,t=0):
    long=1.35 if not t else 1.; n=N(long); lo=2**(-.55*w); d=(.30+.1*w)*(.6 if t else 1)
    # the gout is a few gusts, each the flame folding over and catching again; the high end follows harder than the low
    gust=[(0,1.)]; at=0
    while at<long*.7:
        at+=r.uniform(.07,.2)*(1.25 if w else 1)*(.75 if t else 1); gust.append((at,r.uniform(.35,1.05)*math.exp(-at/(d*1.7))))
    def e(tt):
        y=np.zeros_like(tt)
        for a,g in gust: u=tt-a; y=np.maximum(y,np.where(u>0,g*(1-np.exp(-np.maximum(u,0)/(.014 if a else .016)))*np.exp(-(np.maximum(u,0)/(d*.42+.02))**1.3),0))
        return y+.02*np.exp(-tt/(d*2))
    col=shape([(32,-9),(60*lo,0),(130*lo,2),(260,0),(520,-1),(1100,-3+1*s),(2400,-6+w+2*s),(5000,-10+2*w+3*s),(10000,-20+5*s),(14000,-30+6*s)])
    roar=paint(n,r,lambda h,tt:col(h)+20*np.log10(e(tt)+1e-5)*(1.15+.8*max(0,math.log2(h/160))/3)-(tt*max(0,math.log2(h/150))*9 if t else 0),.75,13*(1.2 if t else 1),.55,.55,lag=.03)
    # it takes: air pushed out all at once
    whump=paint(n,r,lambda h,tt:shape([(32,-4),(62*lo,3),(120*lo,2),(260*lo,-3),(700,-9),(3000,-17+5*s),(14000,-36)])(h)+dying(tt,0,.010 if not(s or t) else .004,fall_at(h,[(32,.5),(120,.34),(500,.2),(4000,.09),(14000,.05)])*(1+.35*w)*(.7 if t else 1)),.35,20,.4)
    rate=(34+70*s)*long; k=r.poisson(rate); tm=np.sort(np.minimum(long*.95,.02+r.exponential(d*1.5,k))); 
    # cracks come in runs
    tm=np.concatenate([tm]+[a+np.cumsum(r.exponential(.006,r.randint(1,5))) for a in tm[::4]]); tm=tm[tm<long*.96]; ck=ticks(n,r,tm,power(r,len(tm))*np.exp(-tm/(d*3.5)),450,3800); ck=sum(dsp.equalise(ck*(np.convolve(r.uniform(size=n//2000+2),[.2,.6,.2],'same').repeat(2000)[:n]),[{"type":"band","hz":h,"q":.9}]) for h in(1500,3000,6000))
    y=unit(whump)*(1.+.25*w+.2*t)+unit(roar)*(.95)+ck/np.abs(ck).max()*(.9+.8*s-.1*t)
    if w: y+=unit(low(n,r,82,41,.05,.55,.6))*.55
    return finish(small(y,-15,"close",.25),5+2*w,13,30,.35)
# -------------------------------------------------------------------------------------------------- hit
def hit(r,w=0,s=0,t=0):
    n=N(.55 if not t else .3); q=2**(-.5*w+.12*t); vel=r.uniform(.85,1.1); short=.62 if t else 1.
    # what gives way first: a run of tiny breaks inside the first hundredths, the biggest nearly first
    k=int(9+14*s+4*w); tm=np.sort(r.uniform(0,1,k)**1.9*(.034+.03*w+.022*s)*short); z=power(r,k,1.,.08)*np.exp(-tm/.03); z[0]=1
    br=ticks(n,r,tm,z,620*q,3000*(1+.4*s),1.)
    # those breaks are what wakes the wood and the bone: each blow rings a little otherwise
    ex=np.zeros(n); 
    for a,g in zip(tm,z): i=N(a); m=N(.0014*(1.6 if w else 1)); ex[i:i+m]+=g*np.hanning(m)*(1+.5*r.normal(size=m))
    wood=dsp.convolve(ex,struck.strike("wood",r.uniform(97,132)*q,.8,.26*short*(1+.3*w),n,r)); bone=dsp.convolve(ex,struck.strike("bone",r.uniform(235,325)*q,.9,.3*short,n,r))
    flesh=paint(n,r,lambda h,tt:shape([(32,-12),(70*q,1),(115*q,3),(220*q,1),(450,0),(1000,1+3*s),(2500,-3+5*s),(6000,-9+7*s),(14000,-22+7*s)])(h)+dying(tt,0,.0022,short*(1+.4*w)*fall_at(h,[(32,.26),(100,.2),(300,.12),(1000,.07),(5000,.03),(14000,.02)])),.45,60,.35)
    # what falls back after: grit and splinters settling, far under the blow
    k2=int(10+16*s); g2=.05+r.exponential(.07,k2); g2=g2[g2<n/RATE*.85]; dust=ticks(n,r,g2,power(r,len(g2),1.2,.05)*.2*np.exp(-g2/.12),700,3600,.7)
    fm=np.array([330,560,910,1390,2050,2900])*q*r.uniform(.93,1.07,6); notes=np.zeros(n)
    for f_,g_,T_ in zip(fm,(-2,0,-1,-3,-6,-10),(.15,.14,.115,.095,.08,.06)): m_=N(.3); tt=T(m_); notes+=dsp.convolve(ex,np.pad(np.sin(2*np.pi*f_*tt)*np.exp(-6.9*tt/(T_*r.uniform(.8,1.2)*(1.15 if w else .75 if t else 1.)))*db(g_+r.uniform(-3,3)),(0,max(0,n-m_)))[:n])
    y=unit(notes)*(.6+.12*s)+unit(flesh)*(.95+.15*w)+unit(wood)*.8+unit(bone)*(.5+.1*s-.15*w)+br/np.abs(br).max()*(2.3+1.*s-.2*w)+(0 if t else 1)*dust/np.abs(dust+1e-9).max()*.22+shock(n,0,(5.5 if w else 3.4)*(.8 if s else 1),r)*(1.5+.4*w+.4*s)
    if w: y+=unit(low(n,r,125,62,.010,.17,.15))*.95
    return finish(small(y*vel,-15 if not t else -20,"close",.22),6,14,34,.4)
# -------------------------------------------------------------------------------------------------- cast
def cast(r,w=0,s=0,t=0):
    n=N(.75 if not t else .5); q=2**(-.5*w); fast=1.9 if t else (.75 if w else 1.); far=lambda tt:1+22*fast*np.maximum(tt-.008,0)
    push=paint(n,r,lambda h,tt:shape([(32,-7),(68*q,2),(130*q,3+2*s),(280*q,-1),(600,-3),(1500,-7+3*s),(5000,-11+4*s),(14000,-25+6*s)])(h)+dying(tt,0,.0035 if not s else .0014,(.62 if t else 1)*(1+.3*w)*fall_at(h,[(32,.3),(120,.2),(400,.1),(1500,.05),(14000,.025)])),.35,40,.4)
    # the air going away: its hump slides down as it gets far, its top is lost on the way, eddies tear at it
    c0=(700*q**.6)*(1+.35*s)
    def go(h,tt):
        d=far(tt); c=np.maximum(95*q,c0*d**-.62); x=np.log2(h/c); return -(np.where(x>0,3.6-.4*s,4.2)*np.abs(x)**1.15)-(29 if not w else 26)*np.log10(d)-np.maximum(0,np.log2(h/900))*1.9*np.log10(d)*2-(tt*max(0,math.log2(h/300))*(16 if t else 9))+20*np.log10(np.clip(tt/(.030 if w else .022),1e-4,1))
    air=paint(n,r,go,.85,24*fast**.5,.6,.5,lag=.02)
    eddy=np.zeros(n)
    y=unit(push)*(1.05+.2*w+.3*s)+unit(air)*(.85+.1*s)+shock(n,0,(7. if w else 4.6),r,.00025 if not s else .0001)*(1.0+.6*s+.4*t)
    if s: # grit carried with it
        tm=np.sort(.004+r.exponential(.055,34)); tm=tm[tm<.5]; g=ticks(n,r,tm,power(r,len(tm),1.2,.05)*.5/far(tm)**.7,900,4200,1.); y+=g/np.abs(g).max()*.75
    if w: y+=unit(low(n,r,95,46,.03,.3,.5))*.6
    return finish(small(y,-16,"close",.3),4+w,14,30,.4)
# -------------------------------------------------------------------------------------------------- thunderbolt
def bolt(r,w=0,s=0,t=0):
    long=2.3+.5*w if not t else 1.4; n=N(long); q=2**(-.4*w); a=0.
    # the crack: shock fronts from a few places at once, the air between them shredded
    k=5+5*s; tm=np.concatenate([[0],np.sort(r.exponential(.006 if not s else .009,k))]); front=np.zeros(n)
    for i,x in enumerate(tm): front+=shock(n,x,r.uniform(1.6,5.5),r,.00005,.4)*(1 if i==0 else r.uniform(.3,.85))*r.choice((1,1,-1))
    cr=np.zeros(n); at=0.
    for i in range(3+2*s+(-1)*t):  # it tears on: more cracks after the first, uneven, each its own size and colour
        at+=r.uniform(.018,.055); g=db(-r.uniform(3,9)); m=min(n-N(at),N(.09)); h0=r.uniform(500,2600); z=paint(m,r,lambda h,tt:-abs(math.log2(h/h0))*3.2+dying(tt,0,.0004,fall_at(h,[(32,.12),(1000,.07),(14000,.025)])),.5,160,.5); cr[N(at):N(at)+m]+=z/np.abs(z).max()*g; front+=shock(n,at,r.uniform(1.5,4),r,.00005,.4)*g*.8
    hi=paint(n,r,lambda h,tt:shape([(32,-16),(200,-4),(500,0),(1200,0),(3000,2+1*s),(7000,0+2*s),(14000,-5+3*s)])(h)+dying(tt,0,.0004,(.7 if t else 1)*(1+.25*s)*fall_at(h,[(32,.4),(300,.3),(1000,.19),(4000,.1),(14000,.05)])),.6,120,.55,.35)
    # the blow under it: a big low push that overloads, wavering, never a clean tone
    blow=paint(n,r,lambda h,tt:shape([(32,1+3*w),(48*q,6),(80*q,6),(150*q,3),(300,0),(800,-8),(3000,-30),(14000,-60)])(h)+dying(tt,0,.0035,(.75 if t else 1)*(1+.4*w)*fall_at(h,[(32,1.5),(60,1.2),(150,.75),(500,.4),(14000,.15)])),.38,9,.5)
    sub=low(n,r,132*q,41*q,.035,(1.0 if not t else .42)*(1+.4*w),.45); fist=low(n,r,105,52,.016,.22,.1); core=dsp.saturate(unit(fist)*(1.5+.3*w)+unit(blow)+unit(sub)*(1.5+.3*w),13)
    # it comes back from the land: each answer later, darker and more smeared
    back=np.zeros(n); at=.09; g=.55
    if not t:
        src=dsp.saturate(hi/np.abs(hi).max()+.45*blow/np.abs(blow).max(),6)
        while at<long*.62:
            ir=r.normal(size=N(.05+at*.35))*np.exp(-np.arange(N(.05+at*.35))/RATE/(.02+at*.13)); z=dsp.equalise(dsp.convolve(src,ir),[{"type":"low","hz":max(130.,1500*math.exp(-at*3.6)),"q":.6}]); z/=np.sqrt(np.mean(z[:N(.3)]**2))
            back[N(at):]+=z[:n-N(at)]*g; g*=r.uniform(.6,.95); at+=r.uniform(.07,.2)
    for a_,g_ in ((r.uniform(.16,.26),-7),(r.uniform(.32,.48),-11)):  # it claps again, further along
        m=n-N(a_); z=paint(m,r,lambda h,tt:shape([(32,-14),(200,0),(900,0),(2500,-8),(14000,-30)])(h)+dying(tt,0,.004,fall_at(h,[(32,.5),(300,.3),(2000,.12),(14000,.05)])),.6,60,.5); back[N(a_):]+=unit(z)*db(g_)*(3.2 if t else 2.6)
    back=dsp.equalise(back,[{"type":"high","hz":120,"q":.6}]*2)
    st=struck.debris({"material":"stone","pitch":{"from":150*q,"to":1100},"count":26+30*s+10*w,"over":long*.42,"hardness":.6,"bunch":1.5},n,1,1,r)
    tk=np.sort(.03+r.exponential(.16 if not t else .06,30+50*s)); tk=tk[tk<long*.8]; dirt=ticks(n,r,tk,power(r,len(tk),1.1,.05)*np.exp(-tk/.3),500,5000,.9)
    y=front/np.abs(front).max()*(3.2+1.3*s+.2*t)+cr*(3.2+.8*s)+unit(hi)*(1.25+.3*s-.1*w+.35*t)+unit(core)*(1.45+.45*w)+back/np.sqrt(np.mean(back[:N(.6)]**2))*(.30+.06*w)+unit(st)*.3+dirt/np.abs(dirt).max()*(.35+.5*s)
    y=dsp.compress(y,-1,2.2,.006,.12)
    return finish(small(y,-15,"open",1.3 if not t else .6),8,13,27,.4)
def jet(r,w=0,s=0,t=0):
    """A jet of gas set alight: it leaks, takes with a bang, and burns in chugs, each blowing itself nearly out."""
    long=1.5 if w else 1.15; n=N(long); q=2**(-.4*w); on=r.uniform(.05,.075); at=on; ch=[]
    while at<long*.8:
        u=(at-on)/long; ch.append((at,math.exp(.35*r.normal())*(1.15 if not ch else 1)*math.exp(-u*(2.6 if w else 3.4)))); at+=r.uniform(.6,1.5)*(.050 if w else .026)*(1+1.8*u)
    ch=np.array(ch); per=.050 if w else .026
    def e(tt,h):
        y=np.zeros_like(tt); k=.0016+.004*(h<200); fall=per*(.75 if h<300 else .5 if h<2000 else .36)
        for a,g in ch: u=tt-a; y=np.maximum(y,np.where(u>0,g*(1-np.exp(-np.maximum(u,0)/k))*np.exp(-np.maximum(u,0)/fall),0))
        return y+.05*np.where(tt>on,np.exp(-np.maximum(tt-on,0)/(long*.2)),0)
    col=shape([(32,-12),(60*q,-3),(120*q,1),(240*q,1),(500,1),(1100,1+s),(2400,2+w+2*s),(5000,-2+3*s),(10000,-10+5*s),(14000,-24+6*s)])
    flame=paint(n,r,lambda h,tt:col(h)+20*np.log10(e(tt,h)+1e-4)*(1+.25*max(0,math.log2(h/300))/3)-np.maximum(0,tt-on)*max(0,math.log2(h/250))*2.6,.55,45,.45,.4)
    leak=paint(n,r,lambda h,tt:shape([(32,-60),(400,-22),(1500,-4),(4000,0),(9000,-4),(14000,-9)])(h)+np.where(tt<on,20*np.log10(np.clip(tt/on,1e-4,1))*1.2,-1500*np.maximum(tt-on,0)),.3,60,.3)
    take=paint(n,r,lambda h,tt:shape([(32,-5),(62*q,4),(130*q,4),(300,0),(900,-3),(3000,-7+3*s),(14000,-18+4*s)])(h)+dying(tt,on,.0022,(1+.4*w)*fall_at(h,[(32,.4),(120,.26),(500,.14),(3000,.07),(14000,.03)])),.35,60,.4)
    y=unit(leak)*(.13+.08*s)+unit(take)*(1.1-.2*s)+unit(flame)*(1.05+.35*s)+shock(n,on,6.5 if w else 4,r)*(1.3+.5*s)
    if w: y+=unit(low(n,r,100,46,.03,.4,.4,on))*.7
    return finish(small(y,-15,"close",.25),6,14,30,.35)
def blast(r,w=0,s=0,t=0):
    """The staff goes off like a gun: a shock, its bounces off floor and wall, hot gas after it, the wood kicking in the hand."""
    n=N(.8 if w else .55); q=2**(-.55*w); y=np.zeros(n); y+=shock(n,0,(9. if w else 3.6)*r.uniform(.9,1.1),r,.00004 if s else .00008,.25)*(3.2 if s else 2.7)
    for at,g,cut in ((.0018,.4,9000),(.0062*r.uniform(.8,1.25),-.55,6000),(.0135*r.uniform(.8,1.25),.36,3800),(.025*r.uniform(.8,1.25),-.26,2500),(.047*r.uniform(.8,1.25),.17,1500)):
        y+=dsp.equalise(shock(n,at,(10 if w else 5)*r.uniform(.9,1.4),r,.0001,.4),[{"type":"low","hz":cut,"q":.6}])*g*2.4
    gas=paint(n,r,lambda h,tt:shape([(32,-9),(75*q,2),(150*q,4),(320*q,4),(800,5+w),(2000,4+2*s+w),(5000,1+4*s+w),(14000,-10+6*s)])(h)+dying(tt,0,.0008,(1+.45*w)*fall_at(h,[(32,.3),(120,.2),(400,.12),(1500,.07),(5000,.04),(14000,.022)])),.45,90,.4,.3)
    # the hot gas tears off after the ball of air: a rough breath sliding down
    tear=paint(n,r,lambda h,tt:-4.2*np.abs(np.log2(h/np.clip(1500*q*np.exp(-tt/.07)+190*q,60,5000)))**1.2+dying(tt,.004,.012,.42 if w else .26),.9,70,.6,.5)
    ex=np.zeros(n); m=N(.0009); ex[:m]=np.hanning(m); staff=dsp.convolve(ex,struck.strike("wood",r.uniform(165,195)*q,.85,.3,n,r))
    # the crack itself: a few milliseconds of the whole air torn at once
    ck=paint(n,r,lambda h,tt:shape([(32,-40),(500,-10),(1800,0),(5000,2),(14000,-2)])(h)+dying(tt,0,.0002,.05 if s else .07),.4,300,.5); y+=ck/np.abs(ck).max()*(4.6 if s else 2.6)
    y+=unit(gas)*1.5+unit(tear)*(.5+.15*s)+unit(staff)*(.5-.1*w)+unit(low(n,r,150*q,58*q,.012,.2+.14*w,.2))*(.5+.2*w-.2*s)
    if s: y+=sum(shock(n,a,1.2,r,.00004,.6)*g for a,g in zip(np.sort(r.uniform(.002,.03,6)),r.uniform(.4,1.1,6)))*1.3
    return finish(small(y,-14,"close",.35),6,15,32,.4)
KIND={"r":{},"w":{"w":1},"s":{"s":1},"t":{"t":1}}
def variants(name,kind,c=5): return [globals()[name](dsp.dice("r3",name,kind,i),**KIND[kind]) for i in range(c)]
import fx2_v2 as repl2
def picked(name,c=5): return repl2.many({"jet":"fire_a","blast":"cast_a"}[name],c) if name in("jet","blast") else old2.many({"fire":"fire_a","hit":"hit_a","cast":"cast_a","bolt":"bolt_b"}[name],c)
def report(x):
    """Per band: level against the loudest band, ms to its peak, ms to fall 20 dB, and how bumpy its fall is."""
    f=[40,80,160,320,640,1280,2560,5120,10000]; rows=[]
    for h in f:
        y=dsp.equalise(x,[{"type":"band","hz":h,"q":1.4}]*2); c=analyse.level_curve(y); i=int(np.argmax(c)); u=np.nonzero(c[i:]<.1*c[i])[0]; d=20*np.log10(c[i:i+int(u[0]) if len(u) else None]+1e-9)
        res=np.std(d-np.polyval(np.polyfit(np.arange(len(d)),d,1),np.arange(len(d)))) if len(d)>4 else 0
        rows.append((h,20*math.log10(c[i]+1e-9),i,int(u[0]) if len(u) else len(c)-i,round(float(res),1)))
    top=max(q[1] for q in rows); return "  ".join(f"{h}Hz {l-top:.0f}dB pk{i} f20:{d} b{b}" for h,l,i,d,b in rows)
def job(a):
    import warnings; warnings.simplefilter('error',RuntimeWarning); nm,k=a; v=picked(nm) if k=="old" else variants(nm,k); return nm,k,[even(x,-21) for x in v]
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    import pickle,pathlib
    J=[(nm,k) for nm in (sys.argv[1:] or ["fire","jet","hit","cast","blast","bolt"]) for k in("old","w","s","t")]
    out={}
    with ProcessPoolExecutor(4) as p:
        for nm,k,v in p.map(job,J):
            pickle.dump(v,open(f"r3_{nm}_{k}.pkl","wb")); m=analyse.measure(v[0]); print(f"{nm}_{k}",' '.join(f"{q}={m[q]:.0f}" for q in ('centroid','median','peak','crest','top','attack_ms','fall20_ms'))); print("   ",report(v[0]))
            out.setdefault(nm,[]).append(np.concatenate([np.concatenate([x,np.zeros(4000)]) for x in v[:3]]))
    for nm,l in out.items():
        for i,x in enumerate(l): analyse.picture(x,pathlib.Path(f"p{i}.png"),420,300)
        os.system(f"ffmpeg -v error -y -i p0.png -i p1.png -i p2.png -i p3.png -filter_complex hstack=4 r3_{nm}.png")
