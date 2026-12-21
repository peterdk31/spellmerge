"""Three cellos: A a simulated bow and string, B a player built harmonic by harmonic, C a far section (blurred harmonics)."""
from friction import *
import math
from acoustic import lines,meter,space,analyse
RATE=dsp.RATE; CTRL=128  # at FS for A; seconds-based elsewhere
TUNE="mp < D3:1.5 E3:0.5 F3:1 A3:1 | > G3:3 F3:0.5 G3:0.5 mp | < F3:1.5 G3:0.5 A3:1 C4:1 | mf Bb3:1 A3:3 | f D4:2 > C4:1 Bb3:1 | mf A3:2 > F3:2 | mp G3:1.5 F3:0.5 E3:1 C#3:1 | D3:4 p"
def notes_of(line,tempo=66,beats=4):
    w,b=lines.parse(line,beats,"x"); c=lines.Clock([(b,tempo)],0.05,16)
    return lines.voices(w),c
def smooth(points,t,width):
    out=np.full(len(t),points[0][1],float)
    for (at,v),(_,p),w in zip(points[1:],points[:-1],width[1:]):
        u=np.clip((t-at)/w+.5,0,1); out+=(v-p)*u*u*(3-2*u)
    return out
S=lambda u:(lambda u:u*u*(3-2*u))(np.clip(u,0,1))
def wander(n,hz,rate,r): return dsp.wander(n,hz*RATE/rate,r)
class Hand:
    """One player's hands through a phrase: pitch (semitones), bow speed, pressure; at `rate` control points a second."""
    def __init__(s,notes,secs,rate,name,detune=4,loose=.018,vib=17,slur=2):
        r=dsp.dice(name); n=int(secs*rate); t=np.arange(n)/rate; s.t=t
        t0=[x.start+float(r.normal(0,loose)) for x in notes]
        semi=[12*math.log2(x.hz)+r.normal(0,detune)/100 for x in notes]
        w=[.03]+[.028+.008*abs(b-a)+abs(r.normal(0,.012)) for a,b in zip(semi,semi[1:])]
        p=smooth(list(zip(t0,semi)),t,w)
        end=notes[-1].start+notes[-1].seconds
        depth=np.zeros(n); rate_v=np.full(n,5.2); level=np.zeros(n); bow=np.zeros(n); scoop=np.zeros(n)
        stroke=[k for k,x in enumerate(notes) if k==0 or x.touch!="legato" or x.start-(notes[k-1].start+notes[k-1].seconds)>.01]
        # a new bow every so many seconds inside a slur too
        last=t0[0]
        for k in range(1,len(notes)):
            if k not in stroke and t0[k]-last>1.6+r.uniform(0,.8): stroke.append(k)
            if k in stroke: last=t0[k]
        stroke=sorted(set(stroke)); s.strokes=[t0[k] for k in stroke]
        for k,x in enumerate(notes):
            a=t0[k]; b=t0[k+1] if k+1<len(notes) else end; m=(t>=a)&(t<b); u=(t-a)
            wait=float(r.uniform(.12,.3)) if x.seconds>.7 else .08
            top=float(r.uniform(.75,1.2))*(0.55+.7*x.level)*(1 if x.seconds>.5 else .45)
            arch=S((u-wait)/float(r.uniform(.35,.7)))*(1-.35*S((u-(b-a)*.8)/((b-a)*.2+1e-6)))
            depth[m]=(top*arch)[m]; rate_v[m]=(5.0+.35*r.normal()+.7*np.clip(u/2.5,0,1)*r.uniform(.4,1.3))[m]
            lev=x.level+(x.level_end-x.level)*np.clip(u/(b-a),0,1)
            # each note has its own small swell, never flat
            lev=lev*(1+.13*np.sin(np.pi*np.clip(u/(b-a),0,1)**r.uniform(.6,1.5)))
            level[m]=lev[m]
        k=max(3,int(.05*rate)); ker=np.hanning(k+2)[1:-1]; ker/=ker.sum()
        f=lambda x:np.convolve(np.pad(x,(k,k),'edge'),ker,'same')[k:-k]
        depth=f(depth); level=f(level); rate_v=f(rate_v)
        level[t<t0[0]]=level[np.searchsorted(t,t0[0]+.03)]
        ph=np.cumsum(rate_v*(1+.10*wander(n,1.1,rate,r)))/rate+r.uniform()
        shake=np.sin(2*np.pi*ph)+.13*np.sin(4*np.pi*ph+.7)
        s.vib=depth*shake
        p=p+vib/100*depth*(1+.3*wander(n,.9,rate,r))*(shake-.25)
        p=p+.03*wander(n,2.2,rate,r)+.012*wander(n,17,rate,r)
        first=t0[0]; p=p-.35*np.exp(-np.maximum(t-first,0)/.035)*(t>first-.02)*r.uniform(.2,1)
        s.semi=p; s.level=level*(1+.06*wander(n,2.5,rate,r)); s.first=first; s.end=end; s.r=r
        # the bow: speed falls to nothing and turns at each stroke
        sign=1; env=S((t-first)/r.uniform(.05,.09)); side=np.ones(n)
        for at in s.strokes[1:]:
            tw=float(r.uniform(.028,.05)); sign=-sign
            env=env*np.where(True,np.clip(np.abs((t-at))/tw,0,1)**.8,1); side=np.where(t>=at,sign,side)
        rel=.10; env=env*np.where(t>end-.02,np.exp(-(np.maximum(t-end+.02,0))/rel*2.2),1)
        s.bow=env*side; s.grip=env
def modal(points,seed,density=38,q=(12,30),n=8192,fixed=()):
    """A wooden body: a sum of its own ringing modes under a curve (Hz, dB): peaks and dips that stay put."""
    r=dsp.dice("wood",seed); t=np.arange(n)/RATE; out=np.zeros(n); f=points[0][0]; modes=list(fixed)
    while f<points[-1][0]:
        f+=density*(1+f/2500)*r.uniform(.4,1.6)
        g=np.interp(math.log2(f),[math.log2(p[0]) for p in points],[p[1] for p in points])
        modes.append((f,g+r.normal(0,2.5),r.uniform(*q)))
    for f,g,Q in modes:
        a=np.pi*f/Q; out+=dsp.db(g)*a/np.pi/60*np.sin(2*np.pi*f*t+r.uniform(0,2*np.pi))*np.exp(-a*t)
    return out
CELLO=[(120,-13),(180,-9),(260,-4),(420,0),(700,0),(1000,-3),(1500,-4),(2200,-3),(3000,-9),(4500,-22),(8000,-40)]
FIXED=[(98,-7,8),(178,-6,10),(206,-7,12),(62,-20,6)]
def body_c(seed): return modal(CELLO,seed,fixed=FIXED)
def expand(x,n,step): return np.interp(np.arange(n)/step,np.arange(len(x)),x)
def simulate(hands,secs,beta=.1):
    """Every player's string at once."""
    n=int(secs*FS); V=len(hands); hz=np.empty((V,n)); vel=np.empty((V,n)); fo=np.empty((V,n)); nz=np.empty((V,n)); B=[]
    for v,h in enumerate(hands):
        st=FS/500; r=h.r
        hz[v]=440*2**((expand(h.semi,n,st)-69-(12*math.log2(440)-69))/12)
        lv=expand(h.level,n,st); low=np.clip(np.log2(hz[v]/110),-1,1.5)
        vel[v]=expand(h.bow,n,st)*(.034+.022*lv)*(1+.05*wander(n,30,FS,r))
        # pressure: more when loud, a dig at each new bow
        dig=sum(np.exp(-np.maximum(np.arange(n)/FS-a,0)/.05)*(np.arange(n)/FS>a-.01) for a in h.strokes)
        fo[v]=(2.9+1.6*lv+.5*low)*(1+.35*dig)*(1+.10*wander(n,9,FS,r))
        nz[v]=r.normal(0,1,n)*(.22+.3*dig)
        B.append(beta*r.uniform(.9,1.15))
    x=bowed(hz,vel,fo,np.array(B),nz,3.6,.95)
    out=np.empty((V,n//OVER))
    for v,h in enumerate(hands):
        y=np.fft.irfft(np.fft.rfft(x[v],n)[:n//OVER//2+1],n//OVER)
        m=n//OVER; lv=expand(h.level,m,RATE/500)
        # louder and brighter together: the bow's own speed says little, so the level opens a tilt
        dark=dsp.equalise(y,[{"type":"low","hz":900,"q":.6}])
        op=np.clip((lv-.2)/.8,0,1)
        out[v]=(dark*(1-op)+y*op)*(.25+lv**1.3)
    return out
def cello_a(line,secs,name="A",**k):
    vs,c=notes_of(line,**k); nt=lines.timed(vs[0],c,110.); nt=[x.moved(.15) for x in nt]
    h=Hand(nt,secs,500,name); return dsp.convolve(simulate([h],secs)[0],body_c("solo"))
def cello_b(line,secs,name="B",**k):
    vs,c=notes_of(line,**k); nt=[x.moved(.15) for x in lines.timed(vs[0],c,110.)]
    h=Hand(nt,secs,500,name); r=h.r; n=int(secs*RATE); m=len(h.t)
    ir=body_c("solo-b"); H=np.abs(np.fft.rfft(ir,65536)); fq=np.fft.rfftfreq(65536,1/RATE)
    f0=2.0**(h.semi/12); phase=np.cumsum(expand(f0,n,RATE/500))/RATE; out=np.zeros(n); lv=np.clip(h.level,0,1.1)
    for k_ in range(1,46):
        fk=f0*k_; 
        src=-20*math.log10(k_)-(1-lv)*3.2*math.log2(k_)-.9*np.maximum(k_-14,0)*(1.2-lv)
        slip=3.0*np.abs(np.sin(np.pi*k_*(.105+.02*wander(m,.8,500,r))))-2  # where the bow is on the string, never still
        jit=wander(m,6,500,r)*(1.2+.12*k_)+wander(m,28,500,r)*(.5+.12*k_)
        amp=dsp.db(1)**0*10**((src+slip+jit)/20)*np.interp(fk,fq,H)*(fk<RATE*.42)
        late=.012*r.uniform(0,1)*k_**.5+.02
        on=np.convolve(h.grip**(1+.05*k_),np.hanning(int(late*500)*2+3)/np.hanning(int(late*500)*2+3).sum(),'same')
        out+=expand(amp*on*(.15+lv**1.6),n,RATE/500)*np.sin(2*np.pi*k_*phase+r.uniform(0,6.28)+expand(.25*wander(m,12,500,r)*k_**.4,n,RATE/500))
    # hair on string: noise let through once a cycle, coloured by the same body
    fr=phase%1; sync=np.exp(-fr*5); dig=sum(np.exp(-np.maximum(np.arange(n)/RATE-a,0)/.045)*(np.arange(n)/RATE>a-.02) for a in h.strokes)
    g=expand(h.grip*(.3+lv),n,RATE/500)
    noise=dsp.convolve(dsp.equalise(r.normal(size=n)*sync*g*(1+2.2*dig),[{"type":"high","hz":260},{"type":"low","hz":3800,"q":.5}]),ir)
    out/=np.abs(out).max(); noise/=np.sqrt(np.mean(noise**2)); return out+noise*np.sqrt(np.mean(out**2))*dsp.db(-23)
def blurred(hz,secs,amp_of,width_cents,r,even=0.0,top=9000):
    """A note sung or bowed by many at once: each harmonic a narrow band of noise, wider the higher it is (stereo)."""
    n=dsp.fast_size(int(secs*RATE)); out=[]
    f=np.arange(n//2+1)*RATE/n
    mag=np.zeros(n//2+1)
    for k in range(1,int(top/hz)+1):
        c=hz*k; bw=(2**(width_cents/1200)-1)*c+.6
        lo,hi=int((c-5*bw)*n/RATE),int((c+5*bw)*n/RATE)+2
        x=f[max(0,lo):hi]; mag[max(0,lo):hi]+=np.exp(-.5*((x-c)/bw)**2)/math.sqrt(bw)*amp_of(c,k)
    for ch in (0,1):
        out.append(np.fft.irfft(mag*np.exp(2j*np.pi*r.uniform(size=n//2+1)),n)*n)
    return np.stack(out,1)[:int(secs*RATE)]
def cello_c(line,secs,name="C",**k):
    vs,c=notes_of(line,**k); out=np.zeros((int(secs*RATE),2)); r=dsp.dice(name)
    pts=[(p,g) for p,g in [(60,-8),(98,0),(180,2),(300,0),(500,-1),(800,-6),(1200,-14),(2000,-22),(3500,-38),(8000,-70)]]
    amp=lambda f,k_:dsp.db(np.interp(math.log2(max(f,61)),[math.log2(p) for p,_ in pts],[g for _,g in pts]))*k_**-.75
    for voice,oct_,g in ((vs[0],1,1.0),(vs[0],.5,.55)):
        for x in lines.timed(voice,c,110.):
            L=x.seconds+1.1; y=blurred(x.hz*oct_,L,amp,11,r); y/=np.sqrt(np.mean(y**2)); t=np.arange(len(y))/RATE
            e=S(t/min(.32,x.seconds*.5))*np.exp(-np.maximum(t-x.seconds+.05,0)/.22)*(x.level**1.2+(x.level_end**1.2-x.level**1.2)*np.clip(t/x.seconds,0,1))
            e=e*(1+.10*dsp.wander(len(y),4.5,r)); s=int((x.start+.1)*RATE); y=(y*e[:,None])[:max(0,len(out)-s)]; out[s:s+len(y)]+=y*g
    return out*.6+space.wet(out,"hall",2.8)*1.3
def show(name,x):
    m=analyse.measure(x); print(name,' '.join(f"{k}={v:.1f}" for k,v in m.items() if k!='seconds'))
    analyse.picture(x,__import__('pathlib').Path(f"{name}.png"),1100,360)
if __name__=='__main__':
    import time
    T=31.;import sys;W=sys.argv[1:] or ['cello_a','cello_b','cello_c']
    for n_,f in (("cello_a",cello_a),("cello_b",cello_b),("cello_c",cello_c)):
        if n_ not in W: continue
        t0=time.time(); x=f(TUNE,T); np.save(n_+'.npy',x); show(n_,x); print(round(time.time()-t0,1),'s')
