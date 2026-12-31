import sys,json,subprocess; sys.path.insert(0,'tools'); sys.path.insert(0,sys.argv[1] if len(sys.argv)>1 else '.')
import numpy as np
from pathlib import Path
import sound, sound_engine
from acoustic import analyse,dsp,meter
R=44100; S=Path(__file__).parent
def L(name,source,gain=0,**k): return dict(name=name,source=source,gain=gain,**k)
def rec(kind,secs,layers,gain,seed=0,eq=70,room=True,limit=None):
    d=dict(version=2,kind='held' if kind=='held' else 'sfx',family='held' if kind=='held' else 'combat',seconds=secs,layers=layers,gain=gain,notes='take',master={'eq':[{'type':'high','hz':eq}]})
    if limit: d['master']['limit']=limit
    if kind!='held':
        d.update(variants=4,vary=dict(pitch=.05,time=.05,seed=seed))
        if room: d['room']=dict(kind='close',seconds=.2,mix=-18)
    return d
CR=dict
TAKES={
'take_a':dict(
 fire_hint=rec('s',.45,[L('air','burn_catch',0,pitch=190,tilt=-2.3,last=.34,sink=1.25),L('whoomph','push',-4,**{'from':230,'to':105,'fall':.05,'ring':.16,'rough':.3}),L('edge','sharp_crack',-6,pitch={'from':1300,'to':6000},last=.005)],-1,711),
 fire_hit=rec('s',.5,[L('air','burn_catch',0,pitch=150,tilt=-2.2,last=.42,sink=1.22),L('whoomph','push',-3,**{'from':200,'to':88,'fall':.06,'ring':.2,'rough':.3}),L('edge','sharp_crack',-4,pitch={'from':1100,'to':6000},last=.006)],-7.5,713),
 fire_hum=rec('held',8.0,[L('flame','burn_breath',0,pitch=170,tilt=-2.3,rate=3.0,depth=8.5,hiss=3.8)],-6,limit=16)),
'take_b':dict(
 fire_hint=rec('s',.36,[L('flare','sharp_rush',0,path=[[0,1800],[.035,2200],[.12,1200],[.3,600]],wide=1.0,env=dict(attack=.003,decay=.24)),L('body','sharp_tap',-8,pitch=260,ring=.09)],-1,721),
 fire_hit=rec('s',.4,[L('flare','sharp_rush',0,path=[[0,2100],[.05,1300],[.16,700],[.35,420]],wide=1.05,env=dict(attack=.002,decay=.28)),L('body','sharp_tap',-5,pitch=200,ring=.12)],-7.5,723),
 fire_hum=rec('held',8.0,[L('flame','burn_breath',0,pitch=420,tilt=-2.6,rate=4.5,depth=9,hiss=1.5)],-6,limit=16)),
'take_c':dict(
 fire_hint=rec('s',.5,[L('air','burn_catch',0,pitch=230,tilt=-2.2,last=.26,sink=1.25),L('wood','burn_pops',-5,pitch=620,ring=.035,snaps=[[0.0005,1.0]]),L('edge','sharp_crack',-3.5,pitch={'from':1300,'to':6000},last=.004),L('after','burn_pops',-13,pitch=900,ring=.025,snaps=[[.12,.8],[.18,.35]])],-1,731,limit=11),
 fire_hit=rec('s',.55,[L('air','burn_catch',0,pitch=180,tilt=-2.2,last=.32,sink=1.25),L('wood','burn_pops',-4,pitch=430,ring=.045,snaps=[[0.0005,1.0],[.012,.4]]),L('edge','sharp_crack',-3.5,pitch={'from':1200,'to':6500},last=.004),L('after','burn_pops',-13,pitch=750,ring=.03,snaps=[[.15,.8],[.27,.4]])],-7.5,733,limit=11),
 fire_hum=rec('held',9.0,[L('flame','burn_breath',0,pitch=190,tilt=-2.4,rate=2.4,depth=7.5,hiss=4.0),L('wood','burn_pops',-3,pitch=780,ring=.03,rate=1.8)],-6,limit=16)),
}
FAM=sound.families()
def enc(x):
    p=S/'tmp.ogg'; p.write_bytes(sound.ffmpeg_encode(x)); return analyse.read(p)
def render(t):
    out={}
    for k,d in TAKES[t].items():
        ch=sound_engine.validate_sound(d,{}); r=sound.Recipe(k,Path(k),d) if False else type('X',(),{'path':t+'/'+k})()
        out[k]=[enc(s) for s,_,_ in sound.render_placed(r,ch,FAM[d['family']])]
    return out
def files(i):
    p=[q for q in Path('.').glob(f'**/{i}/') if (q/f'{i}.sound.json').exists()][0]
    v=sorted((p/'variants').glob('*.ogg')); return [analyse.read(q) for q in v] or [analyse.read(p/f'{i}.ogg')]
def band(x,a,b):
    F=np.fft.rfft(x);f=np.fft.rfftfreq(len(x),1/R);F[(f<a)|(f>=b)]=0;return np.fft.irfft(F,len(x))
def lev(x,w=882):
    e=np.convolve(x*x,np.ones(w)/w,'same')[::220];return 10*np.log10(e+1e-12)
def share(x,a,b):
    f,p=analyse.spectrum(x);return 100*p[(f>=a)&(f<b)].sum()/p.sum()
def report(t,s):
    h=s['fire_hum'][0]; lo,hi,al=lev(band(h,150,600),2205),lev(band(h,2000,6000),2205),lev(band(h,150,8000),2205)
    e=10**(lev(band(h,1000,8000))/20);e=e/e.mean()-1;P=abs(np.fft.rfft(e*np.hanning(len(e))))**2;f=np.fft.rfftfreq(len(e),1/(R/220));g=(f>4)&(f<30);
    L2=lo-np.percentile(lo,50);lap=np.sum((L2[1:-1]>L2[:-2])&(L2[1:-1]>=L2[2:])&(L2[1:-1]>3))/(len(h)/R)
    print('laps/s over +3dB %.1f low swing %.0f'%(lap,np.percentile(lo,95)-np.percentile(lo,5)),f"{t} hum: 2-6k {share(h,2000,6000):.1f}% together {np.corrcoef(lo,hi)[0,1]:.2f} shut {100*np.mean(al<np.percentile(al,90)-12):.0f}% swing {np.percentile(al,95)-np.percentile(al,5):.0f}dB high-swing {np.percentile(hi,95)-np.percentile(hi,5):.0f}dB pulse(peak/median 4-30Hz) {P[g].max()/np.median(P[g]):.0f} 4-30Hz share {100*P[g].sum()/P[f>.2].sum():.0f}%", {k:round(v,1) for k,v in analyse.sharpness(h,True).items()})
    for k in('fire_hint','fire_hit'):
        q=[analyse.sharpness(x) for x in s[k]]; c=[]
        for x in s[k]:
            l=lev(band(x,1000,8000),1764);i=int(l.argmax());m=l[i];n=0
            for v in l[i:]:
                if v<m:m=v
                elif v>m+3 and v>l.max()-22:n+=1;m=v
            c.append(n)
        fam=FAM['combat']; md={z:float(np.median([a[z] for a in q])) for z in q[0]}
        print(f"  {k}: 2-6k {np.mean([share(x,2000,6000) for x in s[k]]):.1f}% second strokes {c}",{a:round(b,1) for a,b in md.items()},'OUT',analyse.not_sharp(md,'combat'))
if __name__=='__main__':
    now={k:files(k) for k in('fire_hint','fire_hit','fire_hum')}; report('today',now); allt={'today':now}
    for t in TAKES: allt[t]=render(t); report(t,allt[t])
    import pickle; pickle.dump(allt,open(S/'all.pkl','wb'))
