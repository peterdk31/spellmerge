"""Round 12: sharp and light. One clear event a sound: a clean front, a light body, a short tail."""
import sys; sys.path.insert(0,'/home/user/spellmerge/tools')
import numpy as np
from acoustic import dsp,space,fire
from acoustic.dsp import RATE
N=lambda s:int(s*RATE); db=lambda v:10**(v/20); T=lambda n:np.arange(n)/RATE
CF=80*2**(np.arange(0,31)*.25)                       # quarter-octave bands, 80 Hz to 14.5 kHz
def bands(n,r):
    m=n+4096; W=np.fft.rfft(r.normal(size=m)); f=np.maximum(np.fft.rfftfreq(m,1/RATE),1); L=np.log2(f)
    B=np.stack([np.fft.irfft(W*np.exp(-((L-np.log2(c))/.16)**2),m)[2048:2048+n] for c in CF]); return B/np.sqrt((B**2).mean(1))[:,None]
def env(n,at,up,down,p=1.):                          # rises over `up` (smooth), falls by e every `down`
    t=T(n)-at; u=np.clip(t/up,0,1); return np.where(t<up,u*u*(3-2*u),np.exp(-(np.maximum(t-up,0)/down)**p))*(t>0)
def rush(n,r,fc,wide,level):                         # air going by: a hump of noise whose colour moves (fc: Hz over time)
    B=bands(n,r); d=(np.log2(CF)[:,None]-np.log2(fc*.5)[None]); d=np.where(d<0,d/(wide*1.5),d/(wide*1.15)); G=np.exp(-d*d); return (B*G).sum(0)*level/np.sqrt((G*G).sum(0))
def modes(n,at,hz,lv,t60,r,front=.00015):            # a thing struck: its own partials, each dying alone
    t=T(n)-at; x=np.zeros(n)
    for h,l,d in zip(hz,lv,t60): x+=l*np.sin(2*np.pi*h*np.maximum(t,0)+r.uniform(0,.4))*np.exp(-6.9*np.maximum(t,0)/d)
    return x*np.clip(t/front,0,1)*(t>0)
def crack(n,at,r,lo=1500.,hi=7000.,ms=3.):           # the front itself: one clean break, no grains
    t=T(n)-at; x=dsp.equalise(r.normal(size=n)*(t>0)*np.exp(-np.maximum(t,0)*1000/(ms*1.8)),[{"type":"high","hz":lo},{"type":"low","hz":hi}])
    w=.00009; s=np.maximum(t,0)/w; k=s*np.exp(1-s)-.45*(s/2.4)*np.exp(1-s/2.4); return x/np.abs(x).max()*.8+k*.8
def knock(n,at,hz,ms,r):                             # a light body: a handful of close, quickly damped modes
    q=np.array([1,1.52,2.17,2.9])*r.uniform(.97,1.03,4); return modes(n,at,hz*q,[1,.55,.3,.16],np.array([1,.8,.6,.45])*ms*.001*5.5,r,.0006)
def flame(n,r,low=140.,tilt=-2.6,flut=1.,rate=11.):  # burning gas: every band flickers partly by itself; tilt dB an octave
    B=bands(n,r); g=dsp.wander(n,rate,r); out=np.zeros(n)
    for i,c in enumerate(CF):
        o=np.log2(c/500); own=dsp.wander(n,rate*(1+.35*max(o,0)),r); e=np.exp(flut*(.75*g+.65*own)); l=db(tilt*max(o,-1.5)-(18*max(np.log2(low/c),0)))
        out+=B[i]*e*l
    return out/np.sqrt((out**2).mean())
def fin(x,sec=.12,mix=-17.,lowcut=70.):              # a breath of near room, nothing below what it needs
    x=np.concatenate([x,np.zeros(N(.06))]); x=dsp.equalise(x,[{"type":"high","hz":lowcut}]); w=space.wet(x,"close",sec); x=x/np.sqrt((x**2).sum()); w=w/np.sqrt((w**2).sum()+1e-12); y=x+w*db(mix)
    k=N(.02); y[-k:]*=np.linspace(1,0,k); return y/np.abs(y).max()
glide=lambda n,pts:2**np.interp(T(n),[p[0] for p in pts],[np.log2(p[1]) for p in pts])
# --- dash
def dash1(r): n=N(.2); return fin(rush(n,r,glide(n,((0,4200),(.008,5800),(.07,4000),(.16,2000))),.75,env(n,0,.005,.034))+.12*knock(n,0,210,18,r)+.3*crack(n,0,r,1800,8000,1.5))
def dash2(r): n=N(.2); return fin(.9*crack(n,.0,r,1800,9000,2.)+.75*rush(n,r,glide(n,((0,5200),(.05,3000),(.12,1500))),.6,env(n,.001,.003,.028))+.25*knock(n,0,260,14,r))
def dash3(r):                                        # the burst first, at once; then the air zips away, rising and quieter
    n=N(.24); a=rush(n,r,glide(n,((0,5600),(.03,3400),(.07,2400))),.7,env(n,0,.002,.014)); b=rush(n,r,glide(n,((0,3000),(.05,5600),(.12,7600))),.5,env(n,.022,.016,.022)); return fin(a+.42*b+.5*crack(n,0,r,1800,9000,2.))
# --- coin: a thin free disc, its partials in pairs
DISC=np.array([1,1.73,2.33,3.91,4.11,6.3])
def disc(n,at,f0,t60,lv,r,hard=1.):
    x=np.zeros(n)
    for q,a in zip(DISC,(1,.6,.75,.36,.3,.12)):
        h=f0*q*r.uniform(.985,1.015)
        if h<15000:
            for s in (1,1+r.uniform(.002,.006)): x+=modes(n,at,[h],[a*r.uniform(.6,1.1)*hard**(np.log2(q))],[t60*q**-.55*r.uniform(.8,1.15)],r,.00008)
    return lv*(x+.5*crack(n,at,r,3500,12000,.6))
def coin1(r): n=N(.6); f=2150*r.uniform(.96,1.05); return fin(disc(n,0,f,.5,1,r)+disc(n,.085,f*1.004,.36,.5,r)+disc(n,.138,f*.998,.3,.24,r),mix=-22,lowcut=300)
def coin2(r): n=N(.55); f=1850*r.uniform(.96,1.05); return fin(disc(n,0,f*1.36,.3,1.1,r)+disc(n,.052,f,.42,1,r)+disc(n,.056,f*1.36,.3,.35,r),mix=-22,lowcut=300)
def coin3(r):
    n=N(.6); f=2350*r.uniform(.96,1.05); x=np.zeros(n); at=0.; g=.095; l=1.
    for i in range(6): x+=disc(n,at,f*r.choice((1,1.19,.9)) if i<3 else f,.26,l,r,.9); at+=g; g*=.72; l*=.68
    return fin(x,mix=-22,lowcut=300)
# --- basic cast
def cast1(r): n=N(.12); return fin(.8*crack(n,0,r,1600,8000,2.)+.55*rush(n,r,glide(n,((0,3400),(.06,1500))),.8,env(n,0,.0015,.016))+.4*knock(n,0,330,12,r),.1)
def cast2(r): n=N(.14); return fin(rush(n,r,glide(n,((0,1800),(.02,4400),(.09,2400))),.65,env(n,0,.007,.02))+.15*crack(n,.004,r,2500,9000,1.),.1)
def cast3(r): n=N(.14); return fin(modes(n,0,np.array([880,1430,2350,3720])*r.uniform(.97,1.03),[.8,1,.7,.4],[.05,.045,.03,.02],r)+.6*crack(n,0,r,2000,9000,1.)+.3*rush(n,r,glide(n,((0,3000),(.1,1800))),.7,env(n,.002,.004,.022)),.1)
# --- basic hit
def hit1(r): n=N(.12); return fin(crack(n,0,r,1300,8000,4.)+.65*knock(n,.0003,240,14,r),.08)
def hit2(r): n=N(.12); return fin(modes(n,0,np.array([520,1190,2080,3350])*r.uniform(.96,1.04),[.9,.9,.8,.6],[.07,.06,.045,.03],r)+.8*crack(n,0,r,1800,9000,1.5),.08)
def hit3(r): n=N(.12); return fin(1.*crack(n,0,r,900,5500,6.)+.35*crack(n,.011,r,1800,8000,3.)+.9*knock(n,0,175,16,r),.08)
# --- Bolt
def bcast1(r): n=N(.22); return fin(crack(n,0,r,1400,8000,3.)+.5*knock(n,0,230,20,r)+.55*rush(n,r,glide(n,((0,4600),(.06,3000),(.16,1500))),.6,env(n,.002,.004,.036)))
def bcast2(r): n=N(.26); f=196*r.uniform(.97,1.03); return fin(modes(n,0,f*np.array([1,2.01,3.03,4.07,5.13,7.3,9.6]),[.5,.7,.6,.5,.45,.35,.3],[.11,.1,.08,.065,.05,.035,.025],r)+.8*crack(n,0,r,2000,9000,1.2)+.5*rush(n,r,glide(n,((0,3800),(.12,1900))),.6,env(n,.004,.006,.03)))
def bcast3(r): n=N(.2); return fin(1.1*crack(n,0,r,1800,9000,3.)+.75*rush(n,r,glide(n,((0,6400),(.05,3800),(.14,1900))),.65,env(n,0,.003,.032))+.35*knock(n,0,280,14,r))
def bhit1(r): n=N(.16); return fin(1.3*crack(n,0,r,1200,8000,6.)+.62*knock(n,.0003,215,18,r))
def bhit2(r): n=N(.18); return fin(modes(n,0,np.array([410,930,1660,2750,4100])*r.uniform(.96,1.04),[.8,.9,.9,.75,.5],[.075,.065,.055,.04,.028],r)+1.2*crack(n,0,r,1800,9000,3.)+.3*knock(n,0,160,18,r))
def bhit3(r): n=N(.2); return fin(1.4*crack(n,0,r,1500,9000,4.)+.6*knock(n,0,230,18,r)+.3*rush(n,r,glide(n,((0,5600),(.04,3400),(.15,1500))),.6,env(n,.001,.004,.026)))   # a knock, and the rest flies on
# --- an enemy's death
def death1(r): n=N(.42); return fin(1.6*crack(n,0,r,1100,8000,7.)+.9*knock(n,0,160,26,r)+.42*rush(n,r,glide(n,((0,3600),(.1,2400),(.35,1000))),.9,env(n,.012,.03,.085)),.25,-15)
def death2(r): n=N(.5); return fin(1.6*crack(n,0,r,1400,9000,5.)+.7*knock(n,0,190,22,r)+.2*rush(n,r,glide(n,((0,1800),(.1,4200),(.35,9000))),.6,env(n,.01,.07,.07)),.3,-14)
def death3(r): n=N(.42); return fin(1.5*crack(n,0,r,1300,8000,6.)+.6*knock(n,0,185,22,r)+sum(l*(modes(n,a,np.array([620,1340,2450])*q,[.8,.7,.5],[.05,.04,.028],r)+.6*crack(n,a,r,2000,9000,1.5)) for a,l,q in ((.095,.5,1.),(.17,.3,1.35))),.25,-15)
# --- fire: A a flame that catches, B a few clean snaps, C a sear
def snap(n,at,r,lv=1.,hz=1900.): return lv*(crack(n,at,r,1500,9000,1.8)+.55*modes(n,at,np.array([1,1.7,2.6])*hz*r.uniform(.8,1.25),[.8,.6,.4],[.02,.015,.01],r)+.25*knock(n,at,420,8,r))
def fcA(r): n=N(.55); e=env(n,0,.004,.13,1.1)*(1+1.2*np.exp(-T(n)/.03)); return fin(flame(n,r,170,-1.5,1.15,17)*e*.6+.7*snap(n,0,r)+.4*crack(n,0,r,1500,8000,4.)+.2*snap(n,.13,r)+.15*snap(n,.24,r),.2,-18)
def fhA(r): n=N(.6); return fin(flame(n,r,130,-1.6,1.15,16)*env(n,0,.008,.15,1.1)*.8+.9*crack(n,0,r,1200,8000,4.)+.6*knock(n,0,170,26,r)+.22*snap(n,.16,r)+.16*snap(n,.29,r),.2,-18)
def fcB(r): n=N(.4); return fin(snap(n,0,r)+.6*snap(n,.055,r,1,2300)+.4*snap(n,.12+r.uniform(-.01,.01),r,1,1600)+.3*snap(n,.21,r,1,2700)+.12*flame(n,r,300,-1.,.6,16)*env(n,0,.02,.1),.2,-18)
def fhB(r): n=N(.45); return fin(1.2*snap(n,0,r,1,1300)+.7*knock(n,0,190,22,r)+.6*snap(n,.045,r)+.45*snap(n,.1,r,1,2500)+.3*snap(n,.19,r)+.12*flame(n,r,300,-1.,.6,16)*env(n,0,.01,.12),.2,-18)
def sear(n,r,lo=2200.):                              # hiss torn by a rough, quick flicker: a hot thing meeting a wet one
    B=bands(n,r); g=np.maximum(dsp.wander(n,70.,r)+.5,0)**1.4; o=sum(B[i]*np.exp(-((np.log2(c)-np.log2(lo*1.7))/1.)**2)*(.35+g*np.exp(.6*dsp.wander(n,40.,r))) for i,c in enumerate(CF)); return o/np.sqrt((o**2).mean())
def fcC(r): n=N(.5); return fin(.75*sear(n,r,2600)*env(n,0,.006,.05)+.55*flame(n,r,200,-1.4,.7,15)*env(n,.045,.03,.12,1.2)+.4*crack(n,0,r,2500,9000,1.5),.2,-18)
def fhC(r): n=N(.6); return fin(.38*sear(n,r,1500)*env(n,0,.002,.12)+crack(n,0,r,1300,8000,4.)+.65*knock(n,0,190,20,r)+.3*flame(n,r,180,-1.8,.7,15)*env(n,0,.02,.12),.2,-18)
def laps(n,r,rate=4.5,gap=.12):                      # a flame licks: it comes, tears off and is nearly gone before the next
    return .05+np.maximum(dsp.wander(n,rate,r)+gap,0)**1.2*np.exp(.5*dsp.wander(n,rate*3,r))*1.6
def loop(f,s,r):
    n=N(s); k=N(1.); x=f(n+k,r); y=x[:n].copy(); a=np.sqrt(np.linspace(0,1,k)); y[:k]=x[:k]*a+x[n:]*a[::-1]; return y/np.abs(y).max()
def snaps(n,r,rate,lv): 
    x=np.zeros(n+N(.1)); t=0.
    while (t:=t+r.exponential(1/rate))<n/RATE: i=int(t*RATE); m=N(.06); x[i:i+m]+=snap(m,0,r,lv*db(-r.exponential(6)),r.uniform(1300,2800))
    return x[:n]
burnA=lambda r:loop(lambda n,r:flame(n,r,150,-1.7,1.1,13)*laps(n,r)*.22+snaps(n,r,2.5,.6),4.,r)
burnB=lambda r:loop(lambda n,r:flame(n,r,300,-1.2,1.1,12)*laps(n,r)*.05+snaps(n,r,6.,.9),4.,r)
burnC=lambda r:loop(lambda n,r:sear(n,r,1700)*laps(n,r,3.5,.05)*.11+flame(n,r,180,-1.9,1.1,12)*laps(n,r)*.12+snaps(n,r,1.5,.4),4.,r)
S={k:v for k,v in globals().items() if k[:-1] in("dash","coin","cast","hit","bcast","bhit","death","fc","fh","burn")}
def make(k,v=1): return S[k](dsp.dice("round12",k,v))
