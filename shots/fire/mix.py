import sys,pickle,subprocess; sys.path.insert(0,'tools'); sys.path.insert(0,str(__import__('pathlib').Path(__file__).parent))
import numpy as np
from takes import files,R,S,share,band,lev
from acoustic import meter,analyse
al=pickle.load(open(S/'all.pkl','rb'))
o={k:files(k) for k in('bolt_cast','bolt_hit','beam_hum')}
def db(x):return 10**(x/20)
mus=sum(analyse.read(__import__('pathlib').Path(f'audio/music/graveyard_rooms/{l}.ogg')) for l in('graveyard_rooms','graveyard_rooms_fight'))
# the loudest-average 8 s of the fight layer would flatter nothing: take a middling place
w=8*R; lv=[(i,meter.integrated(mus[i:i+w])) for i in range(20*R,200*R,20*R)]; lv.sort(key=lambda a:a[1]); m0=lv[len(lv)//2][0]
def loop(h,n,at): return np.tile(h,-(-(n+at)//len(h))+1)[at:at+n]
def play(s,music=True):
    r=np.random.RandomState(5);n=w;x=np.zeros(n+2*R)
    def put(v,t,g):
        v=v[r.randint(len(v))];g+=r.uniform(-1.5,1.5);sp=r.uniform(1/1.04,1.04)
        v=np.interp(np.arange(0,len(v)-1,sp),np.arange(len(v)),v);i=int(t*R);x[i:i+len(v)]+=v*db(g)
    t=.15;due=-1;last=-9;rep=0
    while t<7.4:
        put(o['bolt_cast'],t,0)
        if t>=due: put(s['fire_hint'],t,-6);due=t+.45
        h=t+r.uniform(.24,.34); rep=rep+1 if h-last<=.3 else 0;last=h
        put(o['bolt_hit'],h,max(-9,-3*rep));put(s['fire_hit'],h,-3+max(-9,-3*rep))
        t+=r.uniform(.30,.37)
    f=np.clip(np.minimum(np.arange(n)/(.25*R),(n-np.arange(n))/(.25*R)),0,1)
    hum=s['fire_hum'][0]
    x[:n]+=f*(loop(hum,n,R)*db(-6.5)+loop(o['beam_hum'][0],n,0)+loop(hum,n,int(4.1*R))*db(-8))
    x=x[:n]; x=np.stack([x,x],1)
    return x+mus[m0:m0+n]*f[:,None] if music else x
def alone(vs,gain,gap=.75,under=None):
    out=[]
    for i,v in enumerate(vs):
        b=np.zeros(int(gap*R));b[:len(v)]+=v*db(gain)
        if under: u=o[under][i];b[:len(u)]+=u
        out.append(b)
    return np.concatenate(out)
gap=np.zeros(int(.5*R))
for t,s in al.items():
    e=[alone(s['fire_hint'],-6,under='bolt_cast'),gap,alone(s['fire_hit'],-3,under='bolt_hit'),gap,alone(s['fire_hint'],0),gap,alone(s['fire_hit'],6.5),gap]
    e=np.concatenate(e);p=play(s);x=np.concatenate([np.stack([e,e],1),p])
    g=db(-21-meter.integrated(x)); y=x*g; pk=meter.true_peak(y)
    raw=(np.clip(y,-1,1)*32767).astype('<i2').tobytes()
    subprocess.run(['ffmpeg','-v','error','-y','-f','s16le','-ar','44100','-ac','2','-i','-','-c:a','libvorbis','-q:a','5',str(S/f"out/{t}.ogg")],input=raw,check=True)
    q=play(s,False)[:,0];ctl=play({k:[v*0 for v in vs] for k,vs in s.items()},False)[:,0]; fire=q-ctl
    print(t,'gain %.1f peak %.1f'%(20*np.log10(g),pk),'in play lufs',round(meter.integrated(p),1),'fire alone in play: 2-6k %.1f%%'%share(fire,2000,6000),'LUFS %.1f'%meter.integrated(fire),'secs %.1f'%(len(x)/R), 'crowd swing', round(float(np.subtract(*np.percentile(lev(band(fire,2000,6000),2205),[95,5]))),1))
