from lib import *; from eyes import eye
W,H=530,520
BRASS=ramp('1a0d0a','452310','8a5417','cf8f24','f3c84a','ffeda0','fffbe6')
RED=ramp('14060d','3a0c16','741a22','b92f2a','ee6a3a','ffb98a','fff3e0')
class SC(Sculpt):
    K=.67; ox=60; oy=14
    def tr(s,p): return [((q[0])*s.K+s.ox,q[1]*s.K+s.oy)+tuple(v*s.K for v in q[2:]) for q in p]
    def tube(s,p,z,*a,**k): return super().tube(s.tr(p),z*s.K,*a,**k)
    def poly(s,p,z,r,bev=8,*a,**k): return super().poly(s.tr(p),z*s.K,r,bev*s.K,*a,**k)
    def ball(s,x,y,z,r,*a,**k): (x,y),=s.tr([(x,y)]); return super().ball(x,y,z*s.K,r*s.K,*a,**k)
def sickle(s,p,r,z,m,seed):
    P=spline(p,12); n=len(P); t=np.linspace(0,1,n); w=r*np.minimum(1,(t*5+.25))*np.sqrt(np.maximum(1-t**2.6,0))+.8
    def b(D,U,V,R): return -.10*D*1.0+1.3*np.abs(np.sin(U/4.6-np.abs(V)/3.4))*(D>2.5)*(D<R-2)-3.*(np.abs(V)<1.3)
    return s.tube(np.column_stack([P,w]),z,m,.42,b)
def cock(crow):
    s=SC(W,H)
    # tail: great blades of green sheet copper, one for each charge, fanned when it crows
    f=1. if crow else 0.
    A=lambda a,b:a+(b-a)*f
    T=[([(360,356),(A(470,452),A(300,262)),(A(540,500),A(286,150)),(A(596,566),A(330,96)),(A(612,622),A(400,130))],25),
       ([(356,350),(A(456,432),A(250,220)),(A(530,470),A(214,100)),(A(592,520),A(244,40)),(A(622,584),A(308,46))],27),
       ([(356,336),(A(430,404),A(212,190)),(A(492,418),A(160,70)),(A(556,446),A(170,14)),(A(600,500),A(222,12))],25),
       ([(398,366),(A(466,480),A(350,310)),(A(520,548),A(350,232)),(A(560,606),A(388,222)),(A(572,632),A(440,266))],22),
       ([(400,378),(A(450,486),A(394,360)),(A(490,556),A(402,322)),(A(520,604),A(440,344))],18)]
    for i,(p,r) in enumerate((T[4],T[3],T[0],T[1],T[2]) ): sickle(s,p,r,-40+i*7,GREEN if i%2==0 else COPPER,i)
    # the staff it all sits on
    s.tube([(322,738,2),(320,690,22),(328,610,25),(318,520,27),(323,440,30),(322,380,42)],0,COPPER,.95,lambda D,U,V,R:1.4*np.sin((U+V*1.2)/5.5))
    for y in (424,436,560,572,584,684): s.tube([(293,y,6),(351,y,6)],27,IRON,.9)
    # body: one proud egg, chest out
    body=spline([(214,300),(236,370),(300,408),(372,394),(420,350),(396,316),(340,300),(300,262),(268,226),(222,240),(214,300)],8)
    hx,hy=A(214,196),A(138,122)
    def scal(X,Y,d): 
        v=(Y*.9+X*.35)/24.; u=(X*.9-Y*.35)/24.+.5*(np.floor(v)%2); fx=u-np.floor(u)-.5; fy=v-np.floor(v); return -4.2*smooth(.78,.98,fy+1.4*fx*fx)+2.2*fy
    s.poly(body,-4,COPPER,64,1.,scal)
    # neck and head
    def hack(D,U,V,R): a=(U/27.); b=V/19.+.5*(np.floor(a)%2); fx=b-np.floor(b)-.5; fy=a-np.floor(a); return 5.0*smooth(.0,.20,fy-1.5*fx*fx)-3.6*fy
    s.tube(spline([(290,340,58),(252,268,56),(A(232,232),204,43),(hx,hy,37)],10),16,COPPER,.95,hack)
    # wing: folded plate, thrown open when it crows
    if crow: w=[([(352,322),(400,250),(470,232),(520,262)],24),([(350,334),(410,286),(478,284),(520,318)],23),([(346,346),(406,326),(466,338),(498,376)],21),([(340,356),(388,362),(432,386),(452,420)],19)]
    else: w=[([(306,316),(356,318),(410,334),(446,372)],18),([(302,330),(346,340),(396,360),(424,396)],18),([(298,344),(338,358),(376,384),(394,414)],17)]
    for i,(p,r) in enumerate(reversed(w)): sickle(s,p,r,52+i*7,COPPER,9+i)
    s.ball(318,330,58,27,COPPER)
    s.ball(318,330,84,9,BRASS)
    # comb: a crown of spikes, the thing the lightning comes to
    c=[(-34,-20),(-44,-58),(-20,-40),(-14,-88),(6,-46),(24,-92),(28,-40),(58,-66),(44,-16),(58,8),(30,6),(0,-14)]
    if crow: c=[(-34,-22),(-58,-72),(-22,-46),(-22,-112),(4,-50),(28,-116),(32,-42),(74,-84),(50,-16),(74,6),(34,8),(0,-14)]
    s.poly([(hx+x,hy+y) for x,y in c],18,RED,13,.8)
    s.ball(hx,hy,24,44,COPPER,1.)
    # beak and wattles
    if crow:
        s.poly(spline([(hx-16,hy-26),(hx-52,hy-50),(hx-92,hy-62),(hx-122,hy-52),(hx-96,hy-34),(hx-58,hy-12),(hx-20,hy+8),(hx-16,hy-26)],6),52,BRASS,15,1.); s.poly(spline([(hx-14,hy+12),(hx-46,hy+22),(hx-80,hy+46),(hx-60,hy+56),(hx-24,hy+44),(hx-10,hy+30),(hx-14,hy+12)],6),50,BRASS,12,1.)
        s.poly(spline([(hx-14,hy+42),(hx-34,hy+66),(hx-26,hy+96),(hx-6,hy+78),(hx,hy+44)],6),56,RED,10,1.)
    else:
        s.poly(spline([(hx-16,hy-18),(hx-50,hy-16),(hx-84,hy+4),(hx-100,hy+38),(hx-72,hy+24),(hx-40,hy+22),(hx-16,hy+20),(hx-16,hy-18)],6),52,BRASS,16,1.); s.poly(spline([(hx-18,hy+18),(hx-52,hy+24),(hx-58,hy+34),(hx-34,hy+38),(hx-14,hy+32),(hx-18,hy+18)],6),46,BRASS,8,1.)
        s.poly(spline([(hx-14,hy+32),(hx-34,hy+58),(hx-24,hy+90),(hx-4,hy+70),(hx,hy+34)],6),56,RED,10,1.)
    st=vnoise(s.X/6,s.Y/80,31)*.8+vnoise(s.X/2.5,s.Y/40,32)*.2; reg=np.maximum(1-np.hypot(s.X-330,(s.Y-400)*.8)/90,1-np.hypot(s.X-262,s.Y-270)/60)
    g=(s.m==s.mat(COPPER))&(st+.35*reg>.92); s.m[g]=s.mat(GREEN)
    return s,hx*s.K+s.ox,hy*s.K+s.oy
def draw(crow):
    s,hx,hy=cock(crow); M=[COPPER,GREEN,IRON,RED,BRASS]
    if crow:
        mx,my=hx-50,hy-4
        def inner(s,n):
            o=0
            for x,y,r,a in ((mx,my,120,1.2),(hx+4,hy-90,150,.9)):
                vx,vy=x-s.X,y-s.Y; d=np.hypot(vx,vy)+1; o=o+a*np.maximum((n[...,0]*vx+n[...,1]*vy)/d,0)*np.exp(-(d/r)**2)
            return o+.35*np.exp(-(np.hypot(mx-s.X,my-s.Y)/60)**2)
        rgb,k=s.light((-.35,-.72,.42),amb=.13,kd=.66,ks=.9,metal=M,inner=inner,lits=.5)
        X,Y=s.X,s.Y; im=Image.new('L',(W,H)); ImageDraw.Draw(im).polygon([(hx-8,hy-10),(hx-46,hy-12),(hx-40,hy+22),(hx-8,hy+20)],fill=1); g=(np.asarray(im)>0)&~(s.m>=0); rgb[g]=RED[1]; rgb[g&(np.hypot(X-hx+22,(Y-hy-6))<17)]=LIME; rgb[g&(np.hypot(X-hx+18,Y-hy-6)<11)]=PALE; k=k|g
    else: rgb,k=s.light((-.62,-.58,.5),amb=.05,kd=.74,ks=.8,metal=M)
    X,Y=s.X,s.Y
    if crow: E=((-21,-20,20,24,-2,3,6,.30,-.5),(20,-17,29,33,-6,4,7.5,.30,.5))
    else: E=((-21,-14,20,24,-7,5,10,.36,-.1),(20,-11,29,33,-11,7,13,.42,.14))
    E=[(hx+e[0]*.67,hy+e[1]*.67)+tuple(v*.72 for v in e[2:7])+e[7:] for e in E]
    for x,y,rx,ry,px,py,pr,l,t in E: eye(rgb,x,y,rx,ry,px,py,pr,l,abs(t),0.,-1 if t<0 else 1,hot=bool(crow)); k=k|(np.hypot((X-x)/(rx+2),(Y-y)/(ry+2))<1)
    return rgb,k,s,(hx,hy)
if __name__=='__main__':
    o=np.zeros((H,W*2,3))+hexc('171a38')
    for i in (0,1): r=draw(i); over(o,r[0],r[1],i*W,0)
    save(o,'t_cock.png')
