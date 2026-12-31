import sys; sys.path.insert(0,'tools')
import numpy as np
from pathlib import Path
from acoustic import analyse,dsp
R=44100
def band(x,a,b):
    F=np.fft.rfft(x);f=np.fft.rfftfreq(len(x),1/R);F[(f<a)|(f>=b)]=0;return np.fft.irfft(F,len(x))
def env(x,hz=200):
    e=np.convolve(x*x,np.ones(220)/220,'same')[::220];return np.sqrt(e) # 200/s
def mod(x):
    e=env(x);e=e/ (e.mean()+1e-12)-1
    # Welch, 2 s windows
    w=min(len(e),400);P=0;h=np.hanning(w);k=0
    for s in range(0,len(e)-w+1,w//2): P=P+abs(np.fft.rfft(e[s:s+w]*h,1024))**2;k+=1
    f=np.fft.rfftfreq(1024,1/200);return f,P/k
def share(x,a,b): 
    f,p=analyse.spectrum(x);return 100*p[(f>=a)&(f<b)].sum()/p.sum()
def rep(name,x):
    f,P=mod(band(x,1000,8000)); t=P[(f>=.5)&(f<60)].sum()
    r=[100*P[(f>=a)&(f<b)].sum()/t for a,b in((.5,4),(4,10),(10,30),(30,60))]
    e=env(band(x,1000,8000)); 
    print(name,'2-6k %.1f'%share(x,2000,6000),'1-6k %.1f'%share(x,1000,6000),'mod% <4,4-10,10-30,30-60',np.round(r),'depth %.2f'%(e.std()/e.mean()))
if __name__=='__main__':
    d=Path('content/spells/elements/fire/sounds')
    rep('hum',analyse.read(d/'fire_hum/fire_hum.ogg'))
    for k in('fire_hint','fire_hit'):
        for v in range(1,5):
            x=analyse.read(d/k/f'variants/{v}.ogg'); e=env(band(x,1000,8000)); 
            # rebounds: number of times the level climbs back >=6 dB after dipping
            L=20*np.log10(e/e.max()+1e-6); lo=0;c=0;up=False
            m=L[0];hi=L.max()
            i=int(L.argmax());m=L[i]
            for v2 in L[i:]:
                if v2<m:m=v2
                elif v2>m+5 and v2>-26:c+=1;m=v2
                if False:pass
            print(k,v,'2-6k %.1f'%share(x,2000,6000),'rebounds',c,'peak at ms',i*5,np.round(L[:60:4]).astype(int))
