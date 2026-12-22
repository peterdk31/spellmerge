"""What is left between the notes when each restless part is muted in turn."""
import sys,warnings; from voice4 import *; import voice4 as v; from solo3 import CEL,CH,nt,vow
def floor(x):
    """The hiss, in dB under the whole: the quiet valleys of the spectrum in three bands, frame by frame (steady hiss fills them all)."""
    x=x if x.ndim==1 else x.mean(1); F=8192; w=np.hanning(F); f=np.fft.rfftfreq(F,1/RATE); fr=np.lib.stride_tricks.sliding_window_view(x,F)[::4096]*w; P=np.abs(np.fft.rfft(fr,axis=1))**2; e=P.sum(1); keep=e>e.max()*1e-3; out=[]
    for lo,hi in((500,1500),(1500,4000),(4000,9000)):
        B=P[keep][:,(f>=lo)&(f<hi)]; k=B.shape[1]//24; V=np.stack([np.percentile(B[:,i*k:(i+1)*k],20,axis=1) for i in range(24)],1); hiss=V.sum(1)*k*4.5  # the 20th percentile of noise is a 4.5th of its mean
        out.append(10*np.log10(hiss.mean()/e[keep].mean()))
    return out
def cel(m): v.MUTE=set(m); return v.cello(nt(CEL),17.,"solo")
def cho(m): v.MUTE=set(m); P=[nt(l) for l in CH]; return v.choir(P,[vow(q) for q in P],17.,3,"r3")
def job(a): k,m=a; x=(cel if k=="cello" else cho)(m); return k,m,floor(x)
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    CE=["bow","scratch","drift60","bite","phase","live","flutter","room"]; CO=["breath","jitter","shimmer","flutter","room"]
    J=[("cello",[])]+[("cello",[a]) for a in CE]+[("cello",CE)]+[("choir",[])]+[("choir",[a]) for a in CO]+[("choir",CO)]
    with ProcessPoolExecutor(4) as p:
        for k,m,f in p.map(job,J): print(f"{k:6} muted: {'+'.join(m) if len(m)<3 else 'all':10} floor 0.5-1.5k {f[0]:6.1f}  1.5-4k {f[1]:6.1f}  4-9k {f[2]:6.1f}")
