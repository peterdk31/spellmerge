import sys
sys.path[:0]=['/home/user/spellmerge/tools/boss_designs','/home/user/spellmerge/tools']
from kit import *
import look_rakes as rakes,look_shears as shears
from PIL import ImageFont
S='/tmp/claude-0/s/425289855734/scratchpad/';OUT=S+'out/'
def design(n,pose):
    return {'grass':rakes.grass,'web':rakes.web}[n](pose) if n in('grass','web') else shears.make(n,pose)
def ground(im,x,y,rx,ry=None,k=.42):
    ry=ry or rx*.36;a=np.asarray(im,float).copy();yy,xx=np.mgrid[0:a.shape[0],0:a.shape[1]]
    d=((xx-x)/rx)**2+((yy-y)/ry)**2;m=(np.clip(1.25-d,0,.5)*2*k)[...,None];return Image.fromarray((a*(1-m)+np.array([14,14,24])*m).astype(np.uint8))
def glow(im,b,x,y,under):
    if not b.glow: return im
    a=np.asarray(im,float).copy();yy,xx=np.mgrid[0:a.shape[0],0:a.shape[1]]
    for (px,py),r,c,k in b.glow:
        d=np.hypot(xx-x-px,yy-y-py)/(r*2 if under else r);g=(np.clip(1-d,0,1)**2*k*(1 if under else .5))[...,None];a=a+g*(np.array(c)-a*.3)
    return Image.fromarray(np.clip(a,0,255).astype(np.uint8))
def put(im,b,x,y,shadows):
    for sx,sy,r in shadows: im=ground(im,x+sx,y+sy,r)
    im=glow(im,b,x,y,True);i=b.image();im.paste(i,(x-OX,y-OY),i);return glow(im,b,x,y,False)
def lane(im,a,z,w):
    l=Image.new('RGBA',im.size);d=ImageDraw.Draw(l);n=math.hypot(z[0]-a[0],z[1]-a[1]);u=((z[0]-a[0])/n,(z[1]-a[1])/n);v=(-u[1],u[0])
    d.polygon([(a[0]+v[0]*w,a[1]+v[1]*w),(z[0]+v[0]*w,z[1]+v[1]*w),(z[0]-v[0]*w,z[1]-v[1]*w),(a[0]-v[0]*w,a[1]-v[1]*w)],fill=(0xe0,0x59,0x2f,44))
    for k in range(int(n//14)):
        for sg in(-1,1):
            p=(a[0]+u[0]*k*14+v[0]*w*sg,a[1]+u[1]*k*14+v[1]*w*sg);d.rectangle([p[0]-2,p[1]-2,p[0]+1,p[1]+1],fill=(0xff,0xa2,0x3c,170))
    im=im.convert('RGBA');im.alpha_composite(l);return im.convert('RGB')
room=lambda n:Image.open(S+f'rooms/look_{n}.png').convert('RGB')
SH={'still':[(0,2,40)],'wind':[(-10,4,46)],'lying':[(-90,4,110)],'halves':[(-90,2,34),(90,2,34)]}
def tufts(im,x,y,seed=3):
    """the lawn in front of what lies in it"""
    import random;r=random.Random(seed);d=ImageDraw.Draw(im)
    for k in range(46):
        px=x-205+k*8.4+r.uniform(-3,3);py=y+ (22 if k>22 else 10)+r.uniform(-3,3);h=r.uniform(9,20);w=2.6;q=r.uniform(-5,5)
        c=r.choice([(0x2f,0x40,0x22),(0x4a,0x68,0x2c),(0x5b,0x72,0x33)]);d.polygon([(px-w,py),(px+q,py-h),(px+w,py)],fill=c)
    return im
def scene(n,pose):
    if n in('grass','web'):
        im=room('lawn_0');x,y={'still':(850,430),'wind':(800,450),'lying':(900,430)}[pose]
        if pose=='wind': im=lane(im,(x-20,y),(470,y-90),30)
    elif pose=='halves': im=room('fountain_1');x,y=600,440
    elif pose=='wind': im=room('hall_1');x,y=870,545;im=lane(im,(x,y-60),(250,y-300),42)
    else: im=room('fountain_0');x,y=790,440
    im=put(im,design(n,pose),x,y,SH[pose])
    if pose=='lying': im=tufts(im,x,y)
    im.save(OUT+f'{n}_{pose}.png',optimize=True)
