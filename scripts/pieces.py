"""What stands in the four rooms, the gifts' pictures and the door signs (throwaway)."""
from cast import *
import os
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor
C=lambda m,i:dict(colour=P[m][i],seam=False)
# --- each: (parts, width, height), foot at (w/2, h-6)
def fir():
    w,h=92,100; x,y=w/2,h-6; o=[]
    o.append(relit(mass([(x-11,y-13),(x+11,y-13),(x+8,y),(x-8,y)],rim=4,lean=.8,smooth=False,material="Fire"),.3,.8))
    o.append(limb([(x-12,y-13.5),(x,y-12.6),(x+12,y-13.5)],[1.8,2,1.8],material="Spark"))
    tr=[(x,y-12),(x+1.5,y-40),(x-.5,y-82)]; o.append(limb(tr,[2.2,1.8,.9],seed=4,**WOOD))
    import random; r=random.Random(3)
    for i in range(13):
        k=.18+i*.062; (bx,by),_=along(tr,k); s=-1 if i%2 else 1
        L=(1-k)*36+4; tip=(bx+s*L,by+L*.16+2.5)
        mid=(bx+s*L*.55,by-L*.03)
        o.append(limb([(bx,by),mid,tip],[1.1,.9,.5],**WOOD))
        for j in range(int(L/2.6)):
            q=.25+.75*j/max(1,int(L/2.6)-1); (nx,ny),_=along([(bx,by),mid,tip],q)
            if r.random()<.36: continue                     # it has lost most of its needles
            for v in (-1,1): o.append(rod((nx,ny),(nx+s*1.8,ny+v*3.1),.62,material="Leaf",seam=False))
        if i in (1,4,7,10): 
            m=("Fire","Spark","Water","Spark")[i//3]; o+= [rod(tip,(tip[0],tip[1]+2.5),.3,**C("Spark",0)),relit(ball((tip[0],tip[1]+5.4),3.2,3.2,lean=.8,material=m,glint=True),.5,.9)]
    # Its top is bare: the top came along.
    for i in range(12):
        a=r.random()*Tau; q=14+r.random()*26; o.insert(0,rod((x+math.cos(a)*q,y-1+math.sin(a)*q*.12),(x+math.cos(a)*q+2.2,y-.4+math.sin(a)*q*.12),.45,**C("Leaf",1)))
    return o,w,h
def blackboard():
    w,h=84,84; x,y=w/2,h-6; o=[]
    o.append(limb([(x,y-66),(x+3,y-10)],[1.5,1.5],**WOOD))
    for s in (-1,1): o.append(limb([(x+s*6,y-70),(x+s*27,y)],[1.9,2.1],seed=2+s,**WOOD))
    o.append(box_(x-35,y-64,x+35,y-16,"Wood")); o.append(poly([(x-32,y-61),(x+32,y-61),(x+32,y-19),(x-32,y-19)],bevel=.4,colour=P["Slate"][0],seam=False))
    ch=C("Bone",1)
    def ln(*p,r=.6): o.append(limb([(x+a,y+b) for a,b in p],[r,r],smooth=False,**ch))
    # One small bolt and one small bolt make one big one.
    def bolt(cx,cy,k): 
        o.append(limb([(x+cx-3*k,y+cy+2.4*k),(x+cx+2*k,y+cy-1.8*k)],[.9*k,1.5*k],**C("Fire",1)))
    bolt(-22,-40,1.2); ln((-15.5,-40),(-10.5,-40)); ln((-13,-42.5),(-13,-37.5)); bolt(-5,-40,1.2)
    ln((2,-41.5),(7,-41.5)); ln((2,-38.5),(7,-38.5)); bolt(18,-39,2.9)
    ln((-28,-26),(-24,-27),(-18,-25.4),(-12,-26.6),(-4,-25.6),(3,-26.4)); ln((-27,-54),(-20,-54.6),(-9,-53.6),(-2,-54.4))
    ln((20,-22.5),(25,-28),(29,-22.5),r=.5)
    o.append(limb([(x-35,y-15),(x,y-14.2),(x+35,y-15)],[1.5,1.6,1.5],**WOOD)); o.append(box_(x-9,y-18,x-3,y-16.2,"Bone")); 
    return o,w,h
def stool():
    w,h=36,30; x,y=w/2,h-6; o=[]
    for dx in (-7,0,7): o.append(limb([(x+dx*.7,y-12),(x+dx,y-(1 if dx else -1))],[1.5,1.3],**WOOD))
    o.append(relit(ball((x,y-13),11,4.0,material="Wood",surface="grain"),.3,.85)); o.append(ring((x,y-13.6),4.5,3.7,**C("Wood",0)))
    return o,w,h
def camp():
    w,h=92,62; x,y=w/2,h-6; o=[]
    for i in range(9):
        a=Tau*i/9; o.append(ball((x-8+math.cos(a)*16,y-5+math.sin(a)*5.4),3.6,2.6,seed=i,material="Tomb"))
    o.append(limb([(x-19,y-4),(x+3,y-8)],[2.2,2],**WOOD)); o.append(limb([(x+3,y-3),(x-17,y-9)],[2.2,2],**WOOD))
    for dx,hh,wd,m,s in ((0,24,7.5,"Fire",1),(-5,15,5,"Fire",1),(5,17,4.5,"Fire",1),(0,15,4.6,"Spark",1),(0,8,2.6,"Spark",2)):
        c=x-8+dx; o.append(poly([(c-wd,y-7),(c-wd*.8,y-7-hh*.45),(c-wd*.1,y-7-hh),(c+wd*.45,y-7-hh*.6),(c+wd,y-7-hh*.35),(c+wd*.8,y-6)],bevel=0,**C(m,s)))
    # A kettle on a hook over it.
    o.append(limb([(x-30,y),(x-27,y-38),(x-8,y-44)],[1.5,1.4,1.1],**WOOD)); o.append(rod((x-8,y-44),(x-8,y-37),.45,**C("Slate",1)))
    o.append(relit(ball((x-8,y-31.5),6.5,5.6,material="Stone",raised=True),.15,.6)); o.append(rod((x-2.6,y-32),(x+2,y-36),1.1,material="Stone",raised=True)); o.append(ball((x-8,y-37),1.2,1,material="Spark"))
    # A bedroll.
    o.append(relit(limb([(x+18,y-5),(x+39,y-4)],[5.6,5.6],material="Water"),.3,.8)); 
    for dx in (23,34): o.append(rod((x+dx,y-10),(x+dx,y+1),1.0,material="Skin"))
    o.append(ring((x+41,y-4),3.2,2.2,**C("Water",0)))
    return o,w,h
def nest():
    w,h=56,86; x,y=w/2,h-6; o=[]
    o.append(limb([(x+1,y),(x-.5,y-40),(x,y-70)],[2.1,1.9,1.7],seed=5,**WOOD)); o.append(limb([(x-15,y-70),(x+15,y-71)],[1.5,1.3],**WOOD))
    o.append(rod((x,y-70),(x,y-66),.5,**C("Skin",1)))
    o.append(relit(mass([(x-5,y-66),(x+5,y-66),(x+12,y-56),(x+12.5,y-45),(x+6,y-34),(x,y-31),(x-6,y-34),(x-12.5,y-45),(x-12,y-56)],rim=8,lean=.9,material="Tomb"),.35,.9))
    for dy,ww in ((-60,8.6),(-54,11.4),(-48,12),(-42,10.4),(-37,7.5)): o.append(limb([(x-ww,y+dy),(x,y+dy+2.4),(x+ww,y+dy)],[.55,.7,.55],**C("Tomb",0)))
    o.append(ball((x+2,y-37.5),2.6,2.2,colour=OUTLINE,seam=False))
    # A ribbon: first prize.
    o+= [poly([(x-3,y-24),(x-6,y-13),(x-3,y-15),(x-.5,y-12.5),(x,y-24)],bevel=.3,material="Water"),poly([(x+3,y-24),(x+6,y-13),(x+3,y-15),(x+.5,y-12.5),(x,y-24)],bevel=.3,material="Water"),ball((x,y-25.5),4.6,4.6,material="Spark"),ball((x,y-25.5),2.3,2.3,**C("Spark",0))]
    return o,w,h
def wasp():
    w,h=26,22; x,y=13,12
    return [relit(ball((x-3,y-4.6),4.4,2.4,material="Bone"),.4,.9),relit(ball((x+1.6,y-5),3.6,2.3,material="Bone"),.4,.9),ball((x-2.5,y),5.2,3.3,material="Spark"),rod((x-4.6,y-2.6),(x-4.6,y+2.6),.8,**C("Oil",0)),rod((x-1.6,y-3),(x-1.6,y+3),.8,**C("Oil",0)),rod((x-7.4,y+.4),(x-9.6,y+1),.5,**C("Oil",0)),ball((x+4,y),2.8,2.7,material="Oil"),ball((x+5,y-.6),.9,.9,**C("Bone",2))],w,h
def rug():
    w,h=150,70; x,y=w/2,h/2; o=[]
    o.append(ball((x,y),70,29,lean=0,**C("Spark",1))); o.append(ball((x,y),67.5,27.5,lean=0,**C("Void",0)))
    for i in range(-6,7):
        for j in range(-3,4):
            if (i+j)%2: continue
            cx,cy=x+i*12,y+j*10
            d=poly([(cx,cy-10),(cx+12,cy),(cx,cy+10),(cx-12,cy)],bevel=0,**C("Void",1) if j%2 else C("Bone",0))
            o.append(clip(d,lambda a,b: ((a-x)/64)**2+((b-y)/25)**2<1))
    return o,w,h
def bunting():
    w,h=190,104; x,y=w/2,h-6; o=[]
    for s in (-1,1):
        b=[(x+s*80,y),(x+s*80,y-88)]; o.append(limb(b,[2.0,1.7],seed=3+s,**WOOD))
        for k in range(7): o.append(band(b,.08+k*.13,2.2,1.0,1.4,material="Void" if k%2 else "Spark"))
        o.append(ball((x+s*80,y-91),3.4,3.4,material="Spark",glint=True))
    line=[(x-80,y-86),(x-40,y-69),(x,y-63),(x+40,y-69),(x+80,y-86)]
    pts=curve(line); o.append(limb(line,[.6,.6],**C("Bone",0)))
    for i in range(11):
        (a,b),_=along(line,.05+i*.09); o.append(poly([(a-5,b),(a+5,b),(a+.2,b+11)],bevel=.7,material=("Void","Spark","Bone")[i%3]))
    return o,w,h
# --- gifts: a medal of 30 with its picture
def medal(mat,parts):
    w=h=28; c=14
    return [ball((c,c),12.4,12.4,lean=.5,material="Spark"),ball((c,c),10.9,10.9,lean=0,colour=P[mat][0],seam=False)]+turned(parts,(0,0),0,(c,c),.8),w,h
def heart(x,y,k,m="Fire"): return relit(mass([(x,y+6.4*k),(x-6.6*k,y),(x-6*k,y-4.6*k),(x-3*k,y-5.6*k),(x,y-3.0*k),(x+3*k,y-5.6*k),(x+6*k,y-4.6*k),(x+6.6*k,y)],rim=3.0*k,lean=.8,material=m),.4,.9)
def arrow(x,y,k=1,m="Leaf"): return poly([(x,y-5*k),(x+5*k,y),(x+2*k,y),(x+2*k,y+5*k),(x-2*k,y+5*k),(x-2*k,y),(x-5*k,y)],bevel=.8,material=m)
def coin(x,y): return [ball((x,y),4.2,4.2,material="Spark"),ring((x,y),2.3,1.5,**C("Spark",0))]
GIFTS={
 "angel_1":lambda:medal("Slate",[limb([(-8,7),(-2,1),(7,-8.5)],[1.0,3.2,.8],material="Bone"),limb([(-9.5,8.5),(5,-6.5)],[.5,.4],**C("Tomb",0))]+halo((3.5,-8.2),5.6,2.1,1.0)),
 "angel_2":lambda:medal("Slate",[heart(0,.8,1.35),box_(-1.3,-3.2,1.3,4.4,"Bone"),box_(-3.8,-.8,3.8,1.9,"Bone")]),
 "angel_3":lambda:medal("Slate",[box_(-8,-9,3,9,"Wood"),poly([(-6,-7),(1,-7),(1,9),(-6,9)],bevel=0,**C("Oil",0)),heart(4.6,2.6,.95)]),
 "mentor_1":lambda:medal("Stone",card((-2,0),.95,2)+[arrow(7,3.5,1.05)]),
 "mentor_2":lambda:medal("Stone",card((-4,-1),.82,1)+card((4.2,1.6),.82,1)),
 "mentor_3":lambda:medal("Stone",card((-3.4,-1.6),.85,1)+coin(5.5,5)+[rod((1.4,9.2),(9.6,.8),.8,**C("Fire",1))]),
 "trickster_1":lambda:medal("Void",[star((-1,-3),9,"Fire",1,.42),star((-1,-3),5,"Spark",2,.42),heart(5,6,.72,"Stone"),rod((2,9.5),(8.6,2.6),.7,**C("Fire",1))]),
 "trickster_2":lambda:medal("Void",[poly([(-2,-10),(4.4,0),(3.4,5),(-2,7.4),(-7.4,5),(-8.4,0)],bevel=2.0,material="Water"),relit(mass([(1,2),(5,2),(5.4,6),(10,7),(10.4,9.6),(1,9.6)],rim=2,smooth=False,material="Wood"),.4,.9)]),
 "trickster_3":lambda:medal("Void",[relit(mass([(-6,-9),(0,-9),(.4,0),(8,2),(8.6,6.4),(-6,6.4)],rim=2.4,smooth=False,material="Wood"),.4,.9),rod((-6.4,7.4),(8.8,7.4),1.1,material="Oil"),rod((-12,-4),(-8,-4),.7,**C("Bone",2)),rod((-12.5,0),(-8,0),.7,**C("Bone",2)),rod((-12,4),(-8,4),.7,**C("Bone",2))]),
 "veteran_1":lambda:medal("Water",[relit(mass([(-8,-8),(0,-10),(8,-8),(7.4,2),(0,10),(-7.4,2)],rim=3,lean=.8,material="Stone",raised=True),.3,.85),ball((0,-1),2.6,2.6,material="Spark")]),
 "veteran_2":lambda:medal("Water",[limb([(-6,10),(-6,-10)],[1.1,1.1],**WOOD),relit(mass([(-5,-9.5),(3,-8),(10,-9.4),(6.8,-4),(10,1.4),(3,2.4),(-5,1)],rim=2,smooth=False,material="Spark"),.3,.9)]),
 "veteran_3":lambda:medal("Water",[limb([(Tau and math.cos(a)*9,math.sin(a)*9) for a in [Tau*i/16 for i in range(17)]],[1.1,1.1],**C("Spark",2)),limb([(-4,7),(0,0),(3,-7)],[1.5,1.7,1.5],**WOOD),ball((3.2,-7),2.5,2.5,material="Slate",glint=True)]),
}
# --- a door's sign, 32 art px: the head, cropped by nobody: drawn smaller
def sign(n,side):
    crop={"angel":(60,59,46),"mentor":(61,58,50),"trickster":(60,60,58),"veteran":(64,52,56)}[n]
    cx,cy,wide=crop; k=side/2/wide
    parts=CAST[n](.1,None); c=side/4
    return turned(parts,(cx,cy),0,(c,c),k),side//2,side//2
PIECES=dict(fir=fir,blackboard=blackboard,stool=stool,camp=camp,nest=nest,wasp=wasp,rug=rug,bunting=bunting)
def one(j):
    kind,n,s=j
    parts,w,h={'p':lambda:PIECES[n](),'g':lambda:GIFTS[n](),'s':lambda:sign(n,s)}[kind]()
    Path(f"room/{n if kind!='s' else f'sign_{n}_{s}'}.png").write_bytes(sr.draw(parts,int(w),int(h)).png())
if __name__=="__main__":
    os.makedirs("room",exist_ok=True)
    js=[('p',n,0) for n in PIECES]+[('g',n,0) for n in GIFTS]+[('s',n,s) for n in CAST for s in (64,48)]
    with ProcessPoolExecutor(4) as ex: list(ex.map(one,js))
    from PIL import Image
    S=Image.new("RGB",(1500,1180),(70,62,58)); x=y=10; rowh=0
    for k,n,s in js:
        im=Image.open(f"room/{n if k!='s' else f'sign_{n}_{s}'}.png").convert("RGBA"); im=im.resize((im.width*2,im.height*2),0)
        if x+im.width>1490: x=10; y+=rowh+8; rowh=0
        S.paste(im,(x,y),im); x+=im.width+8; rowh=max(rowh,im.height)
    S.save("pieces.png")
