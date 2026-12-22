import sys,glob,json,math,pathlib,tempfile
sys.path.insert(0,'/home/user/spellmerge/tools')
import numpy as np, sound, sound_compare as sc
from acoustic import analyse,dsp,meter
from acoustic.dsp import RATE,db
R='/home/user/spellmerge/'; OUT=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen5'); OUT.mkdir(exist_ok=True)
N=lambda s:int(s*RATE); st=sc.stereo; r=np.random.RandomState(5)
def files(i):
    d=pathlib.Path(glob.glob(R+f'**/{i}.s[oc][uo]*.json',recursive=True)[0]).parent
    return [analyse.read(p) for p in sorted(d.rglob('*.ogg'))]
S={}
def S_(i):
    if i not in S: S[i]=files(i)
    return S[i]
def shot(i,pitch=1.0,vol=0.0,pan=0.0,jit=True):
    v=S_(i); x=st(v[r.randint(len(v))]).mean(1)
    p=pitch*(1+r.uniform(-.04,.04)*jit); x=np.interp(np.arange(0,len(x)-1,p),np.arange(len(x)),x)*db(vol+r.uniform(-1.5,1.5)*jit)
    return np.stack([x*math.sqrt((1-pan)/2)*math.sqrt(2),x*math.sqrt((1+pan)/2)*math.sqrt(2)],1)
def fight(seconds,music):
    y=np.zeros((N(seconds)+N(4),2)); y[:N(seconds)]+=music[:N(seconds)]
    fx=np.zeros_like(y)
    def at(t,i,**k):
        x=shot(i,**k); a=N(t); m=min(len(x),len(y)-a)
        if m>0: fx[a:a+m]+=x[:m]
    guns=[("bolt_cast","bolt_hit",.45,.35,0),("atom_cast","atom_hit",.16,.2,0),("rocket_cast","rocket_hit",1.1,.6,0),("chakram_throw","chakram_hit",.8,.4,0)]
    for g,(c,h,every,fly,o) in enumerate(guns):
        t=.5+g*.17; pan=(-.5,.4,-.1,.6)[g]
        while t<seconds-1:
            at(t,c,pan=pan)
            if r.uniform()<.75: at(t+fly*r.uniform(.6,1.4),h,pan=float(np.clip(pan+r.uniform(-.5,.5),-1,1)))
            if g==0 and r.uniform()<.3: at(t,"frost_hint",pan=pan)
            if g==2 and r.uniform()<.4: at(t,"lightning_hint",pan=pan)
            t+=every*r.uniform(.9,1.15)
    for t in np.arange(4,seconds-3,5.3): at(t-.4,"thunderbolt_charge"); at(t,"thunderbolt_crack",pan=.2); at(t+.02,"thunderbolt_hit",pan=.2)
    for t in np.sort(r.uniform(2,seconds-2,int(seconds*.8))): at(t,"enemy_death",pan=r.uniform(-.7,.7)); at(t+.6,"pickup_coin",pan=r.uniform(-.4,.4))
    return y,fx
def boss(both):
    a,b=[st(x) for x in S_('boss_broom')]; return a+b if both else a
if __name__=="__main__":
    q=boss(True); y,fx=fight(24,q[N(40):]); t=y+fx
    print("music",round(meter.integrated(y[:N(24)]),1),"fx",round(meter.integrated(fx),1),"peak",round(20*math.log10(np.abs(t).max()),1),"share of samples over 0.89",float((np.abs(t)>.89).mean()))
    F=np.abs(np.fft.rfft(t[:N(24)].mean(1)))**2; hz=np.fft.rfftfreq(N(24),1/RATE); tot=F.sum(); print({k:round(10*math.log10(F[(hz>=a)&(hz<b)].sum()/tot),1) for k,a,b in(("<60",0,60),("60-150",60,150),("150-500",150,500),("500-2k",500,2000),("2k+",2000,22050))})
    np.save('/tmp/claude-0/s/502369666628/scratchpad/lab/fight.npy',t)
