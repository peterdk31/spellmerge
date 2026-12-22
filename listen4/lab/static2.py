"""Each restless part by itself: the whole render less the render without it."""
from static import *
def bands_(x):
    x=x if x.ndim==1 else x.mean(1); return [dsp.equalise(x,[{"type":"high","hz":a},{"type":"low","hz":b}]*2) for a,b in((500,1500),(1500,4000),(4000,12000))]
def lev(x): return 10*np.log10(np.mean(x*x)+1e-20)
def frames(x,n=4410): k=len(x)//n; return 10*np.log10(np.mean(x[:k*n].reshape(k,n)**2,1)+1e-20)
def ren(a): k,m=a; return (cel if k=="cello" else cho)(m)
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    J=[("cello",m) for m in([],["bow"],["scratch"],["drift60"],["bite"],["phase"],["live"],["bow","scratch"])]+[("choir",m) for m in([],["breath"],["jitter"],["shimmer"],["flutter"])]
    with ProcessPoolExecutor(4) as p: R_=list(p.map(ren,J))
    for (k,m),x in zip(J,R_):
        base=R_[0] if k=="cello" else R_[8]
        if not m: continue
        d=base-x; full=bands_(base); part=bands_(d); g=frames(full[0]+full[1]+full[2]); on=g>g.max()-25; f=[frames(q) for q in part]
        print(f"{k:6} {m[0]:8} against everything: "+"  ".join(f"{lev(q)-lev(base):6.1f}" for q in part)+"   against the music in its own band: "+"  ".join(f"{lev(q)-lev(w):6.1f}" for q,w in zip(part,full))+f"   moves (sd dB) {np.std(f[2][on]):.1f}")
