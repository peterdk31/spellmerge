"""Can a wizard walk through a recorded pattern unhit? Beam search over the floor, tick by tick (4 ticks a step)."""
import numpy as np,sys
from scipy import ndimage as nd
D='/root/.local/share/godot/app_userdata/Spellmerge/patterns/'
OFF=-12; G=4.0; W,H=int(864/G),int(544/G); STEP=2   # 90 px/s = 3 px in 2 ticks
def load(n):
    a=np.fromfile(D+n+'.shots',np.float32); i=0; T=[]
    while i<len(a):
        s,b=int(a[i]),int(a[i+1]); boss=a[i+2:i+4]; me=a[i+4:i+6]; i+=6
        sh=a[i:i+3*s].reshape(-1,3); i+=3*s; i+=5*b; T.append((sh,boss,me))
    return T
def field(T,extra):
    Y,X=np.mgrid[0:H,0:W]*G; free=((X-432)/232)**2+((Y+12-296)/132)**2<1
    base=free&(((X-432)/70)**2+((Y+12-296)/50)**2>1)
    out=[]
    for sh,boss,_ in T:
        m=base.copy(); m&=((X-boss[0])/34)**2+((Y-boss[1])/20)**2>1
        for x,y,r in sh:
            R=r+8+extra; x0,x1=int((x-R)/G),int((x+R)/G)+2; y0,y1=int((y-R)/G),int((y+R)/G)+2
            if x1<0 or y1<0 or x0>=W or y0>=H: continue
            x0=max(x0,0);y0=max(y0,0)
            m[y0:y1,x0:x1]&=(X[y0:y1,x0:x1]-x)**2+(Y[y0:y1,x0:x1]-y)**2>R*R
        out.append(m)
    return out
def solve(T,extra,near=None):
    F=field(T,extra); k=4; r=np.hypot(*np.mgrid[-2:3,-2:3])*G<=90*k/60+.5   # one step: 6 px in 4 ticks
    now=F[0].copy(); back=[]
    if near is not None:
        Y,X=np.mgrid[0:H,0:W]*G; b=T[0][1]; d=np.hypot(X-b[0],Y-b[1]); 
    kernel=np.array([[0,1,0],[1,1,1],[0,1,0]],bool)
    frames=[now]
    for t in range(k,len(T),k):
        ok=F[t]&F[t-1]&F[t-2]&F[t-3]&F[min(t+1,len(T)-1)]&F[min(t+2,len(T)-1)]&F[min(t+3,len(T)-1)]
        # 6 px a step on a 4 px grid: one cell a step, two every other
        g=nd.binary_dilation(now,kernel)
        if (t//k)%2==0: g=nd.binary_dilation(g,kernel)
        now=g&ok
        if near is not None:
            b=T[t][1]; now&=(np.hypot(X-b[0],Y-b[1])<near)&((Y<b[1]+18)&(Y>b[1]-150) if VIEW else True)
        frames.append(now)
        if not now.any(): return t,None
    # walk back, liking the middle of what is free
    ys,xs=np.nonzero(now); p=(ys[len(ys)//2],xs[len(xs)//2]); path=[p]
    for i in range(len(frames)-2,-1,-1):
        dist=nd.distance_transform_edt(F[i*k])
        rr=2 if ((i+1))%2==0 else 1; best=None
        for dy in range(-rr,rr+1):
            for dx in range(-rr,rr+1):
                if abs(dx)+abs(dy)>rr: continue
                y,x=p[0]+dy,p[1]+dx
                if 0<=y<H and 0<=x<W and frames[i][y,x]:
                    v=min(dist[y,x],6)-.05*(abs(dx)+abs(dy))
                    if best is None or v>best[0]: best=(v,(y,x))
        p=best[1]; path.append(p)
    path=path[::-1]; full=np.array([path[min((t+2)//k,len(path)-1)] for t in range(len(T))],float)[:,::-1]*G
    return None,full
VIEW='--view' in sys.argv; NEAR=[int(a[7:]) for a in sys.argv if a.startswith('--near=')][0]
if __name__=='__main__':
    for n in [a for a in sys.argv[1:] if a[0]!='-']:
        T=load(n); print(n,'ticks',len(T),'most shots',max(len(s) for s,_,_ in T),end=' ')
        res={}
        for extra in (0,3,6,9,12):
            fail,p=solve(T,extra,near=NEAR); res[extra]='no, dead at %.1f s'%(fail/60) if p is None else 'yes'
            if p is not None: keep=p
        print(res)
        if 'yes' not in res.values(): open(D+n+'.walk','w').close()
        if 'yes' in res.values():
            print('   the way: %.0f px walked, farthest from him %.0f'%(np.hypot(*np.diff(keep,axis=0).T).sum(),max(np.hypot(*(keep[t]-T[t][1])) for t in range(len(T)))))
            # feet: the hurt point is above the feet
            off=0
            p=nd.gaussian_filter1d(keep,3,axis=0)
            (p-np.array([0,OFF])).astype(np.float32).tofile(D+n+'.walk')
