import sys; sys.path.insert(0,'/home/user/spellmerge/tools')
import numpy as np
from scipy import ndimage as nd
from castle_art.kit import *
from PIL import Image
def f(*c): return np.array(c)*255
# his colours, from the approved design (night.gdshader)
NIGHT=np.array([f(.060,.050,.105),f(.106,.086,.180),f(.176,.145,.286),f(.255,.212,.38),f(.40,.345,.55)])
SKIN=ramp("#4a2a3c","#7d4a4e","#b98270","#e3b795","#f8dfc0")
BEARD=ramp("#6e6480","#9a90ac","#cdc7e8","#f4f1f6")
def T(p,at,turn,k):
    c,s=np.cos(turn),np.sin(turn); return (at[0]+k*(p[0]*c-p[1]*s), at[1]+k*(p[0]*s+p[1]*c))
FEEL=dict(fingers=[(-46,-6,.42,(56,40,30),(.0,.10,.25)),(-18,8,.14,(66,46,32),(.0,-.02,.1)),(12,8,-.10,(62,44,32),(.0,-.06,-.1)),(38,-4,-.36,(48,34,28),(0,-.08,-.2))],thumb=(-52,-74,1.05,(54,44),(0,-.45)))
def seg(base,ang,lens,bends):
    pts=[base]; a=ang
    for l,b in zip(lens,bends):
        a+=b; pts.append((pts[-1][0]-np.sin(a)*l,pts[-1][1]+np.cos(a)*l))
    return pts
def finger(sh,pts,rs,k,at,turn,nail=True,ink=False,shadow=None):
    P=[T(p,at,turn,k) for p in pts]
    caps=[capsule(sh.xx,sh.yy,*P[i],*P[i+1],rs[i]*k,rs[i+1]*k) for i in range(len(P)-1)]
    knobs=[np.hypot(sh.xx-P[i][0],sh.yy-P[i][1])-rs[i]*k*1.13 for i in range(1,len(P)-1)]
    d=union(caps+knobs,3*k)
    solid(sh,d,SKIN,rs[1]*k*1.0,shadow=shadow)
    ins=d<-1.5*k
    # wrinkles over each joint
    for i in range(1,len(P)-1):
        dx,dy=P[i+1][0]-P[i][0],P[i+1][1]-P[i][1]; L=np.hypot(dx,dy); dx/=L;dy/=L
        al=(sh.xx-P[i][0])*dx+(sh.yy-P[i][1])*dy; ac=-(sh.xx-P[i][0])*dy+(sh.yy-P[i][1])*dx
        for o in (-4.5,0,4.5):
            sh.times(ins&(np.abs(al-o*k-ac*ac/(rs[i]*k*5)*np.sign(o))<.8*k)&(np.abs(ac)<rs[i]*k*(.62-.05*abs(o))),.72)
    if nail:
        a,b=P[-2],P[-1]; dx,dy=b[0]-a[0],b[1]-a[1];L=np.hypot(dx,dy);dx/=L;dy/=L
        cx,cy=b[0]-dx*1*k,b[1]-dy*1*k
        al=(sh.xx-cx)*dx+(sh.yy-cy)*dy; ac=-(sh.xx-cx)*dy+(sh.yy-cy)*dx
        n=(np.hypot(al/(1.25),ac/.82)-rs[-1]*k*.86)
        n=np.maximum(n,d+1.2*k)
        sh.put(n<0,SKIN[3]); sh.put((n<0)&(al>rs[-1]*k*.55),SKIN[4]); sh.put((n<0)&(n>-1.3*k),SKIN[1])
        if ink:
            blot=(np.hypot(al+3*k,(ac-3*k)*1.2)-8.5*k+2.5*k*np.sin(al*.5)+0)<0
            sh.put(blot&(d<-1.2*k),NIGHT[1]); sh.put(blot&(d<-1.2*k)&(n<0)&(np.abs(ac)<2*k),NIGHT[2])
    return d
def sleeve(sh,at,turn,k,to,wide=78,seed=1):
    """from the wrist to far off `to`"""
    w=T((0,-150),at,turn,k)
    dx,dy=to[0]-w[0],to[1]-w[1];L=np.hypot(dx,dy);dx/=L;dy/=L
    al=(sh.xx-w[0])*dx+(sh.yy-w[1])*dy; ac=-(sh.xx-w[0])*dy+(sh.yy-w[1])*dx
    half=(wide+al/k*.20)*k if len(to)<3 else wide*k+(to[2]-wide*k)*np.clip(al/L,0,1.0)**.8
    mouth=-14*k*np.sqrt(np.clip(1-(ac/(half+1e-6))**2,0,1))
    d=np.maximum(np.abs(ac)-half,mouth-al+3*k*np.sin(ac/(9*k)))
    if len(to)>2: d=np.maximum(d,np.where(al>L,np.hypot(ac,al-L)-to[2],-99))
    ins=d<0
    kk=k*half/(wide*k) if len(to)>2 else k
    fold=np.sin(ac/(11*kk)+np.sin(al/(70*k))*.9)*.42+np.sin(ac/(26*kk)+al/(150*k)+1)*.4-ac/half*.34*np.sign(1)
    v=fold*.6+.34+ (d>-5*k)*.2
    sh.put((d>=0)&(d<2*k),INK)
    sh.put(ins,shades(v,NIGHT,(-.12,.2,.62,1.02)))
    # gold thread, half pulled out, along the hem; a patch
    e=al-mouth
    thread=ins&(np.abs(e-13*k)<1.5*k)&(np.mod(ac/(5*k),4)<2.6)
    sh.put(thread,BRASS[3])
    sh.put(ins&(e<5*k)&(e>3*k),NIGHT[4])
    return al,ac,half,w
def dark_mouth(sh,at,turn,k,to,wide=78):
    w=T((0,-150),at,turn,k); dx,dy=to[0]-w[0],to[1]-w[1];L=np.hypot(dx,dy);dx/=L;dy/=L
    al=(sh.xx-w[0])*dx+(sh.yy-w[1])*dy; ac=-(sh.xx-w[0])*dy+(sh.yy-w[1])*dx
    e=np.hypot(ac/(wide*k),al/(15*k))-1
    sh.put(e<.03,INK); sh.put(e<0,NIGHT[0]); sh.put((e<0)&(e>-.12),NIGHT[2])
def hand(sh,at,turn,k,to,pose=FEEL,between=None):
    sleeve_first=pose.get('sleeve_first',True)
    dark_mouth(sh,at,turn,k,to)
    # thumb, under
    b=pose['thumb']; tp=seg((b[0],b[1]),b[2],b[3],b[4])
    if pose.get('thumb_under',True): finger(sh,tp,(17,14,11),k,at,turn)
    order=pose.get('order',(3,0,2,1))
    fs=pose['fingers']
    for i in order:
        if between and i==0: between(sh)
        x,y,a,l,bd=fs[i]; r=(13.5,12,10.2,8.6) if i!=3 else (12,10.5,9,7.6)
        finger(sh,seg((x,y),a,l,bd),r,k,at,turn,ink=(i==0),shadow=(int(5*k),int(5*k)) )
        if i==2: ring=seg((x,y),a,l,bd)
    # back of the hand
    P=lambda x,y:T((x,y),at,turn,k)
    xx,yy=sh.xx,sh.yy
    knuck=[np.hypot(xx-P(x,y)[0],yy-P(x,y)[1])-15.5*k for x,y,*_ in fs]
    palm=[capsule(xx,yy,*P(0,-128),*P(x,y),25*k,14.5*k) for x,y,*_ in fs]+[capsule(xx,yy,*P(0,-190),*P(0,-115),27*k,27*k),capsule(xx,yy,*P(-14,-108),*P(-46,-66),22*k,18*k)]
    d=union(knuck+palm,6*k)
    ins=d<0
    h=rounded(d,26*k,20*k)
    for q in knuck: h+=np.clip(-q/(15*k),0,1)**1*9*k
    for x,y,*_ in fs: h+=np.clip(1-np.abs(capsule(xx,yy,*P(x*.35,-100),*P(x,y-10),0,0))/(6*k),0,1)*3.4*k
    li=lit(h,1.2*k)
    sh.put(ins,shades(li,SKIN,(.06,.40,.76,.965)))
    e=(nd.binary_dilation(ins)&~ins)
    # outline only where the hand meets the air, a soft line over its own fingers
    for x,y,a,*_ in fs: 
        p=P(x,y); near=np.hypot(xx-p[0],yy-p[1])<17*k
    sh.put(e,SKIN[0])
    # age spots and veins
    for (sx,sy,r) in ((-20,-70,4),(6,-86,3),(24,-60,3.4),(-4,-48,2.4),(18,-104,2.6)):
        p=P(sx,sy); sh.times((np.hypot(xx-p[0],(yy-p[1]))<r*k),.86)
    vein=capsule(xx,yy,*P(10,-118),*P(-6,-66),0,0); v2=capsule(xx,yy,*P(-6,-66),*P(-30,-28),0,0); v3=capsule(xx,yy,*P(-3,-80),*P(26,-36),0,0)
    vv=np.minimum(np.minimum(vein,v2),v3); sh.times(ins&(vv<1.5*k),(.86,.84,.98))
    if not pose.get('thumb_under',True): finger(sh,tp,(17,14,11),k,at,turn,shadow=(int(4*k),int(4*k)))
    sleeve(sh,at,turn,k,to)
def img(sh): return Image.fromarray(sh.rgba(),'RGBA')
def shadow_of(im,blur=0,a=1.0):
    al=im.split()[3]; return al
def reach(base,lens,target,first):
    best=None
    for a in np.linspace(first[0],first[1],60):
        for b in np.linspace(first[2],first[3],60):
            p=seg(base,a,lens,(0,b,b*.8)[:len(lens)])[-1]; e=np.hypot(p[0]-target[0],p[1]-target[1])
            if best is None or e<best[0]: best=(e,a,b)
    return best[1],(0,best[2],best[2]*.8)[:len(lens)]
def pinch(at=(-66,58)):
    a,b=reach((-46,-6),(48,38,26),at,(-.2,1.5,-1.4,.2)); ta,tb=reach((-50,-78),(70,62),at,(-.2,1.6,-1.4,.6))
    return dict(fingers=[(-46,-6,a,(48,38,26),b),(-18,8,.02,(60,40,28),(0,.35,.45)),(12,8,-.16,(56,38,28),(0,.4,.5)),(38,-4,-.42,(44,30,24),(0,.35,.5))],thumb=(-50,-78,ta,(70,62),tb),order=(3,2,1,0))
if __name__=='__main__':
    sh=Sheet(700,620); hand(sh,(300,330),.35,1.15,(660,-60),pinch())
    bg=Image.new('RGBA',(700,620),(70,24,32,255)); i=img(sh); bg.alpha_composite(i); bg.save(sys.argv[1])
