from kit import *
def eyes_slit(b,f,c,gap,w,h,mat='Spark',tilt=.25,level=2):
    """two narrow lights, low and level: no white, no pupil"""
    for s in(-1,1):
        x=c[0]+s*gap
        b.add(poly(f([(x-w,c[1]+s*w*-tilt*-1-0),(x-w*.2,c[1]-h+s*0),(x+w,c[1]-s*w*tilt),(x+w*.1,c[1]+h)]),True),mat,level,fix=True)

# ---- 1. The Long Grass: it has lain so long that the lawn grew over it
def grass(pose='still'):
    b=Body()
    line,at,turn={'still':([(14,0),(-14,-50),(-26,-108),(-10,-172)],(-10,-172),.0),
      'wind':([(-20,0),(28,-36),(62,-90),(64,-152)],(64,-152),.5),
      'lying':([(-190,-10),(-130,-18),(-70,-10),(-30,-12)],(-30,-14),0)}[pose]
    f=T(at,turn)
    b.add(limb(line,[9,7,6.5,7]),'Wood',1,sh=5,hi=2);b.add(disc((line[0][0],line[0][1]-3),11,9),'Wood',1,sh=6,hi=2)
    if pose=='lying': f=T((at[0]+20,at[1]+4),.0,.9)
    for k in range(6):
        x=-2+k*18; l=[34,44,50,50,44,34][k]
        b.add(limb(f([(x,-10),(x+4,14),(x+7,l-8),(x-1,l+3)]),[4.4,4.2,3.4,1.4]),'Bone',1,sh=3,line=True)
    b.add(poly(f([(-22,-30),(10,-60),(70,-56),(104,-24),(100,10),(60,20),(10,18),(-18,4)]),True),'Ink',1,fix=True)
    eyes_slit(b,f,(50,-4),20,12,3.8 if pose!='wind' else 6.5,tilt=.08 if pose!='wind' else .34);b.glow.append((f((50,-4)),46,(255,225,130),.30))
    top=[(-30,86),(-48,40),(-62,-10),(-58,-62),(-24,-102),(28,-118),(82,-100),(120,-58),(136,-4),(128,58)]
    fringe=[(117,14),(110,-10),(104,22),(94,-22),(84,-36),(74,-20),(66,-40),(48,-44),(38,-26),(28,-42),(10,-38),(0,-8),(-6,-26),(-14,26),(-20,-2),(-24,54),(-30,30)]
    C=curve(top);mane=b.add(poly(f(C+fringe)),'Leaf',0,cast=7,line=True)
    # one body in the last light: only its back and crown are lit
    lit=poly(f([(-90,30),(-80,-70),(-30,-130),(50,-150),(150,-96),(112,-62),(78,-80),(30,-88),(-16,-70),(-36,-30),(-44,24)]),True)
    b.shade(mane&lit,1)
    out=poly(f(C+[(100,110),(-40,110)]));b.shade(mane&lit&out&~shift(out,3,3),2)
    for a in([(-30,14),(-22,-36),(12,-62),(56,-68)],[(-40,40),(-46,-20),(-30,-66),(20,-92)],[(24,-100),(70,-88),(104,-50),(114,-14)]):
        l=limb(f(a),[1.2,3,1.2])&mane;d=l&(b.l==1);e=l&(b.l==0);b.shade(d,0);b.shade(e,1)
    r=f((-34,-40))
    for k in range(5): b.add(disc((r[0]+math.cos(k*1.257)*6.5,r[1]+math.sin(k*1.257)*6.5),6),'Bone',2 if k in(2,3,4) else 1,line=k==0,cast=3)
    b.add(disc(r,3),'Spark',1,fix=True)
    b.add(limb([(r[0]+3,r[1]+12),(r[0]+6,r[1]+20)],[1.6,1.2]),'Bone',0)
    return b

# ---- 2. The Web: it has not moved for so long that a spider moved in
def web(pose='still'):
    b=Body()
    line,at,turn={'still':([(20,0),(-6,-48),(-14,-104),(2,-158)],(2,-158),.16),
      'wind':([(-20,0),(26,-34),(56,-84),(54,-140)],(54,-140),.66),
      'lying':([(-190,-6),(-140,-12),(-90,-10),(-56,-26)],(-56,-26),1.0)}[pose]
    f=T(at,turn)
    b.add(limb(line,[9,7,6.5,8]),'Wood',0,hi=3);b.add(disc((line[0][0],line[0][1]-3),11,9),'Wood',0,hi=3)
    A=[-.86+k*.246 for k in range(8)];R=[138,152,162,168,168,162,152,138]
    p=lambda a,r:(math.sin(a)*r,-24-math.cos(a)*r*.92)
    rim=[]
    for k in range(8):
        rim.append(p(A[k],R[k]))
        if k<7: rim+=[p(A[k]+.246*u,(R[k]+R[k+1])/2-d) for u,d in((.25,9),(.5,13),(.75,9))]
    side=curve([p(A[7],138),(88,-74),(52,-34),(20,-4),(9,34),(4,58)])
    left=curve([(-4,58),(-9,34),(-20,-4),(-52,-34),(-88,-74),p(A[0],138)])
    F=poly(f(rim+side+left));fan=b.add(F,'Stone',2)
    b.shade(fan&poly(f([(14,60),(6,-10),(34,-60),(52,-120),(70,-210),(190,-160),(130,-20),(40,60)]),True),1)
    for k in range(8): # the tines, seen through it
        b.add(limb(f([(A[k]*8,10),p(A[k],20),p(A[k],R[k]-6)]),[3.2,2.8,2.4])&F,'Stone',0)
    for r in(50,72,94,116,136):
        for k in range(7):
            b.add(limb(f([p(A[k],r),p(A[k]+.123,r-6-r*.03),p(A[k+1],r)]),[.8,.8])&F,'Bone',1 if k<4 else 0)
    b.add(F&~shift(F,2,3),'Bone',1)
    # one tine gone, and the web torn with it
    b.erase(poly(f([p(.36,190),p(.37,150),p(.44,126),p(.40,110),p(.5,92),p(.56,112),p(.62,124),p(.63,146),p(.66,190)])))
    for k in range(8):
        if k==6: pass
        x,y=p(A[k],R[k]-4);sg=1 if A[k]>0 else -1
        if k!=5: b.add(limb(f([(x,y),p(A[k],R[k]+5),(p(A[k],R[k]+7)[0]+sg*8,p(A[k],R[k]+7)[1]+8)]),[3,3,1.2]),'Wood',0,line=True)
    # the thick of it, and what peeps out
    b.add(poly(f([(-34,-54),(-14,-76),(16,-76),(34,-54),(20,-30),(0,-16),(-20,-30)]),True),'Ink',1,fix=True)
    if pose=='wind':
        for sg in(-1,1): b.add(poly(f([(sg*5,-49),(sg*13,-56),(sg*25,-54),(sg*15,-45)]),True),'Spark',2,fix=True)
    else: # it pretends to be asleep: one eye shut, one not quite
        b.add(limb(f([(-24,-52),(-15,-47),(-6,-51)]),[1.1,1.8,1.1]),'Spark',1,fix=True)
        b.add(poly(f([(6,-50),(15,-54),(25,-51),(15,-46.5)]),True),'Spark',2,fix=True)
    b.glow.append((f((0,-50)),40,(255,225,130),.25))
    # dew: it has not moved since morning
    for k,u,r in((0,.5,R[0]-6),(1,.5,R[1]-6),(2,.5,R[2]-4),(3,.5,R[3]-8)):
        x,y=f(p(A[k]+.246*u,r));b.add(disc((x,y+3),4.2),'Bone',2,line=True,fix=True)
    return b
if __name__=='__main__':
    sheet([fn(p) for fn in(grass,web) for p in('still','wind','lying')],sys.argv[1],cols=3)
