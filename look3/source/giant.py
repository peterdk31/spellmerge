from lib import *; from eyes import eye,dizzy
import re,inspect
W,H=380,340; K=.425; OX,OY=84,20; FX,FY=222,662
BACK=ramp('07050e','12091a','250f18','40161a','6b2a1c','a8542c','ffc08a')
FIRE=ramp('3f6b10','6aa317','9ccf22','b4e82a','dcf86a','eeffa6','ffffff')
def facet(u,v,a,seed):
    best=None; gu,gv=np.floor(u),np.floor(v)
    for i in (-1,0,1):
        for j in (-1,0,1):
            cu=gu+i+.15+.7*hash2(gu+i,gv+j,seed); cv=gv+j+.15+.7*hash2(gu+i,gv+j,seed+1); d=(u-cu)**2+(v-cv)**2
            if best is None: best=d; du=u-cu; dv=v-cv; bi=hash2(gu+i,gv+j,seed+2); bj=hash2(gu+i,gv+j,seed+3)
            else:
                k=d<best; best=np.where(k,d,best); du=np.where(k,u-cu,du); dv=np.where(k,v-cv,dv); bi=np.where(k,hash2(gu+i,gv+j,seed+2),bi); bj=np.where(k,hash2(gu+i,gv+j,seed+3),bj)
    return a*(-.62*np.maximum(0,1-best/.30)**1.3+(bi-.5)*du*.5*np.exp(-best*2.5)+.35*vnoise(u*.6,v*.6,seed+9))
POSE={ # lean, left horn, right horn
 'calm':(.13,((206,372,54),(138,282,50),(176,186,42),(138,96,30),(196,-6,2)),((238,372,54),(300,286,50),(262,200,41),(300,130,27),(262,58,2))),
 'charged':(-.10,((200,372,56),(98,282,52),(92,178,44),(6,92,31),(28,-34,2)),((244,372,56),(344,284,52),(352,192,43),(442,112,30),(424,2,2))),
 'daze':(.30,((206,372,54),(128,322,50),(52,352,42),(14,440,30),(40,548,3)),((238,372,54),(322,318,50),(404,352,42),(446,440,29),(420,548,3)))}
def draw(state):
    lean,L,R=POSE[state]; c,sn=math.cos(lean),math.sin(lean)
    def Q(*p): return [(((x-FX)*c-(y-FY)*sn+FX)*K+OX,((x-FX)*sn+(y-FY)*c+FY)*K+OY,r*K) for x,y,r in p]
    s=Sculpt(W,H); ham=lambda D,U,V,R:facet(U/32,V/24,5,5)
    s.poly([q[:2] for q in Q(*[(x,y,1) for x,y in [(150,206),(168,186),(190,206),(214,192),(238,212),(258,188),(290,206),(296,300),(222,362),(146,300)]])],-24,BACK,14,.35)
    s.tube(Q((224,356,62),(262,436,54),(190,530,46),(238,610,34),(222,664,3)),0,COPPER,.95,ham)
    s.tube(Q(*L),3,COPPER,.95,ham); s.tube(Q(*R),3,COPPER,.95,ham)
    for i,y in enumerate((430,446,462)): s.tube(Q((200-i*4,y+4,8),(252-i*6,y+14,8.5),(312-i*8,y-8,8)),44*K,IRON,.9)
    s.tube(spline(Q((306,440,8),(352,470,7.5),(340,540,7),(372,600,7),(420,622,7)),10),12,IRON,.9); s.tube(Q((408,612,13),(440,634,13)),16,IRON,1.)
    for P,w in (([(222,352),(200,384),(236,410),(214,432)],8),([(250,470),(212,500),(228,530),(196,556),(224,590)],7)):
        D,U,V,RR=s.field(Q(*[(x,y,r) for (x,y),r in zip(P,np.linspace(w,3,len(P)))])); k=(D<RR)&(s.m>=0); s.h[k]-=6; s.gl[k]=1
    st=vnoise(s.X/4.5,s.Y/60,21); reg=fbm(s.X/40,s.Y/40,3,4); g=(s.m==s.mat(COPPER))&(st+.5*reg>1.24); s.m[g]=s.mat(GREEN)
    (CX,CY,_),=Q((220,262,1)); hot=state=='charged'; hollow=s.m==s.mat(BACK); M=[COPPER,GREEN,IRON]
    def inner(s,n):
        vx,vy=CX-s.X,CY-s.Y; d=np.hypot(vx,vy)+1; q=(n[...,0]*vx+n[...,1]*vy)/d; return .72*np.maximum(q,0)*np.exp(-(d/76)**2)+s.gl*1.5
    if hot: rgb,k=s.light((.45,-.62,.42),amb=.04,kd=.64,ks=.9,metal=M,inner=inner,lits=.38); rgb[hollow]=FIRE[clean(np.digitize(1.1-np.hypot(s.X-CX,s.Y-CY)/60+(fbm(s.X/9,s.Y/16,3,9)-.5)*.8,[.1,.24,.4,.6,.8,1.]))][hollow]
    else: rgb,k=s.light((-.62,-.58,.5),amb=.05,kd=.74,ks=.8,metal=M)
    for sd,sc in ((-1,.96),(1,1.06)):
        (x,y,_),=Q((220+sd*30,254,1)); rx,ry=13.5*sc,15.5*sc
        if state=='daze': dizzy(rgb,x,y,rx,ry,sd)
        elif hot: eye(rgb,x,y,rx,ry,-3*sd,3,3.4,.32,.55,0.,sd,hot=True)
        else: eye(rgb,x,y,rx,ry,-5,3,5.6*sc,.42,.26,.05,sd)
        k=k|(np.hypot((s.X-x)/(rx+2),(s.Y-y)/(ry+2))<1)
    a=Q(L[-1],R[-1],L[1],R[1],(222,664,1)); 
    if state=='calm': rgb,k=rest(rgb,k,[(a[0][:2],a[1][:2]),((a[0][0]-4,a[0][1]+16),(a[1][0]-6,a[1][1]+10))],4,3.)
    return rgb,k,dict(tip=a[0][:2],tip2=a[1][:2],l=a[2][:2],r=a[3][:2],foot=a[4][:2])
