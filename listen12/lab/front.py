"""When a sound is heard: ms until its A-weighted 5 ms level is within 6 dB of its top; what share of the loudest 5 ms is already there by 10 ms. Direct and through SBC (328 kbit/s and a poor link's 200)."""
import subprocess,sys; import numpy as np, new12 as w; from new12 import RATE,N,dsp,db; from wm import aw; from crisp import ogg,ROOT
def sbc(x,rate):
    pad=np.concatenate([np.zeros(N(.1)),x*.5/np.abs(x).max(),np.zeros(N(.1))]); s=np.repeat(pad[:,None],2,1).astype('<f4').tobytes()
    e=subprocess.run(['ffmpeg','-v','error','-f','f32le','-ar','44100','-ac','2','-i','-','-c:a','sbc','-b:a',rate,'-f','sbc','-'],input=s,capture_output=True,check=True).stdout
    y=np.frombuffer(subprocess.run(['ffmpeg','-v','error','-f','sbc','-i','-','-f','f32le','-ac','1','-ar','44100','-'],input=e,capture_output=True,check=True).stdout,'<f4').astype(float)
    n=2**int(np.ceil(np.log2(len(pad)+len(y)))); c=np.fft.irfft(np.fft.rfft(y,n)*np.conj(np.fft.rfft(pad,n)),n)[:N(.03)]; d=int(c.argmax()); return y[N(.1)+d:][:len(x)]
def heard(x):
    n=len(x)+4096; X=np.fft.rfft(x,n); f=np.maximum(np.fft.rfftfreq(n,1/RATE),1); y=np.fft.irfft(X*10**(aw(f)/20),n)[:len(x)]
    k=220; e=np.convolve(y*y,np.ones(k),'full')[:len(x)]; l=10*np.log10(e/e.max()+1e-12); return np.argmax(l>-6)/44.1, l[:N(.010)].max()
def row(n,v):
    a=[heard(x) for x in v]; b=[heard(sbc(x,'328k')) for x in v[:2]]; c=[heard(sbc(x,'200k')) for x in v[:2]]; m=lambda q,i:np.median([z[i] for z in q])
    print(f"{n:16s} heard at {m(a,0):6.1f} ms, by 10 ms {m(a,1):6.1f} dB | SBC {m(b,0):6.1f} {m(b,1):6.1f} | SBC 200k {m(c,0):6.1f} {m(c,1):6.1f}",flush=True)
if __name__=="__main__":
    I=dict(dash="dash_cast",coin="pickup_coin",cast="cast",hit="hit",bcast="bolt_cast",bhit="bolt_hit",death="enemy_death",fc="fire_hint")
    for k in w.S:
        if k.startswith("burn"): continue
        if k[-1] in "1A" and k[:-1] in I: row(k[:-1]+" now",[ogg(p).mean(1) for p in sorted(next(q for q in ROOT.glob(f'**/{I[k[:-1]]}/variants')).glob('*.ogg'))])
        row(k,[w.make(k,v) for v in range(1,5)])
