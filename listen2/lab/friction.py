"""A bowed string simulated: two delay lines, a bow whose friction grips and lets go. Voices side by side."""
import sys; sys.path.insert(0,'/home/user/spellmerge/tools')
import os
os.environ.setdefault("OPENBLAS_NUM_THREADS","1")
import numpy as np
from acoustic import dsp
OVER=2; FS=dsp.RATE*OVER
def bowed(hz,vel,force,beta,noise,soft=2.5,loss=0.96):
    """hz, vel, force: (V, n at FS); beta: (V,). Returns the wave that reaches the bridge, (V, n)."""
    V,n=hz.shape
    half=int(np.ceil(3*soft)); k=np.exp(-0.5*(np.arange(-half,half+1)/soft)**2); k=k/k.sum()*loss
    period=FS/hz-half
    db_=np.maximum(period*beta[:,None],half+6.0); 
    dn=period-db_
    block=min(64,int(np.floor(db_.min()))-3-0)
    assert block>=4,block
    L=int(np.ceil(dn.max()))+block+2*half+8; W=n+L+4
    bb=np.zeros((V,W)); bf=np.zeros(V*W); bn=np.zeros(V*W); out=np.zeros((V,n))
    base=(np.arange(V)*W)[:,None]
    CH=block*64
    bf2=bf.reshape(V,W); bn2=bn.reshape(V,W)
    K=np.zeros((block+2*half,block))
    for q in range(block): K[q:q+2*half+1,q]=k
    vs,fs=vel,force
    for c in range(0,n,CH):
        ce=min(n,c+CH); t=np.arange(c,ce)[None,:]+L
        def prep(d):
            p=t-d[:,c:ce]; i=np.floor(p).astype(np.int64); f=p-i
            return base+i,(-f*(f-1)*(f-2)/6),((f+1)*(f-1)*(f-2)/2),(-(f+1)*f*(f-2)/2),((f+1)*f*(f-1)/6)
        B=prep(db_); N=prep(dn)
        def read(buf,P,a,b):
            i=P[0][:,a:b]
            return P[1][:,a:b]*buf[i-1]+P[2][:,a:b]*buf[i]+P[3][:,a:b]*buf[i+1]+P[4][:,a:b]*buf[i+2]
        for s in range(c,ce,block):
            e=min(ce,s+block); a,b=s-c,e-c
            rb=-read(bf,B,a,b); rn=-0.995*read(bn,N,a,b)
            dv=vs[:,s:e]-rb-rn
            g=np.abs(dv*fs[:,s:e])+0.75; g*=g
            new=dv*np.minimum(1.0,1.0/(g*g))*(1+noise[:,s:e])
            bn2[:,s+L:e+L]=rb+new; bb[:,s+L:e+L]=rn+new
            # lossy reflection, laid down as it is written: bf[t] is the filtered wave half samples late
            bf2[:,s+L:e+L]=bb[:,s+L-2*half:e+L]@K[:e-s+2*half,:e-s]
            out[:,s:e]=rb
    return out
def score(x,h0):
    y=x[-65536:]*np.hanning(65536); S=np.abs(np.fft.rfft(y)); f=np.fft.rfftfreq(65536,1/FS); pk=[]
    for h in range(1,13):
        w=(f>h*h0*0.98)&(f<h*h0*1.02); pk.append(20*np.log10(S[w].max()+1e-9))
    w=(f>h0*.9)&(f<h0*1.1); return f[w][S[w].argmax()],np.array(pk)-pk[0]
if __name__=='__main__':
    import time
    n=int(FS*1.3); H=np.array([110.,165,220,294]); hz=H[:,None]*np.ones((1,n))
    env=np.minimum(1,np.arange(n)/(0.08*FS))[None,:]
    r=dsp.dice(1); nz=0.02*r.normal(size=(4,n)); ideal=-20*np.log10(np.arange(1,13))
    for soft in (1.5,3):
      for F in (2.,3.,4.5):
       for vel in (.08,.2):
        t0=time.time()
        x=bowed(hz,vel*env*np.ones((4,1)),F*np.ones((4,n)),np.full(4,.12),nz,soft); el=time.time()-t0
        res=[score(x[v],H[v]) for v in range(4)]
        print(soft,F,vel,round(el,1),'cents',[round(1200*np.log2(p/h)) for (p,_),h in zip(res,H)],'dev',[round(float(np.abs(d-ideal)[:8].mean()),1) for _,d in res],'h2..',np.round(res[2][1][1:10]).astype(int))
