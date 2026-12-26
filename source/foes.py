from kit import *
import kit
K=.66; _s=kit.solid; _r=kit.rect
class Can(kit.Can):
    def __init__(s,w,h): super().__init__(int(w*K),int(h*K)); s.xx=s.xx/K; s.yy=s.yy/K
def solid(c,sdf,rmp,R=6,shadow=(3,5),**k): _s(c,sdf*K,rmp,R=max(2.5,R*K),shadow=None if shadow is None else (2,3),**k)
H=230; FY=214
VOID=ramp('#241a3a','#3d2b60','#5e4590','#8c6cc4','#c6aef0'); IRN=ramp('#191824','#2b2a3a','#434256','#686880','#a3a4b8'); DKW=ramp('#24141c','#3f2229','#613434','#86503f','#b98058')
ICE=ramp('#1b3350','#2b5478','#4585a8','#82c4d8','#dff6f8')
def eyes(c,x,y,d,rx=9,ry=8,col='#ffe9a0',ir='#c94a2a',tilt=.5):
    for s in(-1,1):
        X,Y=c.xx-x-s*d,c.yy-y; e=circ(c.xx,c.yy,x+s*d,y,rx,ry); cut=(-ry*.35-s*X*tilt)-Y   # brow falls to the middle
        m=np.maximum(e,cut); c.put(m<2.6,INK); c.put(m<0,hx(col)); c.put((m<0)&(np.hypot(X+s*1.5,(Y-1)/1.9)<2.7),hx(ir)); c.put((m<0)&(np.hypot(X+s*1.5,(Y-1)/2.2)<1.3),INK)
def shaft(c,x,y0,rm=DKW,r=9,bands=(),bm=BRASS):
    solid(c,capsule(c.xx,c.yy,x,y0,x,FY-16,r,r*.86),rm,R=r,shadow=None); solid(c,np.maximum(capsule(c.xx,c.yy,x,FY-18,x,FY-2,r*.8,1.5),0*c.xx-9),bm,R=5,shadow=None)
    for b in bands: solid(c,rect(c,x,b,r*2+7,9,0,3)[0],bm,R=4,shadow=None)
def candelabra():
    c=Can(200,H); x=100; xx,yy=c.xx,c.yy
    shaft(c,x,96,BRASS*.82,8,(150,196)); 
    for s in(-1,1):   # arms like antlers
        a=np.where(yy>78,np.abs(np.hypot(xx-x-s*31,(yy-78))-31)-6.5,99); solid(c,np.where((xx-x)*s>-2,a,99),BRASS*.95,R=6,shadow=None)
        solid(c,circ(xx,yy,x+s*62,76,19,7),BRASS,R=5,shadow=None)
    solid(c,smin([circ(xx,yy,x,100,25,24),circ(xx,yy,x,122,13,11)],6),BRASS,R=16,shadow=None)
    for k,h in((-62,34),(0,26),(62,28)):
        b=76 if k else 78; solid(c,rect(c,x+k,b-h/2-2,20 if k else 24,h+4,0,5)[0],W_IV,R=8,shadow=None)
        for j,(dx,l) in enumerate(((-9,26),(2,14),(9,34))): solid(c,capsule(xx,yy,x+k+dx,b-6,x+k+dx,b+l*(.7 if k else .3),4.5,3.6),W_IV*.96,R=4,shadow=None)
        flame(c,x+k,b-h-2,1.7)
    eyes(c,x,101,10,8.5,8); c.outline(); c.save('f_candelabra.png')
def duster():
    c=Can(200,H); x=100; xx,yy=c.xx,c.yy; r=np.random.default_rng(5)
    shaft(c,x,120,DKW,8,(140,152,198),BRASS)
    # plumes: a great soft ball, dropping at the rim
    P=[]
    for k in range(15): a=-3.5+k*.51; P.append((x+50*np.cos(a),78+40*np.sin(a),a,25,20))
    for px,py,a,rx,ry in sorted(P,key=lambda p:p[1]):
        tip=(px+24*np.cos(a),py+16*np.sin(a)+24); s=smin([circ(xx,yy,px,py,rx,ry),capsule(xx,yy,px,py,*tip,15,5)],6)+1.8*np.sin((xx*np.cos(a)+yy*np.sin(a))*.45+4*np.sin(a*5)); solid(c,s,VOID*.92,R=15,shadow=None,out=False); c.put((s>=0)&(s<1.4)&(c.c[...,3]>0),VOID[0]); c.put((np.abs((xx-px)*np.sin(a)-(yy-py)*np.cos(a))<1)&(s<-4),VOID[3]*.8)
    m=smin([circ(xx,yy,x+k,84+j,26,22) for k,j in((-22,0),(22,0),(0,-14),(0,12))],9)+3*np.sin(np.arctan2(yy-84,xx-x)*11); solid(c,m,VOID*1.06,R=24,shadow=None,out=False); c.put((m>=0)&(m<1.5),VOID[0])
    eyes(c,x,86,15,11,10,'#ffd6fb','#8a2a9a'); c.outline(); c.save('f_duster.png')
def knocker():
    c=Can(200,H); x=100; xx,yy=c.xx,c.yy
    shaft(c,x,90,IRN,9,(188,),BRASS)
    pl=np.maximum(circ(xx,yy,x,58,50,46),-(yy-16)); solid(c,pl,DKW,R=10,shadow=None); solid(c,np.maximum(pl,-(pl+9)),IRN*1.1,R=5,shadow=None)
    for a in np.linspace(0,6.28,10)[:-1]: solid(c,np.hypot(xx-x-45*np.cos(a+.35),yy-58-41*np.sin(a+.35))-4.5,BRASS,R=4,shadow=None)
    # a brass face with a ring through it
    f=smin([circ(xx,yy,x,62,33,28),circ(xx,yy,x,84,20,16),circ(xx,yy,x-30,30,11,14),circ(xx,yy,x+30,30,11,14)],7); solid(c,f,BRASS,R=20,shadow=(2,4))
    for s in(-1,1): solid(c,capsule(xx,yy,x+s*26,50,x+s*5,58,7,5),BRASS*1.05,R=6,shadow=None)
    rg=np.abs(np.hypot((xx-x),yy-126)-42)-8; solid(c,rg,BRASS*1.02,R=8,shadow=(3,5)); solid(c,circ(xx,yy,x,168,17,13),BRASS,R=9,shadow=None); solid(c,circ(xx,yy,x,83,15,10),BRASS*.95,R=8,shadow=None)
    eyes(c,x,66,13,9,8); c.outline(); c.save('f_knocker.png')
def latchkey():
    c=Can(200,H); x=100; xx,yy=c.xx,c.yy
    shaft(c,x,84,IRN*1.1,10,(104,118),IRN*1.25)
    # the bow: three lobes
    lob=smin([circ(xx,yy,x-32,66,27,26),circ(xx,yy,x+32,66,27,26),circ(xx,yy,x,34,28,27),circ(xx,yy,x,66,24,24)],5); hol=np.min([np.hypot(xx-x+33,yy-66)-11,np.hypot(xx-x-33,yy-66)-11,np.hypot(xx-x,yy-31)-11.5],axis=0); solid(c,np.maximum(lob,-hol),IRN*1.25,R=9,shadow=None)
    # the bit, near the foot, cut like teeth
    b=rect(c,x+31,176,46,46,0,2)[0]; b=np.maximum(b,-rect(c,x+42,164,26,7,0,0)[0]); b=np.maximum(b,-rect(c,x+30,186,9,16,0,0)[0]); b=np.maximum(b,-rect(c,x+54,188,14,8,0,0)[0]); solid(c,b,IRN*1.25,R=6,shadow=None)
    n=noise(c.h,c.w,14,3,2); mm=(c.c[...,3]>0)&(n>.7)&(c.c[...,0]>40); c.c[mm,:3]=c.c[mm,:3]*np.array([1.05,.72,.55]); 
    solid(c,circ(xx,yy,x,68,20,17),IRN*1.4,R=10,shadow=None); eyes(c,x,69,9,7.5,7); c.outline(); c.save('f_latchkey.png')
def globe():
    c=Can(200,H); x=100; xx,yy=c.xx,c.yy
    shaft(c,x,130,DKW,12,(196,),BRASS)
    solid(c,np.maximum(circ(xx,yy,x,150,50,30),132-yy),DKW*1.1,R=12,shadow=None); solid(c,rect(c,x,134,112,14,0,5)[0],BRASS,R=6,shadow=None)
    d=np.hypot(xx-x,yy-74); g=np.maximum(d-60,yy-130); c.put(g<2.5,INK); q=np.clip(((yy-14)/118*4+(noise(c.h,c.w,20,2)-.5)).astype(int),0,3); c.put(g<0,ramp('#152b46','#1f4060','#2d5c7c','#3d7898')[q])
    # his own castle in it, and snow
    cs=np.min([rect(c,x-26,92,18,44,0,0)[0],rect(c,x+28,86,20,58,0,0)[0],rect(c,x,102,64,30,0,0)[0]]+[np.maximum(np.abs(xx-a)-(yy-t)*.55,yy-b) for a,t,b in((x-26,48,70),(x+28,34,58))],axis=0); m=g<-3; c.put(m&(cs<0),hx('#0f1a30'))
    c.put(m&(np.abs(xx-x-28)<2.5)&(np.abs(yy-76)<4),hx('#ffd070')); sn=circ(xx,yy,x,130,60,18)+3*np.sin(xx*.16); c.put(m&(sn<0),ICE[4]); c.put(m&(sn<0)&(sn>-3),ICE[3])
    r=np.random.default_rng(2)
    for _ in range(46): a,b=r.uniform(-55,55),r.uniform(-52,44); c.put(m&(np.hypot(xx-x-a,yy-74-b)<r.uniform(1.2,2.8)),ICE[4])
    c.put((g<-4)&(np.abs(d-51)<3.4)&(xx-x<-20)&(yy<62),hx('#e8fbff')); c.put((g<0)&(g>-3),ICE[2])
    eyes(c,x,146,14,9.5,8.5,'#d8fbff','#2a6a9a'); c.outline(); c.save('f_globe.png')
for f in(candelabra,duster,knocker,latchkey,globe): f()
from PIL import Image
S=Image.new('RGBA',(1500,460),(62,54,70,255))
for i,n in enumerate(('candelabra','duster','knocker','latchkey','globe')):
    im=Image.open(f'f_{n}.png'); im=im.resize((im.width*3,im.height*3),0); S.alpha_composite(im,(i*290-30 if i else 0,0))
S.save('foes_sheet.png')
