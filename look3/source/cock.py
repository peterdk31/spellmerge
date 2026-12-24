from lib import *; from eyes import eye,dizzy
W,H=390,350
LEATHER=ramp('0d0710','20111a','3a1f22','5c3429','84523a','b98a62','f0d8b0')
BRASS=ramp('1a0d0a','452310','8a5417','cf8f24','f3c84a','ffeda0','fffbe6')
RED=ramp('14060d','3a0c16','741a22','b92f2a','ee6a3a','ffb98a','fff3e0')
class SC(Sculpt):
    K=.42; ox=50; oy=20
    def tr(s,p): return [((q[0])*s.K+s.ox,q[1]*s.K+s.oy)+tuple(v*s.K for v in q[2:]) for q in p]
    def tube(s,p,z,*a,**k): return super().tube(s.tr(p),z*s.K,*a,**k)
    def poly(s,p,z,r,bev=8,*a,**k): return super().poly(s.tr(p),z*s.K,r,bev*s.K,*a,**k)
    def ball(s,x,y,z,r,*a,**k): (x,y),=s.tr([(x,y)]); return super().ball(x,y,z*s.K,r*s.K,*a,**k)
def sickle(s,p,r,z,m,seed):
    P=spline(p,12); n=len(P); t=np.linspace(0,1,n); w=r*np.minimum(1,(t*5+.25))*np.sqrt(np.maximum(1-t**2.6,0))+.8
    def b(D,U,V,R): return -.10*D*1.0+1.3*np.abs(np.sin(U/4.6-np.abs(V)/3.4))*(D>2.5)*(D<R-2)-3.*(np.abs(V)<1.3)
    return s.tube(np.column_stack([P,w]),z,m,.42,b)
def cock(state):
    crow=state=='charged'; daze=state=='daze'
    s=SC(W,H)
    # tail: great blades of green sheet copper, one for each charge, fanned when it crows
    f=1. if crow else 0.
    A=lambda a,b:a+(b-a)*f
    T=[([(360,356),(A(470,452),A(300,262)),(A(540,500),A(286,150)),(A(596,566),A(330,96)),(A(612,622),A(400,130))],25),
       ([(356,350),(A(456,432),A(250,220)),(A(530,470),A(214,100)),(A(592,520),A(244,40)),(A(622,584),A(308,46))],27),
       ([(356,336),(A(430,404),A(212,190)),(A(492,418),A(160,70)),(A(556,446),A(170,14)),(A(600,500),A(222,12))],25),
       ([(398,366),(A(466,480),A(350,310)),(A(520,548),A(350,232)),(A(560,606),A(388,222)),(A(572,632),A(440,266))],22),
       ([(400,378),(A(450,486),A(394,360)),(A(490,556),A(402,322)),(A(520,604),A(440,344))],18)]
    if daze: T=[([(360,356),(440,372),(520,450),(560,560)],28),([(356,350),(450,336),(556,400),(624,520)],28),([(356,336),(440,300),(560,320),(660,430)],27),([(398,366),(430,420),(470,500),(476,584)],24),([(400,378),(410,440),(420,520),(404,590)],20)]
    for i,(p,r) in enumerate((T[4],T[3],T[0],T[1],T[2]) ): sickle(s,p,r,-40+i*7,GREEN if i%2==0 else COPPER,i)
    # the staff it all sits on
    s.tube([(214,694,2),(236,648,20),(286,584,25),(334,520,28),(354,456,36),(330,388,56)],0,COPPER,.95,lambda D,U,V,R:1.4*np.sin((U+V*1.2)/5.5))
    s.tube([(254,625,27),(286,584,29),(322,537,31)],10,LEATHER,.3,lambda D,U,V,R:2.6*np.abs(np.sin((U+V*.7)/4.2)))
    s.tube(spline([(344,520,6),(392,548,6),(376,600,5.5),(410,640,5.5),(448,650,5.5)],10),20,IRON,.9); s.tube([(438,642,11),(470,660,11)],24,IRON,1.)
    for a,b in (((318,474),(388,464)),((308,494),(382,490)),((216,630),(262,656))): s.tube([(a[0],a[1],7),(b[0],b[1],7)],34,IRON,.9)
    # body: one proud egg, chest out
    body=spline([(214,300),(236,370),(300,408),(372,394),(420,350),(396,316),(340,300),(300,262),(268,226),(222,240),(214,300)],8)
    hx,hy=(118,452) if daze else (A(178,176),A(150,92))
    def scal(X,Y,d): 
        v=(Y*.9+X*.35)/16.; u=(X*.9-Y*.35)/16.+.5*(np.floor(v)%2); fx=u-np.floor(u)-.5; fy=v-np.floor(v); return -4.2*smooth(.78,.98,fy+1.4*fx*fx)+2.2*fy
    s.poly(body,-4,COPPER,64,1.,scal)
    # neck and head
    def hack(D,U,V,R): a=(U/21.); b=V/15.+.5*(np.floor(a)%2); fx=b-np.floor(b)-.5; fy=a-np.floor(a); return 5.0*smooth(.0,.20,fy-1.5*fx*fx)-3.6*fy
    s.tube(spline([(296,340,68),(246,276,64),*([(178,268,52),(128,330,46)] if daze else [(A(204,214),204,47)]),(hx,hy,42)],10),16,COPPER,.95,hack)
    # wing: folded plate, thrown open when it crows
    if daze: w=[([(306,316),(330,390),(330,470),(300,540)],24),([(302,330),(300,400),(286,470),(250,520)],22)]
    elif crow: w=[([(352,322),(400,250),(470,232),(520,262)],24),([(350,334),(410,286),(478,284),(520,318)],23),([(346,346),(406,326),(466,338),(498,376)],21),([(340,356),(388,362),(432,386),(452,420)],19)]
    else: w=[([(306,316),(356,318),(410,334),(446,372)],18),([(302,330),(346,340),(396,360),(424,396)],18),([(298,344),(338,358),(376,384),(394,414)],17)]
    for i,(p,r) in enumerate(reversed(w)): sickle(s,p,r,52+i*7,COPPER,9+i)
    s.ball(318,330,58,27,COPPER)
    s.ball(318,330,84,9,BRASS)
    # comb: a crown of spikes, the thing the lightning comes to
    c=[(-34,-20),(-44,-58),(-20,-40),(-14,-88),(6,-46),(24,-92),(28,-40),(58,-66),(44,-16),(58,8),(30,6),(0,-14)]
    if crow: c=[(-34,-22),(-58,-72),(-22,-46),(-22,-112),(4,-50),(28,-116),(32,-42),(74,-84),(50,-16),(74,6),(34,8),(0,-14)]
    s.poly([(hx+x,hy+y) for x,y in c],18,RED,13,.8)
    s.ball(hx,hy,24,50,COPPER,1.)
    # beak and wattles
    if crow:
        s.poly(spline([(hx-16,hy-26),(hx-52,hy-50),(hx-92,hy-62),(hx-122,hy-52),(hx-96,hy-34),(hx-58,hy-12),(hx-20,hy+8),(hx-16,hy-26)],6),52,BRASS,15,1.); s.poly(spline([(hx-14,hy+12),(hx-46,hy+22),(hx-80,hy+46),(hx-60,hy+56),(hx-24,hy+44),(hx-10,hy+30),(hx-14,hy+12)],6),50,BRASS,12,1.)
        s.poly(spline([(hx-14,hy+42),(hx-34,hy+66),(hx-26,hy+96),(hx-6,hy+78),(hx,hy+44)],6),56,RED,10,1.)
    else:
        s.poly(spline([(hx-16,hy-18),(hx-50,hy-16),(hx-84,hy+4),(hx-100,hy+38),(hx-72,hy+24),(hx-40,hy+22),(hx-16,hy+20),(hx-16,hy-18)],6),52,BRASS,16,1.); s.poly(spline([(hx-18,hy+18),(hx-52,hy+24),(hx-58,hy+34),(hx-34,hy+38),(hx-14,hy+32),(hx-18,hy+18)],6),46,BRASS,8,1.)
        s.poly(spline([(hx-14,hy+32),(hx-34,hy+58),(hx-24,hy+90),(hx-4,hy+70),(hx,hy+34)],6),56,RED,10,1.)
    st=vnoise(s.X/6,s.Y/80,31)*.8+vnoise(s.X/2.5,s.Y/40,32)*.2; reg=np.maximum(1-np.hypot(s.X-330,(s.Y-400)*.8)/90,1-np.hypot(s.X-262,s.Y-270)/60)
    g=(s.m==s.mat(COPPER))&(st+.35*reg>.92); s.m[g]=s.mat(GREEN)
    if daze: s.dz=1
    return s,hx*s.K+s.ox,hy*s.K+s.oy
def draw(state):
    crow=state=='charged'; s,hx,hy=cock(state); M=[COPPER,GREEN,IRON,RED,BRASS]
    if crow:
        mx,my=hx-50,hy-4
        def inner(s,n):
            o=0
            for x,y,r,a in ((mx,my,120,1.2),(hx+4,hy-90,150,.9)):
                vx,vy=x-s.X,y-s.Y; d=np.hypot(vx,vy)+1; o=o+a*np.maximum((n[...,0]*vx+n[...,1]*vy)/d,0)*np.exp(-(d/r)**2)
            return o+.35*np.exp(-(np.hypot(mx-s.X,my-s.Y)/60)**2)
        rgb,k=s.light((-.35,-.72,.42),amb=.13,kd=.66,ks=.9,metal=M,inner=inner,lits=.5)
        X,Y=s.X,s.Y; im=Image.new('L',(W,H)); ImageDraw.Draw(im).polygon([(hx-6,hy-8),(hx-36,hy-9),(hx-31,hy+17),(hx-6,hy+15)],fill=1); g=(np.asarray(im)>0)&~(s.m>=0); rgb[g]=RED[1]; rgb[g&(np.hypot(X-hx+17,(Y-hy-5))<13)]=LIME; rgb[g&(np.hypot(X-hx+14,Y-hy-5)<8)]=PALE; k=k|g
    else: rgb,k=s.light((-.62,-.58,.5),amb=.05,kd=.74,ks=.8,metal=M)
    X,Y=s.X,s.Y
    if crow: E=((-21,-20,20,24,-2,3,6,.30,-.5),(20,-17,29,33,-6,4,7.5,.30,.5))
    else: E=((-21,-14,20,24,-7,5,10,.36,-.1),(20,-11,29,33,-11,7,13,.42,.14))
    E=[(hx+e[0]*.50,hy+e[1]*.47)+tuple(v*.49 for v in e[2:7])+e[7:] for e in E]
    for x,y,rx,ry,px,py,pr,l,t in E:
        if state=='daze': dizzy(rgb,x,y,rx,ry,x)
        else: eye(rgb,x,y,rx,ry,px,py,pr,l,abs(t),0.,-1 if t<0 else 1,hot=crow)
        k=k|(np.hypot((X-x)/(rx+2),(Y-y)/(ry+2))<1)
    T=lambda x,y:(x*s.K+s.ox,y*s.K+s.oy)
    if state=='calm': rgb,k=rest(rgb,k,[((hx-6,hy-40),(hx+12,hy-42)),((hx+12,hy-42),(hx+27,hy-30)),(T(540,286),T(610,330))],3)
    return rgb,k,dict(tip=(hx+14,hy-54),tip2=T(308,46),l=T(214,330),r=T(390,440),foot=T(214,694),tail=[T(308,46),T(400,130),T(440,266)])
