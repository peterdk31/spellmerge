from lib import *; from eyes import eye
W,H=340,510; K=.74
def Q(*p): return [(x*K+6,y*K+6,r*K) for x,y,r in p]
BACK=ramp('07050e','12091a','250f18','40161a','6b2a1c','a8542c','ffc08a')
FIRE=ramp('3f6b10','6aa317','9ccf22','b4e82a','dcf86a','eeffa6','ffffff')
def facet(u,v,a,seed):
    """hammer blows: flat dents, each tilted its own way"""
    best=None; bi=None
    gu,gv=np.floor(u),np.floor(v)
    for i in (-1,0,1):
        for j in (-1,0,1):
            cu=gu+i+.15+.7*hash2(gu+i,gv+j,seed); cv=gv+j+.15+.7*hash2(gu+i,gv+j,seed+1); d=(u-cu)**2+(v-cv)**2
            if best is None: best=d; du=u-cu; dv=v-cv; bi=hash2(gu+i,gv+j,seed+2); bj=hash2(gu+i,gv+j,seed+3)
            else:
                k=d<best; best=np.where(k,d,best); du=np.where(k,u-cu,du); dv=np.where(k,v-cv,dv); bi=np.where(k,hash2(gu+i,gv+j,seed+2),bi); bj=np.where(k,hash2(gu+i,gv+j,seed+3),bj)
    return a*(-.62*np.maximum(0,1-best/.30)**1.3+(bi-.5)*du*.5*np.exp(-best*2.5)+.35*vnoise(u*.6,v*.6,seed+9))
def giant():
    s=Sculpt(W,H)
    ham=lambda D,U,V,R: facet(U/54,V/40,7.5,5)
    # hollow back of the split
    s.poly([(x*K+6,y*K+6) for x,y in [(146,190),(164,176),(186,198),(214,184),(238,206),(258,180),(292,196),(296,290),(222,352),(146,290)]],-46,BACK,30,.35,lambda X,Y,d:-3*np.abs(np.sin(X/7.+2*vnoise(X/20,Y/20))))
    s.tube(Q((224,352,54),(250,436,43),(200,524,38),(236,600,29),(226,662,3)),0,COPPER,.95,ham)
    s.tube(Q((204,366,48),(126,282,42),(150,186,35),(98,98,25),(136,2,1.5)),5,COPPER,.95,ham)
    s.tube(Q((240,366,48),(312,286,41),(288,204,34),(338,132,20),(324,66,1.5)),5,COPPER,.95,ham)
    # the hard kinks were folded over: a proud seam on the outside of each
    # wires still wound round the grip, iron
    for i,y in enumerate((418,429,440,451)): 
        s.tube(Q((202-i*2,y+3,6),(248-i*1.5,y+10,6.5),(293-i*3,y-6,6)),36*K,IRON,.9)
    # torn end of the wire
    s.tube(spline(Q((290,436,5.5),(330,466,5),(316,540,5),(338,600,5),(372,622,5)),10),20,IRON,.9)
    s.tube(Q((362,612,9),(384,634,9)),26,IRON,1.); s.tube(Q((372,628,4),(368,652,1)),20,IRON,1.)
    for P,w in (([(222,346),(204,372),(230,396),(214,416)],5),([(150,214),(132,232),(140,254),(120,274)],3),([(300,268),(318,250),(312,230),(326,214)],3),([(236,462),(214,484),(230,508),(206,540),(222,566)],4)):
        D,U,V,R=s.field(Q(*[(x,y,r) for (x,y),r in zip(P,np.linspace(w,1.2,len(P)))])); k=(D<R)&(s.m>=0); s.h[k]-=8; s.gl[k]=1
    st=vnoise(s.X/6.5,s.Y/95,21)*.75+vnoise(s.X/2.6,s.Y/50,22)*.25; reg=np.zeros((H,W))
    for x,y,r in Q((126,330,70),(300,240,46),(212,560,50),(330,170,36)): reg=np.maximum(reg,1-np.hypot(s.X-x,(s.Y-y)*.7)/r)
    g=(s.m==s.mat(COPPER))&(st+.42*reg>.84); s.m[g]=s.mat(GREEN)
    return s
CX,CY=218*K+6,256*K+6
def draw(charge,rim='5a63c8'):
    s=giant(); hot=charge>0; hollow=s.m==s.mat(BACK)
    def look(rad,k1,k2,kg):
        def f(s,n):
            vx,vy=CX-s.X,CY-s.Y; d=np.hypot(vx,vy)+1; q=(n[...,0]*vx+n[...,1]*vy)/d; return k1*np.maximum(q,0)*np.exp(-(d/rad)**2)+k2*np.exp(-(d/rad)**2)+s.gl*kg
        return f
    M=[COPPER,GREEN,IRON]
    if hot: rgb,k=s.light((.45,-.62,.42),amb=.03,kd=.62,ks=.9,metal=M,inner=look(120,.66,.0,1.5),rimc=rim,lits=.38)
    else: rgb,k=s.light((-.62,-.58,.5),amb=.05,kd=.74,ks=.8,metal=M,inner=look(80,.35,0,.0),rimc=rim)
    X,Y=s.X,s.Y; n=fbm(X/14,Y/26,4,9)
    if hot:
        v=1.12-np.hypot((X-CX)/80,(Y-CY)/100)*.75+(n-.5)*1.0; rgb[hollow]=FIRE[clean(np.digitize(v,[.1,.24,.40,.60,.80,1.0]))][hollow]
    else:
        v=.80-np.hypot((X-CX)/64,(Y-CY-48)/60)*.7+(n-.5)*.5; q=hollow&(v>.36); rgb[q]=ramp('12091a','16101f','1d1a20','26301a','33490f','3f6b10','6aa317')[clean(np.digitize(v,[.42,.5,.58,.68,.8,.95]))][q]
    ex=26*K; y=CY-14
    if hot: a,b=(5,6,5.5),(-6,6,5.5); L=(.34,.34)
    else: a,b=(-9,5,10),(-10,5,11); L=(.40,.48)
    for sx,p,l,sd,sc in ((-1,a,L[0],-1,1.),(1,b,L[1],1,1.08)):
        x=CX+sx*ex; eye(rgb,x,y,24*sc,28*sc,p[0],p[1],p[2]*sc,l,.55 if hot else .24,0. if hot else .05,sd,hot=hot); k=k|(np.hypot((X-x)/(24*sc+2),(Y-y)/(28*sc+2))<1)
    return rgb,k,s
if __name__=='__main__':
    o=np.zeros((H,W*2,3))+hexc('171a38')
    for i in (0,1): r,k,s=draw(i); over(o,r,k,i*W,0)
    save(o,'t_giant.png')
