from world import *
import foes, sys, functools
sys.path.insert(0,'/tmp/claude-0/s/972930697463/scratchpad')
from svg import load
EYE={'bone_husk':(28,12.6,2,'ice'),'bone_scepter':(28,12.4,2,'void'),'crypt_mite':(28,28,1,'spark'),'spitter':(26.6,9.2,1,'spark'),'rime_crook':(28,31.6,2,'ice'),'splinter':(28,28.5,1,'fire'),'fork':(28,26.6,2,'arc'),'torch':(28,22.8,2,'fire'),'cudgel':(28,21.4,2,'spark')}
def stray(pic,name,x,y,s,lights,look=(0,0),rot=0.,flip=False,amb=(.10,.10,.2),mood=.3,fade=None,fadek=0,eye=1.0,blind=False):
    """A stray with its eyes at (x,y), s units a world unit"""
    c,m=foes.art(name); D=foes.D; ex,ey,n,col=EYE[name]; r=36*s; t=Thing(x-r,y-r,2*r,2*r); co,si=math.cos(rot),math.sin(rot)
    dx,dy=(t.X-x)/s,(t.Y-y)/s; u=dx*co+dy*si; v=-dx*si+dy*co; u=-u if flip else u
    i=np.floor((v+ey)*D).astype(int); j=np.floor((u+ex)*D).astype(int); ok=(i>=0)&(j>=0)&(i<m.shape[0])&(j<m.shape[1]); i=np.clip(i,0,m.shape[0]-1); j=np.clip(j,0,m.shape[1]-1)
    mk=ok&m[i,j]; b=blur(mk.astype(float),max(1,1.1*s*R)); gy,gx=np.gradient(b); k=2.6*s*R
    t.put(mk,c[i,j]*1.05,nrm(-gx*k,-gy*k,np.full(b.shape,.55)))
    put(pic,t,lights,amb,fade=fade,fadek=fadek)
    if not blind:
        cc=P[col][2] if col!='arc' else P[col][1]; eyes(pic,x,y,s*1.15*eye,cc,look,mood,only=n)
@functools.lru_cache(None)
def icon(path): return np.asarray(load('/home/user/spellmerge/content/spells/'+path+'/icon@2x.svg')).astype(float)/255
def card(pic,x,y,ang,s,path,k='fire',squash=1.0,glow=1.0):
    """A spell card of the game (its own icon) turned in the air"""
    t=Thing(x-22*s,y-22*s,44*s,44*s); c,q=math.cos(ang),math.sin(ang); u=((t.X-x)*c+(t.Y-y)*q)/s/squash; v=(-(t.X-x)*q+(t.Y-y)*c)/s
    a=(abs(u)<=10)&(abs(v)<=13); f=a&((abs(u)>8.6)|(abs(v)>11.6)); t.put(a,hexc('241f38'),None,1,1); t.put(a&(abs(v+2)<7.6)&(abs(u)<7.6),P[k][0]*.75,None,1,1); t.put(f,P[k][2],None,1,1)
    t.put(a&(abs(v-8.6)<1)&(abs(u)<5),P['bone'][0],None,1,1)
    ic=icon(path); n=ic.shape[0]; i=np.floor((v+2+7.5)/15*n).astype(int); j=np.floor((u+7.5)/15*n).astype(int); ok=(i>=0)&(j>=0)&(i<n)&(j<n); i=np.clip(i,0,n-1); j=np.clip(j,0,n-1); w=ok&(ic[i,j,3]>.5)&a
    t.put(w,ic[i,j,:3],None,1,1); pic.glow(x,y,26*s,P[k][1],.5*glow,5); put(pic,t,[])
CARDS=[('elements/fire','fire'),('elements/frost','ice'),('elements/lightning','arc'),('elements/void','void'),('carriers/bolt','spark'),('modifiers/chain','spark'),('modifiers/bigger','spark'),('carriers/black_hole','void')]
def rubble(pic,cx,top,half,bottom,lights,seed=1,n=210):
    """The heap of everything the wizard ever dropped: shafts, skulls and stones"""
    rng=np.random.default_rng(seed); prof=lambda x: top+(bottom-top)*np.clip(abs(x-cx)/half,0,1)**1.5
    ground=pic.Y>prof(pic.X)+4+5*fbm(pic.X*.12,pic.Y*.12,seed,3); pic.c[ground]=OUT*.75
    items=[]
    for i in range(n):
        x=cx+rng.normal()*half*.5; y=rng.uniform(prof(x)+1,bottom+14); items.append((y,x,i))
    items.sort()
    for y,x,i in items:
        k=rng.random(); dep=np.clip((y-prof(x))/70,0,1); amb=np.array((.12,.11,.2))*(1-.4*dep)
        if k<.72:
            a=rng.uniform(-.9,.9)+(math.pi if rng.random()<.5 else 0)+(.55 if x>cx else -.55)*.8; l=rng.uniform(16,36); w=rng.uniform(1.6,3); t=Thing(x-l,y-l,2*l,2*l); c,s=math.cos(a),math.sin(a)
            u=(t.X-x)*c+(t.Y-y)*s; v=-(t.X-x)*s+(t.Y-y)*c; v=v+1.1*np.sin(u*.16+i); jag=2.6*vnoise(v*1.6+9,v*0,i); m=(abs(v)<w)&(u>-l*.6)&(u<l*.55-jag*1.6); sv=np.clip(v/w,-1,1); g=fbm(u*.2+i,sv*2,i%50,3)
            kind=P['bone'][0]*.85 if rng.random()<.2 else P['wood'][1]*1.05
            t.put(m,kind*np.where(g>.58,1.25,np.where(g<.42,.65,1))[...,None],rodn(sv,-s,c)); b=(abs(u-rng.uniform(-.3,.3)*l)<2)&(abs(v)<w+.7)
            if rng.random()<.45: t.put(b,P['spark'][0]*1.1,rodn(sv,-s,c),2)
            put(pic,t,lights,amb)
        elif k<.86: # a skull
            q=rng.uniform(.75,1.15); c_,m_=foes.art('bone_husk'); stray(pic,'bone_husk',x,y,q*.9,lights,rot=rng.uniform(-1,1),amb=amb,blind=True)
        else:
            r=rng.uniform(4,8); t=Thing(x-r*2,y-r*2,4*r,4*r); X,Y=t.X-x,t.Y-y; th=np.arctan2(Y,X); rr=r*(1+.16*np.sin(th*3+i)+.1*np.sin(th*5+i*2)); d=np.hypot(X,Y*1.3); t.put(d<rr,P['stone'][1],nrm(np.round(X/r*2)/2,np.round(Y/r*2)/2,np.full(X.shape,.6))); put(pic,t,lights,amb)
    return prof
