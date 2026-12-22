"""What a wind is made of, in numbers: is it static (gaussian, its colour still), does it stop dead, how high does the ear find it?"""
import sys; sys.path.insert(0,'/home/user/spellmerge/tools')
import numpy as np
from acoustic import dsp
from acoustic.dsp import RATE
def aw(f): f2=f*f; return 20*np.log10(12194**2*f2**2/((f2+20.6**2)*np.sqrt((f2+107.7**2)*(f2+737.9**2))*(f2+12194**2)+1e-9)+1e-12)+2
def wind_measure(x):
    x=np.asarray(x,float); x=x if x.ndim==1 else x.mean(1); F=4096; H=1024
    fr=np.lib.stride_tricks.sliding_window_view(x,F)[::H]*np.hanning(F); P=np.abs(np.fft.rfft(fr,axis=1))**2; f=np.fft.rfftfreq(F,1/RATE); e=P.sum(1); d=10*np.log10(e/e.max()+1e-12)
    on=d>-25; W=P*10**(aw(np.maximum(f,1))/10); A=W[on]; c=2**((A*np.log2(np.maximum(f,20))).sum(1)/A.sum(1))
    # peakiness of each frame against its own smooth shape: white or coloured noise is about 5.6 dB (a gaussian's log-mean is 2.5 dB low), a tone far more
    k=np.ones(41)/41; pk=[]
    for q in P[on][::4]:
        s=np.convolve(q,k,'same')[12:400]; pk.append(10*np.log10(np.mean(q[12:400]/s)/np.exp(np.mean(np.log(q[12:400]/s+1e-12)))))
    tot=P.sum(); b=lambda a,z:10*np.log10(P[:,(f>=a)&(f<z)].sum()/tot+1e-9)
    y=x[np.abs(x)>=0]; k_=[]
    for i in range(0,len(x)-8820,8820):
        w=x[i:i+8820]
        if np.mean(w*w)>np.mean(x*x)*.1: k_.append(np.mean(w**4)/np.mean(w*w)**2)
    return dict(silent=round(100*float((d<-45).mean())),range=round(float(np.percentile(d,90)-np.percentile(d,10))),heard_hz=round(float(np.median(c))),moves_oct=round(float(np.percentile(np.log2(c),90)-np.percentile(np.log2(c),10)),2),peaky=round(float(np.mean(pk)),1),kurt=round(float(np.median(k_)) if k_ else 0,1),u80=round(b(0,80)),b80_300=round(b(80,300)),b300_1k=round(b(300,1000)),over1k=round(b(1000,20000)))
