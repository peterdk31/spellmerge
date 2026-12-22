"""Three winds, made three ways. None is noise put through a filter."""
from wm import *; import math,time
def norm(x): return x/math.sqrt(float(np.mean(x*x))+1e-20)
def eq(x,*s): return dsp.equalise(x,list(s))
hp=lambda f:{"type":"high","hz":f}; lp=lambda f:{"type":"low","hz":f}
def speed(n,r,gusts,calm=.45,rough=.16):
    """The wind's speed, never nought: a slow wander, gusts [(at, rise, fall, how much)] and eddies in it at every scale to 25 a second."""
    t=np.arange(n)/RATE; v=calm*(1+.35*dsp.wander(n,.35,r))
    for at,up,down,size in gusts:
        u=np.clip((t-at)/up,0,1); v=v+size*np.where(t<at+up,u*u*(3-2*u),np.exp(-np.maximum(t-at-up,0)/down))
    e=sum(dsp.wander(n,1.2*2**k,r)*2**(-k/3) for k in range(5)); return np.clip(v*np.exp(rough*e),.12,2.)
# A. Air shedding off things: each edge, post and gap makes its own note, 0.2 x speed / thickness, so all of them climb and sink with the wind.
def edges(n,r,v,low=62.,high=560.,count=20,gaps=((98.,1.),(155.,.8),(262.,.4))):
    out=np.zeros(n); t=np.arange(n)
    def one(home,loud,loose,power,late):
        w=np.interp(t-late*RATE,t,v)*(1+.10*dsp.wander(n,1.7,r)+.05*dsp.wander(n,6.,r))
        f=home*w**.8*(1+loose*(dsp.wander(n,home*.10,r)+.6*dsp.wander(n,home*.03,r))); ph=2*np.pi*(np.cumsum(f)/RATE+r.uniform())
        sheds=np.maximum(0,.40+.55*dsp.wander(n,max(2.,home*.035),r)+.95*dsp.wander(n,1.6,r))  # whirls come off in trains, and between trains it is quiet
        return (np.sin(ph)+.18*np.sin(2*ph+1))*w**power*sheds*loud
    for k in range(count):
        home=low*(high/low)**((k+r.uniform())/count); out+=one(home,(home/low)**-.62*r.uniform(.4,1.),.075,2.4,r.uniform(0,.35))
    out=norm(out)
    sing=sum(norm(one(h,1.,.016,3.4,r.uniform(.05,.25)))*g for h,g in gaps)
    return out+sing*.8
# B. Open ground: thousands of single whirls going by, each one push and pull of air, big ones slow, small ones quick; they come in crowds.
def ground(n,r,v,rate=130.,small=.00040,big=.0040):
    s=n/RATE; crowd=np.exp(.6*sum(dsp.wander(n,1.5*2**k,r)*.8**k for k in range(5))); lam=v**1.6*crowd; lam=lam/lam.mean()*rate; c=np.cumsum(lam)/RATE
    out=np.zeros(n+4000); at=np.interp(np.sort(r.uniform(0,c[-1],int(c[-1]))),c,np.arange(n))
    for a in at:
        i=int(a); w=v[i]; size=small*(big/small)**(r.uniform()**.9); sg=size/w**.7*RATE; m=int(4*sg)+2; u=(np.arange(-m,m+1)-(a-i))/sg
        p=-u*np.exp(-.5*u*u+.5); g=w**2*(size/small)**.30*r.choice((-1,1))*r.gamma(2.,.5); q=i-m
        if q<0: p=p[-q:]; q=0
        out[q:q+len(p)]+=p[:len(out)-q]*g
    return norm(eq(out[:n],hp(28)))
# C. A gust forced through a gap: a jet of air blown across an opening, steered by the sound coming back out of the hollow behind it. It speaks, breaks up and jumps by itself.
def hollow_gap(n,r,v,hz,turn=.30):
    fs=RATE//2; m=n//2; w=np.interp(np.arange(m)*2,np.arange(n),v); drift=(1+.07*dsp.wander(m,1.1*2,r)+.03*dsp.wander(m,5.*2,r))*np.clip(w,.4,1.7)**-.28
    D=fs/hz*drift; J=D*turn/np.clip(w,.5,1.6)**.6; e=(1+.30*dsp.wander(m,60*2,r)+.22*dsp.wander(m,260*2,r)+.10*dsp.wander(m,1100*2,r))
    size=4096; bore=[0.]*size; jet=[0.]*size; lpz=lq=y0=dc=0.; out=np.empty(m); w=w.tolist(); D=D.tolist(); J=J.tolist(); e=(e-1).tolist(); mask=size-1; tanh=math.tanh
    for i in range(m):
        d=i-D[i]; k=math.floor(d); f=d-k; back=bore[k&mask]*(1-f)+bore[(k+1)&mask]*f
        lpz+=.16*(back-lpz); lq+=.30*(lpz-lq); dc=lq-y0+.995*dc; y0=lq
        jet[i&mask]=.9*e[i]*(.4+w[i])+1.75*dc; d=i-J[i]; k=math.floor(d); f=d-k; j=jet[k&mask]*(1-f)+jet[(k+1)&mask]*f
        q=-tanh(j*(.25+.75*w[i]))*(.8 if j<0 else 1.); bore[i&mask]=q; out[i]=dc*w[i]**1.4+.10*q*w[i]**2
    x=np.interp(np.arange(n)/2,np.arange(m),out); return eq(x,hp(35),lp(800))
def through(n,r,v):
    a=norm(hollow_gap(n,r,v,71.)); b=norm(hollow_gap(n,r,v*.95,118.,.27)); 
    blow=ground(n,r,v,300.,.0012,.0085); return norm(a+.55*b)*.8+blow*.8
W=dict(A=lambda n,r:edges(n,r,speed(n,r,((.7,1.1,.7,.75),(3.3,.5,.45,.5),(4.6,1.3,1.1,1.0)))),
B=lambda n,r:ground(n,r,speed(n,r,((.4,2.0,1.5,.6),(4.7,1.3,1.6,.9)),.55)),
C=lambda n,r:through(n,r,speed(n,r,((.25,.28,.5,1.15),(2.9,.2,.3,.7),(4.7,.35,.8,1.35)),.35)))
if __name__=="__main__":
    from acoustic import analyse; import pathlib
    for k in sys.argv[1:] or W:
        t=time.time(); x=norm(W[k](8*RATE,dsp.dice("wind10",k))); np.save(f"w10_{k}.npy",x); print(k,f"{time.time()-t:.1f}s",wind_measure(x),"crest",round(20*math.log10(np.abs(x).max()),1),flush=True); analyse.picture(x[:,None]*.1 if False else x*.1,pathlib.Path(f"w10_{k}.png"),1000,300)
