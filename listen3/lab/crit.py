"""What the critic looks at: pictures and numbers of every new sound."""
from fx3 import *
import pickle,pathlib,json
D=pathlib.Path('crit'); D.mkdir(exist_ok=True); out=[]
for nm in("fire","hit","cast","bolt"):
    for k in("old","w","s","t"):
        v=pickle.load(open(f"r3_{nm}_{k}.pkl","rb")); L=N({"fire":1.4,"hit":.5,"cast":.8,"bolt":2.6}[nm]); 
        pad=np.concatenate([np.pad(x[:L],(0,max(0,L-len(x)))) for x in v[:2]]); analyse.picture(pad,D/f"{nm}_{k}.png",1200,420)
        out.append(f"## {nm}_{k} (2 variants in the picture, {L/RATE:.2f} s each)"); 
        for i,x in enumerate(v[:3]):
            m=analyse.measure(x); out.append(f" v{i}: "+' '.join(f"{q}={m[q]:.0f}" for q in m)); out.append("    "+report(x))
for nm in("c3old","c3","h3old","h3"):
    x=np.load(nm+".npy"); analyse.picture(x,D/f"{nm}.png",1400,560); a=x[N(6.0):N(7.2)]; analyse.picture(a,D/f"{nm}_close.png",1200,560); m=analyse.measure(x); out.append(f"## {nm} (17 s; _close is 6.0-7.2 s, a held G)"); out.append(' '.join(f"{q}={m[q]:.1f}" for q in m))
    mono=x if x.ndim==1 else x.mean(1); s=mono[N(5.5):N(7.0)]*np.hanning(N(1.5)); S_=20*np.log10(np.abs(np.fft.rfft(s,2**17))+1e-9); f=np.fft.rfftfreq(2**17,1/RATE); f0=196. if nm[0]=="c" else 196.
    P=[S_[(f>f0*k*.97)&(f<f0*k*1.03)].max() for k in range(1,25)]; V=[np.median(S_[(f>f0*(k+.35))&(f<f0*(k+.65))]) for k in range(1,25)]; out.append(" harmonics dB: "+' '.join(f"{p-max(P):.0f}" for p in P)); out.append(" floor between: "+' '.join(f"{p-max(P):.0f}" for p in V))
(D/'numbers.txt').write_text('\n'.join(out))
