import strips as T; from strips import *
W0=lambda p,at,**k: wizard(p,at,**(dict(k=.72)|k))
def lie(p,at,kind,t=1.35,k=.52,awake=0): staff(p,at,kind,t,k,awake=awake,tag=not awake)
def stars(p,c,r=22):
    for i in range(5): a=i*1.257+.3; q=(c[0]+math.cos(a)*r,c[1]+math.sin(a)*r*.4); p.dot(q,2.2,'f2c230',.8,4)
def zz(im,at): ImageDraw.Draw(im).text(at,'z z',font=FB(13),fill=(196,246,242)); return im
def two(p,a=(214,268),b=(456,262),m='mad'): player(p,a,0,14,1 if a[0]<332 else -1,m); player(p,b,1,10,-1 if b[0]>332 else 1,m)
def held_(kind,at=(56,-22),t=.12,aw=0): return dict(draw=lambda q:staff(q,at,kind,t,.95,awake=aw,tag=True,group=False))
def flying(p,at,kind,t): 
    for i in range(3): p.line([(at[0]-34,at[1]-8+i*9),(at[0]-12,at[1]-10+i*9)],1.2,hx('f4f1ea'),False)
    staff(p,at,kind,t,.52,awake=1,tag=True)
# 1. he trips
def t1(): p=bbg(); lie(p,(196,250),'ice'); W0(p,(300,222),right=(58,-108),rp='open',rt=-.4,left=(-46,-62)); flying(p,(402,182),'sun',1.1); two(p,(236,286),(492,268),'up'); return say(p.done(),(420,34),'Not that one.',16,(300,110))
def t2(): p=bbg(); lie(p,(330,262),'sun',1.45); p.lane((232,238),(500,266),44); W0(p,(218,232),right=(50,-76),held=held_('fork',(52,-30))); two(p,(486,266),(420,196)); 
def t2(): 
    p=bbg(); p.lane((222,232),(500,266),44); lie(p,(330,262),'sun',1.45)
    for d in (-1,1): p.line([(350,250+d*13),(358,247+d*13),(366,250+d*13),(374,247+d*13)],1.2,hx('f4f1ea'),False)
    W0(p,(212,236),right=(50,-76),held=held_('fork',(52,-30))); two(p,(488,268),(420,190)); return p.done()
def t3():
    p=bbg(); lie(p,(330,262),'sun',1.45); 
    for i in range(5): p.line([(150-i*3,150+i*18),(196-i*3,152+i*18)],1.4,hx('f4f1ea'),False)
    p.smoke((206,244),20,8,4,'Bone',.5); W0(p,(276,246),lean=16,step=2,right=(66,-90),held=held_('fork',(76,-44),.5)); two(p,(488,268),(420,190)); return p.done()
def t4():
    p=bbg(); lie(p,(312,262),'sun',1.45,awake=1); p.shadow((372,262),46,8); W0(p,(330,246),turn=.85,mode='lift',look=(.8,.2),shadow=False,left=(-60,-112),lt=4,lp='open',right=(62,-116),rt=-.9,rp='open',mouth=1); staff(p,(500,150),'fork',1.0,.52,awake=1,tag=True); p.sparks((330,250),24,16,'Spark',3); two(p,(504,282),(420,176),'up'); return say(p.done(),(300,60),'Wh...',16,(395,160))
def flat(p,at,**k):
    p.shadow((at[0]+66,at[1]+16),84,12); W0(p,at,**(dict(turn=1.5,mode='lift',look=(0,.2),shadow=False,left=(-54,-122),lp='open',lt=4.2,right=(54,-116),rp='open',rt=-1.0)|k))
def t5():
    p=bbg(); impact(p,(400,240),92,4,40); lie(p,(296,276),'sun',1.45,awake=1)
    for r in (84,116): p.ring((400,240),r,2.6,'fff3a6',.7)
    flat(p,(318,240)); two(p,(520,284),(410,150),'up'); return p.done()
def t6():
    p=bbg(); lie(p,(296,286),'sun',1.45,awake=1); flat(p,(318,236)); stars(p,(424,196)); two(p,(500,284),(404,152)); player(p,(250,232),2,2,1,'mad'); p.shot((470,262),(-1,-.6),5,'Fire',30); p.beam((404,162),(398,206),5,'Arc'); p.shot((290,232),(1,0),5,'Water',26); p.sparks((400,214),40,40,'Spark',3); return p.done()
# 2. hit it back
def fuse(p,at,k='sun',r=40,t=.1): p.warn(at,r,.22); staff(p,at,k,t,.52,awake=2,tag=True); h=(at[0]+t*56,at[1]-62); p.sparks(h,18,26,'Fire',int(r)); p.dot((h[0]+4,h[1]-14),3.4,'ffa23c',1,8)
def h1(): p=bbg(); W0(p,(276,228),right=(62,-108),rp='open',rt=-.4); flying(p,(404,172),'sun',1.1); p.sparks((452,150),20,30,'Fire',2); two(p,(456,268),(214,284),'up'); return say(p.done(),(420,34),'It is smoking.',16,(290,110))
def h2(): p=bbg(); W0(p,(236,228)); p.warn((410,250),48,.24); lie(p,(384,256),'sun',1.3,awake=1); p.sparks((434,238),18,30,'Fire',3); p.dot((438,226),4,'ffa23c',1,9); p.smoke((440,214),12,7,3,'Stone',.6); two(p,(490,262),(330,286),'up'); return p.done()
def slash(p,c,r,a0,a1,col='fff3a6'):
    q=np.hypot(p.X/p.S+p.c[0]-c[0],p.Y/p.S+p.c[1]-c[1]); a=np.arctan2(p.Y/p.S+p.c[1]-c[1],p.X/p.S+p.c[0]-c[0])%(2*math.pi); t=np.clip((a-a0)/(a1-a0),0,1); m=(a>a0)&(a<a1)&(q<r)&(q>r*(1-.34*np.sin(t*math.pi))); p.img[m]=hx(col); p.add(m,'f2c230',.6,5)
def h3(): p=bbg(); W0(p,(236,228)); p.warn((420,250),48,.16); staff(p,(420,250),'sun',-.75,.52,awake=1,tag=True); p.sparks((384,214),20,30,'Fire',3); player(p,(470,258),0,8,-1,'mad'); slash(p,(470,250),46,2.3,3.9); p.sparks((426,240),30,30,'Spark',4); player(p,(330,286),1,13,-1); return p.done()
def h4():
    p=bbg(); W0(p,(236,228),mode='lift',look=(.9,.1),left=(-56,-104),lp='open',lt=4,right=(58,-104),rp='open',rt=-.8)
    for i in range(4): p.line([(372+i*4,170+i*9),(440+i*4,186+i*9)],1.4,hx('ffa23c'),False)
    staff(p,(366,190),'sun',-1.15,.52,awake=1,tag=True); p.sparks((316,164),22,40,'Fire',5); two(p,(470,258),(350,286)); return say(p.done(),(330,40),'No, no.',16,(262,116))
def boom(p,c,r): p.dot(c,r*.5,'ffa23c',1.5,r*.4); p.smoke(c,r,24,3,'Fire',.75,.8,.3); p.dot(c,r*.36,'fff3a6',1.4,r*.4); [p.ring(c,r*z,3,'fff3a6',.8) for z in (1.15,1.55)]; p.sparks(c,r*1.8,110,'Fire',4)
def h5(): p=bbg(extra=[((250,180),180,'ffa23c',1.5)]); W0(p,(236,228),mode='lift',hatturn=.25,mouth=1,look=(.6,-.3),singed=True,left=(-60,-116),lp='open',lt=4,right=(60,-116),rp='open',rt=-.9,turn=-.15); boom(p,(284,176),56); two(p,(470,258),(390,290)); return p.done()
def h6(): p=bbg(); p.smoke((236,90),22,12,4,'Stone',.6); W0(p,(236,236),mode='lift',look=(0,-.3),singed=True,turn=-.16,left=(-44,-46),right=(44,-46)); stars(p,(214,108)); lie(p,(140,288),'sun',1.3); two(p,(330,246),(300,290)); p.beam((320,240),(262,196),5,'Ice'); p.shot((268,250),(-.7,-1),5,'Fire',30); p.sparks((258,196),32,36,'Spark',3); return p.done()
# 3. hide behind it
def stuck(p,*n):
    for (x,y,k,t) in n: p.shadow((x,y),11,4); staff(p,(x,y),k,t,.6,tag=True)
S3=((404,236,'ice',.1),(452,286,'moon',-.12),(196,290,'leaf',.1))
def k1(): p=bbg(); stuck(p,*S3[1:]); W0(p,(276,226),right=(62,-104),rp='open',rt=-.4); flying(p,(392,176),'ice',1.0); two(p,(430,240),(230,288),'up'); return p.done()
def breath(p,g=30): W0(p,(286,226),lean=-8,left=(-50,-76),right=(46,-112),held=held_('sun',(56,-56),.1,2)); p.dot((336,56+66),6,'fff3a6',2,g)
def k2():
    p=bbg(amb='6c628c',power=.6); breath(p); p.ring((330,150),50,2,'ffa23c',.5); p.ring((330,150),80,1.6,'ffa23c',.4,gap=20); stuck(p,*S3); p.line([(486,240),(520,236)],1.2,hx('f4f1ea'),False); two(p,(466,246),(182,240),'up'); return p.done()
def rays(p,skip):
    for ring_ in (70,112,154,196):
        for i in range(30):
            a=i*math.tau/30; q=(330+math.cos(a)*ring_,170+math.sin(a)*ring_*.95)
            if any((abs((a-s+math.pi)%math.tau-math.pi)<w and ring_>r) for s,w,r in skip): continue
            p.shot(q,(math.cos(a),math.sin(a)),4,'Fire',20)
ANG=((math.atan2(48,74),.27,70),(math.atan2(96,122),.2,150),(math.atan2(100,-134),.2,154))
def k3(): p=bbg(amb='6c628c',power=.6,extra=[((330,170),200,'ffa23c',.8)]); breath(p,34); rays(p,ANG); stuck(p,*S3); p.sparks((400,206),26,40,'Fire',3); player(p,(438,246),0,14,-1,'up'); player(p,(172,302),1,10,1,'up'); return p.done()
def k4():
    p=bbg(); W0(p,(286,226),right=(56,-70),held=held_('sun',(60,-6))); p.smoke((336,146),12,7,2,'Stone',.6)
    for i,(x,y,k,t) in enumerate(S3): 
        if i==1: stuck(p,(x,y,k,t))
        else: lie(p,(x-26,y+6),k,1.3,.6); p.smoke((x+14,y-10),16,7,i,'Stone',.6)
    two(p,(446,250),(172,296)); return say(p.done(),(420,40),'Is it empty?',16,(310,112))
def k5(): p=bbg(); W0(p,(286,226),lean=8,mode='lift',look=(.9,.1),left=(-30,-60),lt=.3,right=(60,-80),held=held_('sun',(118,-88),-1.35,1)); lie(p,(378,244),'ice',1.3,.6); stuck(p,S3[1]); two(p,(436,220),(214,280)); return say(p.done(),(450,50),'Hm?',18,(336,122))
def k6(): p=bbg(extra=[((310,150),150,'ffa23c',1.)]); W0(p,(286,226),mode='lift',hatturn=-.25,singed=True,mouth=1,look=(0,-.5),turn=-.12,left=(-60,-108),lp='open',lt=4,right=(60,-108),rp='open',rt=-.9); boom(p,(330,122),30); stars(p,(268,64),30); stuck(p,S3[1]); lie(p,(378,250),'ice',1.3,.6); two(p,(404,220),(214,280)); p.beam((394,214),(312,186),5,'Arc'); p.shot((262,220),(1,-.6),5,'Water',30); return p.done()
# 1b. what he does about a floor full of staffs
def broom(q,x=62,dx=34):
    q.limb([(x-8,-150),(x+dx*.4,-70),(x+dx,-14)],[3,3.4,3.6],'Wood')
    q.mass([(x+dx-9,-24),(x+dx+9,-26),(x+dx+26,8),(x+dx+8,13),(x+dx-14,10)],'Spark',rim=4)
    for i in range(4): q.line([(x+dx-3+i*3,-16),(x+dx-6+i*9,9)],1.2,'Oil0')
def heap(p,at=(446,250),aw=0):
    p.shadow((at[0],at[1]+16),74,14)
    for i,(k,dx,dy,t) in enumerate((('leaf',-50,8,1.2),('ice',-34,-8,.75),('fork',36,-6,-.8),('moon',-14,14,1.4),('sun',28,16,-1.35))): lie(p,(at[0]+dx,at[1]+dy),k,t,.56,awake=aw)
def s1():
    p=bbg(); lie(p,(190,240),'leaf',1.35); lie(p,(232,296),'moon',1.45); p.lane((330,236),(560,262),22)
    W0(p,(276,234),lean=-10,step=1,left=(-60,-88),lp='open',lt=3,right=(58,-84),rp='open',rt=-.3); staff(p,(392,240),'sun',2.2,.52,awake=1,tag=True)
    for i in range(3): p.ring((414,226),26+i*7,1.4,'f4f1ea',.2,.5,gap=5)
    two(p,(494,262),(420,178),'up'); return p.done()
def s2():
    p=bbg(); [lie(p,q,k,t) for q,k,t in (((152,262),'leaf',1.35),((222,302),'moon',1.45),((452,300),'sun',-1.4),((474,232),'ice',1.3))]
    W0(p,(312,226),mode='lift',look=(.2,.8),angry=1,left=(-30,-54),lt=.3,lb=(-22,6),right=(32,-52),rt=2.9,rb=(24,6)); two(p,(204,232),(420,270),'up'); return say(p.done(),(410,34),'Who left these here?',16,(326,112))
def s3():
    p=bbg(); p.lane((250,244),(590,262),66); W0(p,(236,238),lean=10,step=1,left=(38,-84),right=(62,-96),held=dict(draw=lambda q:broom(q))); p.smoke((330,250),34,16,3,'Bone',.6)
    for q,k,t in (((352,262),'leaf',1.2),((392,238),'moon',.8),((410,274),'sun',1.5)): lie(p,q,k,t,awake=1)
    two(p,(452,186),(420,304),'up'); return p.done()
def s4():
    p=bbg(); heap(p); W0(p,(320,234),left=(-46,-62),right=(52,-70),held=dict(draw=lambda q:broom(q,52,20))); two(p,(190,262),(236,292)); return say(p.done(),(400,34),'There. Tidy.',16,(334,112))
def s5():
    p=bbg(); p.lane((222,238),(490,262),50); heap(p)
    for d in (-1,1): p.line([(430,250+d*44),(440,246+d*44),(450,250+d*44),(460,246+d*44)],1.4,hx('f4f1ea'),False)
    for i in range(5): p.line([(130-i*3,142+i*18),(176-i*3,144+i*18)],1.4,hx('f4f1ea'),False)
    W0(p,(240,240),lean=16,step=2,right=(66,-90),held=held_('fork',(76,-44),.5)); player(p,(518,262),0,8,-1,'up'); player(p,(400,170),1,12,1,'mad'); return p.done()
def s6():
    p=bbg(); impact(p,(420,226),100,4,60); flat(p,(334,250),mode='lift')
    for i,(k,x,y,t) in enumerate((('leaf',262,170,-.8),('ice',342,150,.3),('fork',452,152,.9),('moon',476,300,1.6),('sun',290,298,-1.5))): staff(p,(x,y),k,t,.52,awake=1,tag=True)
    for r_ in (100,140): p.ring((420,226),r_,3,'fff3a6',.7)
    stars(p,(446,196)); player(p,(518,270),0,8,-1,'mad'); player(p,(222,236),1,12,1,'mad'); p.shot((492,256),(-1,-.3),5,'Fire',28); p.beam((236,228),(340,230),4,'Ice'); return p.done()
# the big moment again: they lie, wake and get up. No rings
LAY=[]
def ring_staffs(p,front,up=0.,awake=0,look=True,c=(332,232),r=(128,62),glow=False,lay=False):
    for i,k in enumerate(TIPS+('sun','ice')):
        a=i*math.tau/8+.35; x,y=c[0]+math.cos(a)*r[0],c[1]+math.sin(a)*r[1]
        if (y>c[1])!=front: continue
        if lay: s=1 if i%2 else -1; staff(p,(x-s*26,y+8),k,s*1.35,.52,awake=awake,tag=not awake); continue
        p.shadow((x,y+2),10,3); staff(p,(x,y-up),k,math.cos(a)*-.22 if up else (.2 if i%2 else -.2),.52,awake=awake,tag=not awake,look=(-math.cos(a)*.9,-math.sin(a)*.8))
T.ring_staffs=ring_staffs
def lay(p,aw=0): ring_staffs(p,False,awake=aw,lay=True); return lambda:ring_staffs(p,True,awake=aw,lay=True)
PB=((172,292),(492,296))
def b1(): p=bbg(); f=lay(p); W0(p,(332,240),left=(-62,-96),lt=2.4,lp='open',right=(56,-66)); f(); two(p,*PB); return say(p.done(),(130,40),'the stand: empty',13,(105,70))
def b2(): p=bbg(); f=lay(p); W0(p,(332,240),left=(-30,-54),lt=.3,lb=(-22,6),right=(32,-52),rt=2.9,rb=(24,6),hatturn=.06); f(); two(p,*PB); return say(p.done(),(470,56),'Hm.',18,(372,110))
def b3(): p=bbg(amb='7c7098',power=.6); f=lay(p,2); W0(p,(332,240),left=(-30,-54),lt=.3,lb=(-22,6),right=(32,-52),rt=2.9,rb=(24,6)); f(); two(p,*PB,'up'); return p.done()
# play: phase two, he sweeps them up
def B():
    p=base(extra=[((420,240),120,'fff3a6',.4)],stand=2); p.lane((420,250),(590,268),50); lie(p,(486,282),'moon',1.42,.8)
    for d in (-1,1): p.line([(512,262+d*18),(520,259+d*18),(528,262+d*18),(536,259+d*18)],1.2,hx('f4f1ea'),False)
    lie(p,(84,262),'fork',1.3,.8); lie(p,(196,330),'leaf',1.45,.8)
    wizard(p,(398,258),lean=10,step=1,left=(-58,-84),lt=2.8,right=(66,-86),held=dict(draw=lambda q:staff(q,(74,-34),'ice',.42,.95,tag=True,group=False)))
    p.smoke((352,256),16,8,5,'Bone',.5)
    for i in range(5): p.line([(300-i*3,130+i*24),(336-i*3,132+i*24)],1.3,hx('f4f1ea'),False)
    # a kicked one
    for i in range(3): p.ring((206,206),30+i*8,1.4,'f4f1ea',.2,.5,gap=5)
    staff(p,(180,226),'sun',.9,.8,awake=1,tag=True); p.lane((250,196),(120,220),22)
    for i in range(4): p.shot((300-i*14,176+i*26),(-1,.25),5,'Ice',28)
    player(p,(618,254),0,8,-1,'mad'); player(p,(552,180),1,8,-1,'mad'); player(p,(262,312),2,14,1,'mad'); player(p,(116,196),3,1,1,'up'); p.shot((296,286),(1,-.6),3.6,'Fire',24); p.beam((542,178),(436,190),4,'Arc'); p.sparks((434,190),14,16,'Arc',2); p.motes(140,2); return bar(p.done(),'The Wizard',.58)
# start and end with the man
def rm(hole=True,**k): return base(**(Z|dict(c=(110,10),cand=((150,150),(520,150),(140,240),(520,236)),holer=26 if hole else 0,holeat=(300,206),stand=5,desk=True)|k))
KL=(440,216)
def sit(p,arm=None): p.shadow((374,150),40,7); wizard_back(p,(374,148),.66,0,0.,arm)
def m1(): p=rm(); kinglies(p,KL,k=.75); sit(p); two(p,(214,216),(262,236)); return p.done()
def m2(): p=rm(); kinglies(p,(450,222),k=.75); sit(p,[(34,-90),(66,-50),(-64,30)]); hand(p,(330,172),1.9,.8,'open'); player(p,(322,192),0,14,1,'up'); player(p,(240,232),1,12,1); return p.done()
def hw(p,at=(300,196),**k): W0(p,at,**(dict(mode='lift',left=(-46,-60))|k))
def m3(): p=rm(); kinglies(p,(460,224),k=.7); hw(p,(330,206),right=(62,-128),rt=-1.2,look=(.9,0)); player(p,(382,96),0,3,-1,'up'); player(p,(222,226),1,12,1,'up'); return say(p.done(),(500,70),'Huh. Still works.',16,(376,130))
def m4(): p=rm(); kinglies(p,(460,224),k=.7); hw(p,(330,206),right=(50,-134),rt=-1.2,look=(.9,0),angry=1.2,lean=5); player(p,(374,92),0,3,-1,'up'); player(p,(222,226),1,12,1,'up'); return say(p.done(),(500,70),"Didn't I drop you?",16,(376,130))
def m5(): p=rm(); kinglies(p,(460,224),k=.7); hw(p,(372,200),left=(-88,-52),lp='open',lt=2.6,right=(48,-62),look=(-.8,.7)); [p.line([(292+i*8,176),(292+i*8,188)],1,hx('f4f1ea'),False) for i in range(3)]; player(p,(300,206),0,14,1,'up'); player(p,(200,226),1,12,1,'up'); return say(p.done(),(130,70),'Oops.',18,(340,130))
def m6(): p=rm(); kinglies(p,(460,224),k=.7); hw(p,(372,200),right=(48,-62),left=(-44,-62),look=(-.8,.7),angry=1.2,lean=-6); p.dot((300,206),1,'7fc0f0',1,16); player(p,(300,204),0,14,1,'mad'); player(p,(200,226),1,12,1,'mad'); return say(p.done(),(130,70),'OOPS.',28,(340,130))
def o1(): p=rm(stand=0); kinglies(p,(402,226),k=.75); p.smoke((400,212),18,8,3,'Bone',.5); W0(p,(392,206),turn=-.55,mode='bald',mouth=1,look=(-.6,.4),singed=True,shadow=False,left=(-62,-112),lp='open',lt=4,right=(60,-116),rp='open',rt=-.9); two(p,(486,196),(200,230)); return p.done()
def o2(txt=None):
    p=rm(stand=0); kinglies(p,(440,222),k=.75); p.shadow((300,206),1,1); player(p,(300,196),0,0,1,'up'); 
    for x in (293,307): hand(p,(x,212),-1.57,.62,'fist')
    p.begin(); hat(p,(222,226),-.3,.75); p.end(); p.sparks((300,200),40,24,'Bone',5); player(p,(380,176),1,10,-1,'up'); im=p.done(); return say(im,(286,318),txt,16,(286,306)) if txt else im
def o3(): return o2('Huh. Still works.')
def o4(): p=rm(stand=0); W0(p,(372,204),mode='bald',singed=True,look=(-.8,.1),angry=.8,left=(-66,-90),lt=2.9,held=dict(draw=lambda q:q.paste(KING['undone'],(-74,-78),.95,-.05),under=True)); two(p,(200,226),(462,224)); return say(p.done(),(510,60),'You were in the way.',15,(400,130))
def o5(): p=rm(holer=40,stand=0); W0(p,(392,196),mode='bald',singed=True,look=(-.8,.8),left=(-76,-60),lp='open',lt=2.7); p.paste(KING['undone'],(300,208),.42,.7); two(p,(200,226),(462,224)); return say(p.done(),(130,70),'Oops.',18,(350,130))
def o6():
    p=rm(stand=0); sit(p); p.begin(); p.box(434,46,492,60,'Wood',rim=2); p.end(); p.limb([(462,62),(462,68),(467,69)],[1.4,1.4],'Spark'); player(p,(466,82),0,3,-1,'up'); p.begin(); p.box(440,178,478,204,'Oil',rim=3); p.limb([(459,178),(459,204)],[1.6,1.6],'Fire'); p.limb([(440,191),(478,191)],[1.6,1.6],'Fire'); p.end(); im=p.done(); d=ImageDraw.Draw(im); d.text((493,58),'DO NOT DROP',font=FB(9),fill=(244,241,234)); d.rectangle([506,294,542,309],fill=(212,208,224)); d.text((510,295),'NEW',font=FB(11),fill=(143,45,42)); return im
NS=SETS['N']; ES=SETS['E']
SETS.update(T=('1. He trips','You move him. He never looks where he walks.',(t1,t2,t3,t4,t5,t6),('Every staff he tires of goes over his shoulder, and lies there.','Stand so that one lies between you. If he will hit it, it shakes.','He runs at you. He looks at you, never at the floor.','His foot finds it.','Down he goes, all of him.','Now hit him, everybody.')),
 S=('1. He trips: and what he does about the mess','A floor full of staffs is a floor full of trouble. He never works out why.',(s1,s2,s3,s4,s5,s6),('Walking, his slipper sends one flying. The lane shows where.','Too many, and he gets cross. It was him.','He fetches a broom. The lane shows what he sweeps.','All of them in one heap.','Now stand behind the heap.','The biggest fall of all, and they lie everywhere again.')),
 H=('2. Hit it back','You move the staff. What he throws out is about to go off.',(h1,h2,h3,h4,h5,h6),('He throws out a staff that has begun to smoke.','It lies there and smokes. The circle shows how far it will blow.','Hit it with anything, and it flies the way you hit it.','Back to its owner.','It goes off.','He stands in his own smoke. Hit him.')),
 K=('3. Hide behind it','You move yourself. Nothing he casts gets past his own staffs.',(k1,k2,k3,k4,k5,k6),('A staff he throws sticks where you stood, and stays.','He holds one up, and it glows. That one fills the room.','Get behind a staff. His shots stop at it.','Those staffs are burnt and fall. His is empty.','He looks down the end of it.','There was one shot left. Hit him.')),
 B=('The big moment: everything he ever threw away','He has thrown out every staff he had. They were listening.',(b1,b2,b3,T.b4,T.b5,T.b6),tuple(SETS['B'][3][:5])+('No hat. They lie down again, and he takes the good one.',)),
 N=(NS[0],NS[1],(m1,m2,m3,m4,m5,m6),NS[3]), E=(ES[0],ES[1],(o1,o2,o3,o4,o5,o6),('Beaten, he backs away, and trips over the Favourite.',)+tuple(ES[3][1:])))
T.SETS.update(SETS)
if __name__=='__main__':
    ns=sys.argv[1:] or ['T','S','H','K','B','N','E']
    with ProcessPoolExecutor(4) as ex: r=[ex.submit(SETS[n][2][i]) for n in ns for i in range(6)]; s=ex.submit(B); r=[f.result() for f in r]; s.result().save('out/scene_B.png')
    for k,n in enumerate(ns): T.sheet(n,r[k*6:k*6+6])
