from lib import *
def shaftwall(pic,cx,cy,r0,lights,amb,courses=11,n=22,seed=1,warm=(1,.82,.55),depthfade=None,niches=()):
    """The shaft seen up its length: courses of stone round the hole at (cx,cy)."""
    X,Y=pic.X-cx,pic.Y-cy; r=np.hypot(X,Y); th=np.arctan2(Y,X); wob=1+.05*np.sin(th*3+1)+.03*np.sin(th*7)
    z=courses*r0/np.maximum(r/wob,1); z=z+ .10*(fbm(th*4+20,z*1.2,seed,2)-.5) # courses below the hole's edge
    row=np.floor(z); fz=z-row; cnt=n; off=hash2(row,row*0,seed+2)
    ua=(th/(2*np.pi)+.5)*cnt+off; ua=ua+.12*(fbm(th*9,z*2,seed+3,2)-.5); col=np.floor(ua)%cnt; fu=ua-np.floor(ua)
    # a stone's size on screen, for joints of about one art pixel
    pz=r/np.maximum(z,1e-3); pu=2*np.pi*r/cnt
    jz=np.minimum(fz,1-fz)*pz; ju=np.minimum(fu,1-fu)*pu; j=np.minimum(jz,ju); jw=np.clip(r/170,.45,2.2)
    h=hash2(row*131+col,row,seed); rough=fbm(ua*3.1,z*4.3,seed+5,4); fine=fbm(ua*9,z*13,seed+6,3)
    # normals: the wall faces the axis; each stone bevelled, its face dented
    ir,ix,iy=1/np.maximum(r,1),0,0; ex,ey=X*ir,Y*ir; tx,ty=-ey,ex
    bev=np.clip(1-jz/(jw*3.2),0,1)*np.where(fz>.5,1,-1); beu=np.clip(1-ju/(jw*3.2),0,1)*np.where(fu>.5,1,-1)
    dn=(rough-.5)*1.7
    nr=-.55 - bev*.75*-1*-1 + dn; # toward the axis is -r; a stone's upper edge (nearer the hole: high fz) leans up to the light
    nx=ex*nr+tx*(beu*.55+(fine-.5)*.8); ny=ey*nr+ty*(beu*.55+(fine-.5)*.8); N=nrm(nx,ny,np.full(r.shape,.62))
    al=np.where(h[...,None]>.86,P['stone'][2]*.82,np.where(h[...,None]<.2,P['stone'][1]*.72,P['stone'][1]))*(.88+.28*h[...,None])
    al=al*np.where(fine>.62,1.18,np.where(fine<.4,.8,1))[...,None]
    crack=abs(fbm(ua*3.7+3,z*4.1,seed+9,3)-.5)<.010; al=np.where((crack&(h>.72))[...,None],al*.45,al)
    moss=(fbm(th*7+4,z*1.1,seed+11,4)+(jz<jw*2.5)*.06>.655)&(z<8); al=np.where(moss[...,None],(P['leaf'][1]*.55+P['stone'][1]*.3)*(.6+.6*fine[...,None]),al)
    L=light(pic.X,pic.Y,N,lights,amb)
    sky=np.clip((z-1.0)/courses,0,1)**1.35 # how much of the hole's light gets here
    near=np.clip(sky*1.5-.25,0,1)[...,None]; warm=np.asarray(warm)*near*1.05+np.array([.50,.60,1.05])*(1-near)
    L=L+warm*(sky*(.35+.9*np.clip(-(N[...,0]*ex+N[...,1]*ey)+.15,0,1.2)))[...,None]*1.5
    l=lum(L); q=np.clip(np.floor(l*9+.5+bayer(*l.shape)*.8)/9,.04,1.6); c=al*(L/np.maximum(l,1e-3)[...,None])*q[...,None]
    dark=(j<jw*.5); c[dark]=c[dark]*.22+OUT*.35
    pic.c[:]=c; return dict(r=r,th=th,z=z,row=row,col=col,fz=fz,fu=fu,h=h,wob=wob,ex=ex,ey=ey,cnt=cnt,jw=jw,j=j)
def niche(pic,x,y,ecol,s,look=(0,0),mood=.35,slit=True):
    """A stone fallen out of the wall, and somebody at home in the hole."""
    rag=fbm(pic.X*.16,pic.Y*.16,77,3)-.5; d=np.hypot((pic.X-x)/(s*5.6),(pic.Y-y)/(s*4.6))+rag*.7
    big=d<1; pic.c[big]=pic.c[big]*.35; pic.c[(d<1.1)&(d>=1)&(pic.Y>y)]*=1.9; pic.c[d<.9]=hexc('0b0913'); eyes(pic,x,y,s,ecol,look,mood,slit)
def beam(pic,cx,cy,r0,targets,col,k,seed=0):
    """Light falling out of the hole in soft edged blades"""
    X,Y=pic.X-cx,pic.Y-cy; r=np.hypot(X,Y); th=np.arctan2(Y,X); v=np.zeros(r.shape)
    for a,w,q in targets: d=abs((th-a+np.pi)%(2*np.pi)-np.pi); v+=q*np.clip(1-d/w,0,1)**.8
    v*=np.clip(1-(r-r0)/520,0,1)*smooth(r0*.9,r0*1.25,r)*(.8+.4*fbm(th*14,r*.004,seed,2))
    pic.add(col,band(np.clip(v,0,1),12,.95)*k)
def wizard_up(pic,cx,cy,r0,scale=1.0):
    """The wizard's bust over the hole's edge against the bright room, the hand that let go. Silhouette with a rim of light."""
    s=r0/62*scale; X,Y=(pic.X-cx)/s,(pic.Y-cy)/s; clip=np.hypot(pic.X-cx,pic.Y-cy)<r0*1.02
    bx=-13
    body=inpoly(X,Y,[(bx-31,64),(bx-29,34),(bx-21,21),(bx-9,15),(bx+9,15),(bx+20,21),(bx+27,34),(bx+30,64)])
    head=np.hypot((X-bx-1)/11.5,(Y-4)/12.5)<1
    beard=inpoly(X,Y,[(bx-11,6),(bx+13,6),(bx+13,17),(bx+8,29),(bx+3,38),(bx-1,31),(bx-8,24),(bx-12,15)])
    brim=((X-bx-1)/28)**2+((Y+5+.14*(X-bx)*.6)/4.6)**2<1
    cone=inpoly(X,Y,[(bx-14,-5),(bx-9,-26),(bx-3,-39),(bx+7,-49),(bx+19,-46),(bx+11,-41),(bx+10,-30),(bx+17,-7)])
    nose=np.hypot((X-bx-13)/4.6,(Y-6)/3.2)<1
    arm=np.zeros(X.shape,bool)
    for a,b,w0,w1 in [((bx+18,28),(bx+36,15),9,8),((bx+36,15),(bx+50,9),7.5,8.5)]:
        d,t=seg(X,Y,a,b); arm|=d<w0+(w1-w0)*t
    hand=np.hypot((X-bx-59)/5,(Y-11)/5)<1
    for a,b in [((bx+56,13),(bx+52,24)),((bx+59,14),(bx+58,27)),((bx+62,13),(bx+64,26)),((bx+63,10),(bx+70,21)),((bx+59,7),(bx+68,4))]:
        d,_=seg(X,Y,a,b); hand|=d<1.75
    m=(body|head|beard|brim|cone|nose|arm)&clip; h=hand&clip
    allm=m|h; ed=allm&~(np.roll(allm,1*R,1)&np.roll(allm,1*R,0)); ed2=allm&~(np.roll(allm,-1*R,1))
    dark=hexc('1b1428'); pic.c[m]=dark
    pic.c[beard&clip]=hexc('4a4058'); pic.c[(beard&clip)&(np.sin(X*1.6+Y*.25)>.55)]=hexc('352c44')
    pic.c[(brim|cone)&clip]=hexc('4d3a16'); pic.c[cone&clip&(X>bx+3)&(Y>-34)]=hexc('33260f'); pic.c[cone&clip&(Y>-11)&(Y<-7)]=P['blight'][1]
    pic.c[brim&clip&(Y>-4)]=hexc('2a1f10')
    pic.c[(head|nose)&clip&~beard&~brim&~cone]=P['skin'][0]*.8; pic.c[h]=P['skin'][1]*.95; pic.c[h&np.roll(~h,-R,1)]=P['skin'][0]
    for q in(-4,6):
        e=np.hypot((X-bx-q)/2.6,(Y-1)/2.9)<1; pic.c[e&clip]=P['bone'][2]; pic.c[(np.hypot(X-bx-q-1,Y-2.2)<1.35)&clip]=OUT
    pic.c[ed&~h]=P['blight'][2]; pic.c[ed&h]=P['spark'][2]
    return (cx+(bx+54)*s,cy-8*s)
def room_disc(pic,cx,cy,r0,wob):
    r=np.hypot(pic.X-cx,pic.Y-cy); m=r<r0; Y=(pic.Y-cy)/r0; X=(pic.X-cx)/r0
    v=np.clip(1.0-.55*np.hypot(X-.25,Y+.25),0,1); b=band(v,7,.8)[...,None]
    c=hexc('b8602c')*(1-b)+hexc('fff0b8')*b*1.05
    # the rafters of the tower room, and its lamp
    for a in(-.75,-.2,.35,.9): 
        d=abs(X*.94-.34*Y-a); c=np.where((d<.045)[...,None],hexc('a5562c')*(.65+.5*b),c)
    d=abs(Y+.35-.3*X); c=np.where((d<.06)[...,None],hexc('8a4526')*(.7+.5*b),c)
    pic.c[m]=c[m]
    rim=(r>=r0)&(r<r0+5); ang=np.arctan2(Y,X); br=np.sin(ang*17+np.sin(ang*5))>-.9
    pic.c[rim]=np.where((br&(r<r0+2.2))[...,None],hexc('ffd98a'),np.where(br[...,None],hexc('8b6350'),hexc('3a2a38')))[rim]
