"""Sharp and light, in numbers. measure(x) for a one-shot at 44.1k mono or stereo."""
import sys,subprocess,pathlib; ROOT=pathlib.Path('/home/user/spellmerge'); sys.path.insert(0,str(ROOT/'tools'))
import numpy as np
from acoustic import meter
RATE=44100
def ogg(p):
    b=subprocess.run(['ffmpeg','-v','error','-i',str(p),'-f','f32le','-ac','2','-ar','44100','-'],capture_output=True,check=True).stdout
    return np.frombuffer(b,np.float32).reshape(-1,2).astype(float)
def measure(x):
    m=x.mean(1) if x.ndim==2 else x; P=np.abs(np.fft.rfft(m))**2; f=np.fft.rfftfreq(len(m),1/RATE); T=P.sum(); c=np.cumsum(P)/T
    k=44; e=np.sqrt(np.convolve(m*m,np.ones(k)/k,'same')); d=20*np.log10(e/e.max()+1e-9); pk=int(d.argmax()); on=int(np.argmax(d>-30))
    p90=int(np.argmax(d>-3)); E=np.cumsum(m*m)/np.sum(m*m)
    fl=np.convolve(m*m,np.ones(220)/220,'same')  # 5 ms energy
    h=np.diff(np.log10(np.sqrt(fl[::44])+1e-6*np.abs(m).max()+1e-9)*20,prepend=-120)  # rise per ms
    lv=10*np.log10(fl[::44]/fl.max()+1e-9); ev=0; last=-99
    for i in range(3,len(lv)):
        if lv[i]>-20 and lv[i]-lv[max(0,i-6):i].min()>4 and i-last>8: ev+=1; last=i
    span=max((np.searchsorted(E,.95)-on)/RATE,.02)
    return dict(over2k=100*P[f>=2000].sum()/T,over5k=100*P[f>=5000].sum()/T,under120=100*P[f<120].sum()/T,median=f[np.searchsorted(c,.5)],peak_ms=(pk-0)/44.1,attack_ms=(p90-on)/44.1,t95_ms=np.searchsorted(E,.95)/44.1,events=ev,per_s=ev/span,mom=meter.momentary_max(np.stack([m,m],1) if x.ndim==1 else x),peak=20*np.log10(np.abs(x).max()+1e-9))
def show(name,x):
    q=measure(x); print(f"{name[:26]:26s} >2k {q['over2k']:5.1f}% >5k {q['over5k']:5.1f}% <120 {q['under120']:4.0f}% med {q['median']:5.0f} | attack {q['attack_ms']:5.1f} peak@ {q['peak_ms']:4.0f} 95%@ {q['t95_ms']:4.0f} ms | events {q['events']:2d} | LUFS {q['mom']:6.1f} pk {q['peak']:5.1f}",flush=True)
if __name__=="__main__":
    fs=sorted(ROOT.glob('**/variants/1.ogg')); want=sys.argv[1:]
    for p in fs:
        n=p.parts[-3]
        if not want or n in want: show(n,ogg(p))
