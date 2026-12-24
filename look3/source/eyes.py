from lib import *
def eye(img,cx,cy,rx,ry,px,py,pr,lid=0.,tilt=0.,low=0.,side=1,lidc=COPPER,hot=False):
    """a big white eye; lid 0..1 closes from above, tilted toward the middle (side)"""
    H,W=img.shape[:2]; X,Y=grid(W,H); u=(X-cx)/rx; v=(Y-cy)/ry; q=u*u+v*v; k=q<1; o=((X-cx)/(rx+2))**2+((Y-cy)/(ry+2))**2<1
    img[o]=OUT; img[k]=BONE[5] if not hot else hexc('ffffff'); img[k&((u-(-.18))**2+(v+.2)**2>1.0)]=BONE[3] if not hot else PALE
    p=np.hypot(X-cx-px,Y-cy-py)<pr; img[p&k]=OUT
    g=np.hypot(X-cx-px+pr*.4,Y-cy-py+pr*.45)<pr*.34; img[g&k]=255
    ly=-1+2*lid; t=v-ly+tilt*u*side; L=k&(t<0); img[L]=lidc[2]; img[L&(t>-.28)]=lidc[3]; img[L&((u+.35)**2+(v+1)**2<.35)]=lidc[4]; e=o&(np.abs(t)<1.4/ry)&(q<1.05); img[e]=OUT
    if low>0: t2=(1-2*low)-v; L=k&(t2<0); img[L]=lidc[1]; img[k&(np.abs(t2)<1.2/ry)]=OUT
    return img
def dizzy(img,cx,cy,rx,ry,turn=0.):
    """an eye that sees nothing: a spiral"""
    H,W=img.shape[:2]; X,Y=grid(W,H); u=(X-cx)/rx; v=(Y-cy)/ry; q=np.hypot(u,v); o=((X-cx)/(rx+2))**2+((Y-cy)/(ry+2))**2<1
    img[o]=OUT; img[q<1]=BONE[5]; a=np.arctan2(v,u)+turn; s=(q*2.6-a/math.tau)%1; img[(q<.93)&(s<.36)]=OUT; return img
