import sys; from cast import *; from scenes import base
from concurrent.futures import ProcessPoolExecutor
F=dict(S=1.,W=640,H=360)
NC=((52,190),(604,190),(52,330),(604,330))
def bg(cand=NC,**k): return base(**(F|dict(cand=cand)|k))
def quill(p,at): p.limb([at,(at[0]+14,at[1]-34)],[2,1],'Bone')
def desk2(p): p.begin(); p.box(190,60,450,92,'Wood',rim=3); p.mass([(260,60),(350,56),(362,76),(268,78)],'Bone',rim=1,smooth=False); p.box(410,30,424,64,'Fire',rim=2); p.box(426,36,438,64,'Water',rim=2); p.end()
def back(p,tilt=0.,side=0,arm=None): desk2(p); p.shadow((320,196),90,12); wizard_back(p,(320,194),1.4,side,tilt,arm)
def kinglies(p,at,turn=1.45,k=.85): p.shadow((at[0],at[1]+16),70,9); p.paste(KING['undone'],at,k,turn)
ROOM=dict(desk=False,holer=34)
def dark(p,c='3a3560',a=1.): p.img*=hx(c)/255*a
# --- A
HC=(320,250); HR=98
def bighat(p,c,turn=0.,k=2.6): p.begin(); hat(p,c,turn,k); p.end()
def crew(p,a='mad',spots=((262,240),(372,232),(300,302),(548,290))):
    for i,q in enumerate(spots): player(p,q,i,(14,10,13,9)[i],1 if q[0]<320 else -1,a)
HK=dict(desk=False,holer=30)
def a1():
    p=bg(**HK); giant(p,left=(120,176),right=(520,96),rpose='flat',rt=-.5,mode='bald',look=(0,.9),angry=.7); bighat(p,(452,250),.16,1.9); ghand(p,(520,96),-.35,1.,'fist',-1); crew(p,'up',((262,240),(332,300),(230,310),(590,300))); return say(p.done(),(214,206),'Hold still.',18,(292,140))
def a2():
    p=bg(**HK); giant(p,left=(96,150),right=(544,150),mode='bald',look=(0,.95),angry=.7); m=np.hypot(p.X-320,p.Y-250)<HR; p.img[m]*=.42; p.warn(HC,HR,.16); p.ring(HC,HR*.72,2,'ffa23c',.4,gap=24); crew(p,'up'); return p.done()
def a3():
    p=bg(**HK); giant(p,left=(96,120),right=(544,120),mode='bald',look=(0,.95),angry=.9); impact(p,(320,300),150,5,70); bighat(p,(320,286),.03,2.35)
    for r in (150,186): p.ring((320,286),r,3,'fff3a6',.6)
    player(p,(588,300),3,9,-1,'up'); return p.done()
def inhat(p,crack=0,fingers=True):
    q=np.hypot(p.X-320,p.Y-250); m=q<HR; o=p.img.copy(); p.img[m]=o[m]*.13+hx('4a1450')*.10
    an=np.arctan2(p.Y-250,p.X-320); fold=m&(np.abs(np.sin(an*9))<.05)&(q>30); p.img[fold]=p.img[fold]*.6+hx('4a1450')*.35
    rng=np.random.default_rng(4)
    for i in range(9): a,r=rng.uniform(0,6.28),rng.uniform(20,82); c=(320+math.cos(a)*r,250+math.sin(a)*r); p.disc(c,4+rng.uniform(0,3),'fff3a6',.55); p.light(c,1,'ffffff',0)
    for r,w,c in ((HR+7,15,PAL['Void'][0]),(HR+8,9,PAL['Void'][1]),(HR+10,3,PAL['Void'][2])):
        k=np.abs(q-r)<w/2; p.img[k]=c
    for r in (HR-1,HR+15): p.img[np.abs(q-r)<1]=OUT
    if fingers:
        for a,t in ((2.55,0),(.5,0)):
            for i in range(4):
                b=a+(i-1.5)*.17; e=(320+math.cos(b)*(HR-32+abs(i-1.5)*5),250+math.sin(b)*(HR-32+abs(i-1.5)*5)); s_=(320+math.cos(b)*(HR+4),250+math.sin(b)*(HR+4)); p.begin(); p.limb([s_,e],[8,6.6],'Skin'); p.ball(e,4,4,'Bone'); p.end()
def a4():
    p=bg(**HK); giant(p,left=(96,60),right=(544,60),mode='bald',look=(0,.95),angry=.3); inhat(p); p.lane((236,206),(330,262),34,alpha=.3)
    for i,q in enumerate(((290,232),(362,216),(312,304))): p.ring(q,15,1.4,'7fc0f0 f59ab8 8fd46a'.split()[i],.5)
    crew(p,'up',((290,232),(362,216),(312,304),(560,290))); return say(p.done(),(136,238),'Got them.',16,(270,126))
def a5():
    p=bg(**HK); giant(p,left=(96,60),right=(544,60),mode='bald',look=(0,.95),angry=-.6); inhat(p,fingers=False)
    for i,a in enumerate((-2.5,-.75,1.9,.35,3.0)):
        c=(320+math.cos(a)*HR,250+math.sin(a)*HR); p.bolt((320+math.cos(a-.3)*HR,250+math.sin(a-.3)*HR),(320+math.cos(a+.3)*HR,250+math.sin(a+.3)*HR),i,2.4,'ffa23c','fffbe8',.3); p.beam(c,(320+math.cos(a)*(HR+62),250+math.sin(a)*(HR+62)),12,'Spark',1.4); p.sparks(c,40,26,'Spark',i)
    p.shot((262,196),(-1,-.9),6,'Fire',34); p.beam((372,220),(392,184),6,'Arc'); p.shot((288,330),(-.35,1),6,'Water',30); p.shot((452,268),(-1,-.25),6,'Void',34); p.ring((320,250),HR+30,3,'fff3a6',.7); crew(p,'mad',((290,232),(362,230),(312,300),(560,290))); return p.done()
def a6():
    p=bg(**HK,extra=[((320,250),200,'fff3a6',.8)]); giant(p,left=(82,120),right=(558,120),lt=.5,rt=-.5,mode='bald',look=(-.2,-.9),angry=-.8,mouth=1.2)
    for i in range(16): a=i*math.tau/16; p.line([(320+math.cos(a)*120,250+math.sin(a)*92),(320+math.cos(a)*170,250+math.sin(a)*130)],2,hx('fff3a6'),False)
    p.ring((320,250),112,3,'fff3a6',.8); p.sparks((320,240),190,110,'Spark',4); bighat(p,(470,72),.75,1.5); crew(p,'mad'); p.shot((282,196),(.3,-1),6,'Fire',30); p.beam((366,216),(336,170),6,'Arc'); p.shot((312,250),(.1,-1),6,'Water',34); p.sparks((332,166),40,40,'Fire',8); return p.done()
# --- B
Z=dict(S=1.5,W=640,H=360)
def ring_staffs(p,front,up=0.,awake=0,look=True,c=(332,232),r=(128,62),glow=False):
    for i,k in enumerate(TIPS+('sun','ice')):
        a=i*math.tau/8+.35; x,y=c[0]+math.cos(a)*r[0],c[1]+math.sin(a)*r[1]
        if (y>c[1])!=front: continue
        p.shadow((x,y+up*.12),10,3); t=(-.22 if i%2 else .2) if not up else math.cos(a)*-.22; staff(p,(x,y-up),k,t,.52,awake=awake,tag=not awake,look=(-math.cos(a)*.9,-math.sin(a)*.8) if look else (0,0))
        if glow: p.ring((x,y),13,1.6,'7fc0f0 d9477a 8fd46a c99af0'.split()[i%4][:6],.7)
def bbg(**k): return base(**(Z|dict(c=(118,66),cand=((160,110),(520,110),(152,300),(526,300)),stand=0,holer=0,holeat=None)|k))
def b1():
    p=bbg(); ring_staffs(p,False); wizard(p,(332,240),k=.72,left=(-62,-96),lt=2.4,lp='open',right=(56,-66)); ring_staffs(p,True); player(p,(214,268),0,14,1,'mad'); player(p,(456,262),1,10,-1,'mad'); return say(p.done(),(130,40),'the stand: empty',13,(105,70))
def b2():
    p=bbg(); ring_staffs(p,False); wizard(p,(332,240),k=.72,left=(-30,-54),lt=.3,lb=(-22,6),right=(32,-52),rt=2.9,rb=(24,6),hatturn=.06); ring_staffs(p,True); player(p,(214,268),0,14,1); player(p,(456,262),1,10,-1); return say(p.done(),(470,56),'Hm.',18,(372,110))
def b3():
    p=bbg(amb='7c7098',power=.6); ring_staffs(p,False,2,2); wizard(p,(332,240),k=.72,left=(-30,-54),lt=.3,lb=(-22,6),right=(32,-52),rt=2.9,rb=(24,6)); ring_staffs(p,True,2,2)
    for i in range(8): a=i*math.tau/8+.35; p.sparks((332+math.cos(a)*128,232+math.sin(a)*62),14,8,'Spark',i)
    player(p,(214,276),0,14,1,'up'); player(p,(456,272),1,10,-1,'up'); return p.done()
def b4():
    p=bbg(amb='645a88',power=.5); ring_staffs(p,False,16,2,glow=True); p.ring((332,234),104,2,'fff3a6',.5); wizard(p,(332,240),k=.72,mode='lift',look=(.8,.3),left=(-52,-92),lp='open',lt=3.8,right=(52,-92),rp='open',rt=-.7); ring_staffs(p,True,16,2,glow=True); player(p,(204,290),0,14,1,'mad'); player(p,(466,288),1,10,-1,'mad'); return say(p.done(),(500,60),'...Oops.',18,(372,116))
def b5():
    p=bbg(amb='645a88',power=.4,extra=[((332,180),190,'fff3a6',1.6)]); C=['Fire','Ice','Arc','Void','Leaf','Water','Spark','Ice']; ring_staffs(p,False,16,2)
    p.dot((332,178),50,'fff3a6',1.6,34); wizard(p,(332,240),k=.72,mode='bald',look=(0,-.4),angry=-.4,mouth=1,left=(-60,-116),lp='open',lt=4,right=(60,-116),rp='open',rt=-.9,singed=True)
    for i in range(8):
        a=i*math.tau/8+.35; y=232+math.sin(a)*62-16-60; q=(332+math.cos(a)*(128),y); e=(332+math.cos(a)*22,186+math.sin(a)*24); p.beam(q,e,6,C[i],1.3); p.dot(q,6,'fff3a6',1,8)
    ring_staffs(p,True,16,2); 
    for r in (84,120,150): p.ring((332,190),r,3,'fff3a6',.8)
    p.sparks((332,180),150,120,'Spark',4); p.sparks((332,180),120,60,'Fire',5); p.begin(); hat(p,(392,96),.8,.7); p.end(); player(p,(204,290),0,14,1,'mad'); player(p,(466,288),1,10,-1,'mad'); return p.done()
def b6():
    p=bbg(extra=[((400,200),90,'fff3a6',.5)]); impact(p,(320,244),60,3,20); 
    for i,(x,y,t) in enumerate(((176,222,1.2),(200,284,-1.3),(258,300,1.4),(470,300,-1.2),(486,226,1.35))): staff(p,(x+(-26 if t>0 else 26),y),TIPS[i],t,.5,awake=0)
    p.paste(KING['undone'],(412,196),.62,.18); wizard(p,(322,246),k=.72,mode='bald',look=(-.5,.5),angry=1,singed=True,left=(-46,-52),right=(76,-62),lean=4); p.smoke((318,96),14,10,5,'Stone',.6); player(p,(222,322),0,14,1,'mad'); p.begin(); hat(p,(222,300),-.12,.36); p.end(); return say(p.done(),(130,96),'Fine. The good one.',16,(290,140))
# --- C
def cstick(q): q.box(56,-76,62,-60,'Spark',rim=1); q.mass([(53,-76),(54,-96),(64,-97),(65,-76)],'Bone',rim=3,smooth=False); q.ball((59,-76),10,3,'Spark')
CR=dict(desk=False,bed=False,holer=28,holeat=(200,270),cand=((250,112),(392,112),(70,330),(590,330)))
man=lambda q:wizard(q,(0,0),shadow=False,k=1.,left=(-96,-104),lt=2.9,lb=(0,14),right=(66,-66),held=dict(draw=lambda z:staff(z,(-120,-20),'fork',-.2,1.35,group=False),under=True))
def cc(p,mouth=0,fl=True,right=(60,-64),st=True,at=(500,138),**k):
    wizard(p,at,k=.62,right=right,left=(-42,-52),mouth=mouth,held=dict(draw=cstick) if st else None,**k)
    if fl: flame(p,(at[0]+36,at[1]-62),.95)
CX=[((500,70),200,'ffa23c',1.)]
def pl(p,a='mad'): player(p,(290,330),0,14,1,a); player(p,(560,250),1,10,-1,a)
def c1(): p=bg(**CR,lit=(1,0,1,1),amb='6c5f92',extra=CX); shadowman(p,(500,130),190,1.,-150,man,look=(-.4,.7)); cc(p); pl(p); return say(p.done(),(420,30),'Who is there?',16,(478,40))
def c2(): 
    p=bg(**CR,lit=(1,0,1,0),amb='5a4f80',extra=CX); shadowman(p,(500,130),205,1.15,-150,man,look=(.8,.2)); p.light((0,0),1,'000000',0); cc(p,fl=False,right=(62,-104)); flame(p,(537,30),1.5); p.sparks((537,30),26,24,'Fire',3); pl(p); return say(p.done(),(424,36),'Ow.',18,(482,52))
def c3():
    p=bg(**CR,lit=(0,0,0,0),amb='463e6c',power=.2,extra=[((556,150),130,'ffa23c',.8)]); shadowman(p,(500,130),215,1.4,-120,man,look=(.6,-.4),eyescale=1.1); wizard(p,(500,138),k=.62,left=(-50,-90),lp='open',lt=3.7,right=(50,-94),rp='open',rt=-.6,hatturn=.1); p.push((560,150),.9,.62); p.begin(); p.push((-59,76)); cstick(p); p.pop(); p.end(); p.pop(); flame(p,(580,150),.8,8); p.sparks((570,146),30,20,'Spark',2); pl(p,'up'); return say(p.done(),(420,30),'Oops.',18,(478,44))
def c4():
    p=bg(**CR,lit=(0,0,0,0),power=0.,amb='1c1832'); wizard(p,(500,138),k=.62); p.img*=.12; pl(p,'up')
    for q in ((290,330),(560,250)): p.ring(q,17,1.4,'7fc0f0' if q[0]<400 else 'f59ab8',.4)
    return p.done()
def bigdark(p,lk=(0,.7),a=1.):
    p.img*=.10; X=p.X/p.S; Y=p.Y/p.S
    for d in (-1,1): shadoweye(p,(320+d*118,176),62,lk,-d*.5)
def c5():
    p=bg(**CR,lit=(0,0,0,0),power=0.,amb='1c1832'); bigdark(p)
    for s_ in (0,1,2,3): p.lane((60+s_*150,372),(130+s_*130,262),30,alpha=.34)
    pl(p,'up'); 
    for q in ((290,330),(560,250)): p.ring(q,17,1.4,'7fc0f0' if q[0]<400 else 'f59ab8',.4)
    return bar(p.done(),'The Wizard',.28,W=260)
def c6():
    p=bg(**(CR|dict(cand=((250,112),(392,112),(70,330),(590,330)))),power=1.,extra=[((430,240),170,'fff3a6',.6)]); q=Pic(10,10); a=np.arctan2(p.Y-206,p.X-470); m=np.hypot((p.X-470)/52,(p.Y-206)/30)<1+.12*np.sin(a*7+1)+.06*np.sin(a*13); p.img[m]=hx('0c0a16'); e=m&~nd.binary_erosion(m,iterations=1); p.img[e]=hx('a0309a'); p.add(e,'a0309a',.5,5)
    for d in (-1,1): shadoweye(p,(470+d*17,204),11,(-.6,0),d*.6)
    cc(p,fl=False,right=(52,-60),st=False); pl(p); p.shot((420,232),(1,-.35),6,'Fire',34); p.beam((548,240),(512,216),6,'Arc'); p.sparks((486,206),60,60,'Spark',4); p.ring((470,206),74,2.4,'fff3a6',.7); p.shot((330,300),(1,-.7),6,'Ice',30); return say(p.done(),(408,34),'That is better.',16,(478,46))
# --- how it starts
def n1(): p=bg(**ROOM); kinglies(p,(420,292)); back(p); p.sparks((420,290),60,30,'Spark',3); player(p,(236,292),0,14,1,'mad'); player(p,(300,328),1,14,1); return p.done()
def n2():
    p=bg(**ROOM); kinglies(p,(450,300)); back(p,0,0); sleeve(p,(384,84),(246,206),(70,50),(24,30,36)); ghand(p,(236,214),.35,.62); p.ring((214,300),22,2.4,'7fc0f0',1.); player(p,(214,300),0,14,1,'up'); player(p,(320,332),1,12,-1); return p.done()
def holdf(p,look,ang,at=(436,120),pat=None,mode='lift',lp='flat',let=False):
    pt=pat or (at[0]-26,at[1]+88)
    giant(p,left=(120,180),right=at,rt=.2,look=look,angry=ang,mode=mode,held=lambda q:None); player(p,pt,0,3,-1,'up'); p.ring(pt,17,1.4,'7fc0f0',.5)
def n3(): p=bg(**ROOM); kinglies(p,(520,330)); holdf(p,(.5,.6),0); player(p,(300,332),1,12,1,'up'); return say(p.done(),(300,226),'Huh. Still works.',18,(318,150))
def n4(): p=bg(**ROOM); kinglies(p,(520,330)); holdf(p,(.7,.7),1.); player(p,(300,332),1,12,1,'up'); return say(p.done(),(286,226),"Didn't I drop you?",18,(318,150))
def n5():
    p=bg(**ROOM); kinglies(p,(540,330)); giant(p,left=(120,180),right=(352,132),rt=.08,look=(.1,.9),angry=0,held=lambda q:player(q,(322,246),0,14,1,'up')); 
    for i in range(3): p.line([(312+i*10,212),(312+i*10,226)],1,hx('f4f1ea'),False)
    player(p,(236,330),1,12,1,'up'); return say(p.done(),(196,196),'Oops.',18,(296,152))
def n6():
    p=bg(**ROOM,lit=(1,1,1,1)); kinglies(p,(540,330)); giant(p,left=(120,180),right=(520,180),look=(0,.95),angry=.9); p.ring((320,246),24,2,'7fc0f0',1.); player(p,(320,240),0,14,1,'mad'); player(p,(236,330),1,12,1,'mad'); return say(p.done(),(196,196),'OOPS.',28,(296,152))
# --- how it ends
def e1():
    p=bg(**ROOM); kinglies(p,(420,250)); p.begin(); p.mass([(200,-40),(520,-40),(540,70),(500,120),(230,120),(190,70)],rim=40,**BIG)
    p.end(); p.begin(); p.mass([(236,104),(330,104),(338,150),(300,170),(230,160)],'Fire',rim=16,lean=.8,wob=0); p.ball((276,150),16,14,'Bone'); p.end()
    p.begin(); p.mass([(396,112),(480,96),(508,150),(486,204),(420,226),(388,180)],'Fire',rim=18,lean=.8,wob=0); p.ball((440,208),18,15,'Bone'); p.end()
    for i in range(5): p.line([(520+i*8,150+i*18),(548+i*8,140+i*18)],2,hx('f4f1ea'),False)
    p.sparks((430,236),70,40,'Spark',3); player(p,(180,300),0,14,1,'mad'); player(p,(250,326),1,14,1,'up'); return p.done()
def holehand(p,face=False):
    y=250; p.push((320,y-6)); p.pop()
    p.begin(); p.limb([(290,y+24),(292,y+4),(298,y-9)],[9,9,8],'Skin'); p.limb([(307,y+26),(308,y+4),(312,y-11)],[9.4,9.4,8.4],'Skin'); p.limb([(325,y+26),(325,y+4),(326,y-11)],[9.4,9.4,8.4],'Skin'); p.limb([(342,y+24),(342,y+4),(340,y-9)],[8.6,8.6,7.6],'Skin')
    for x,yy in ((299,y-12),(313,y-14),(326,y-14),(339,y-12)): p.ball((x,yy),4.4,4,'Bone')
    p.end()
def bigplayer(p,at,row=0,turn=0.): p.paste(HEAD.crop((0,row*96,96,row*96+96)),at,1.7,turn)
def e2(t=None):
    p=bg(desk=False,holer=50); desk2(p); kinglies(p,(500,280)); bigplayer(p,(320,234)); holehand(p); 
    x,y=300,214
    for d in (-5.2,5.2): p.ball((x+d,y),5,6.4,colour='14121f'); p.ball((x+d,y),4.2,5.6,colour='f4f1ea'); p.ball((x+d+1,y+2),1.8,2.2,colour='14121f')
    p.begin(); hat(p,(196,292),-.3,1.5); p.end(); p.sparks((320,240),80,40,'Bone',5); player(p,(410,190),1,10,-1,'up'); im=p.done(); return say(im,t,'Huh. Still works.',18,(330,268)) if t else im
def e3(): return e2((330,318))
def e4():
    p=bg(**ROOM); 
    giant(p,left=(120,180),right=(420,60),rt=.3,look=(.3,.9),angry=.2,mode='bald',held=lambda q:q.paste(KING['undone'],(372,196),.85,.1)); player(p,(220,300),0,14,1); player(p,(262,328),1,14,1); return say(p.done(),(196,206),'You were in the way.',16,(296,150))
def e5():
    p=bg(desk=False,holer=60); giant(p,left=(100,150),right=(520,140),rpose='flat',look=(0,.95),mode='bald',face=(320,60)); X=np.hypot(p.X-320,p.Y-248)<58; o=p.img.copy(); p.paste(KING['undone'],(322,262),.5,.7); 
    p.sparks((320,240),40,24,'Spark',3); player(p,(196,316),0,14,1); player(p,(440,322),1,10,-1); return say(p.done(),(196,206),'Oops.',18,(296,120))
def e6():
    p=bg(desk=False,holer=34,stand=5); back(p); p.begin(); p.box(438,8,520,34,'Wood',rim=2); p.end(); p.limb([(478,38),(478,46),(484,48)],[1.6,1.6],'Spark'); player(p,(484,64),0,3,-1,'up'); p.begin(); p.box(520,176,566,208,'Oil',rim=3); p.limb([(543,176),(543,208)],[2,2],'Fire'); p.limb([(520,192),(566,192)],[2,2],'Fire'); p.end(); im=p.done(); d=ImageDraw.Draw(im); f=FB(9); d.text((447,15),'DO NOT DROP',font=f,fill=(244,241,234)); d.rectangle([528,212,560,226],fill=(212,208,224)); d.text((532,213),'NEW',font=FB(10),fill=(143,45,42)); return im
SETS=dict(
 A=('A. The giant: the hat','To him you are something small on the carpet. He does what anybody does.',(a1,a2,a3,a4,a5,a6),('He takes off his hat.','A ring shows where it comes down. Get out, or stay in.','The hat comes down over the carpet.','Seen from above, the hat is see-through. Moth holes let light in, and his fingers feel for you.','Hit the hat, from the inside or the outside, until it bursts.','The hat is gone, and he is bald. This is the moment to hit him.')),
 B=('B. The man: everything he ever threw away','He has thrown out every staff he had. They were listening.',(b1,b2,b3,b4,b5,b6),('He throws the last one and reaches for the next. There is no next.','He pats his pockets.','One after another, the staffs on the floor open their eyes.','They get up.','All at once.','No hat, no staffs, and one good one left on the floor.')),
 C=('C. The shadow: he drops the candle','His shadow is only as big as the dark it stands in.',(c1,c2,c3,c4,c5,c6),('He holds up a candle to see. His shadow sees you first.','The wax reaches his thumb.','He lets go.','Dark. Your rings and your eyes are all there is.','The floor opens its eyes.','You light the candles. It has nowhere left to stand: hit it.')),
 N=('How he comes to notice you','A run after your first win. The first three pictures are the ending you know.',(n1,n2,n3,n4,n5,n6),('The Favourite falls. He writes on.','One hand feels for it, and finds whoever did the most damage.','As the first time.','And then he looks again.','He does what he always does.','The first time, you were asleep. Now you float.')),
 E=('How it ends','He is never killed. He trips.',(e1,e2,e3,e4,e5,e6),('Beaten, he backs away, and steps on the Favourite.','He goes down his own hole. The one with the most damage lies across it.','He hangs from you, and thinks about it.','He climbs out, and has found who did it.','The Favourite goes down. The credits roll over it falling.','After the credits. You have a hook of your own. A parcel has come.')))
def frame(j): return SETS[j[0]][2][j[1]]()
def sheet(n,ims):
    t,sub,fs,caps=SETS[n]
    o=Image.new('RGB',(1960,952),(24,22,34)); d=ImageDraw.Draw(o); d.text((20,14),t,font=FB(26),fill=(244,241,234)); d.text((20,50),sub,font=FR(17),fill=(163,159,184))
    for i,im in enumerate(ims):
        x,y=14+(i%3)*646,86+(i//3)*430; o.paste(im,(x,y)); d.rectangle([x-1,y-1,x+640,y+360],outline=(74,70,99)); d.text((x+4,y+369),f'{i+1}',font=FB(18),fill=(242,194,48)); 
        w=caps[i]; ln=[]; cur=''
        for q in w.split(): 
            if d.textlength(cur+' '+q,FR(17))>600: ln.append(cur); cur=q
            else: cur=(cur+' '+q).strip()
        ln.append(cur)
        for k,q in enumerate(ln): d.text((x+26,y+369+k*22),q,font=FR(17),fill=(244,241,234))
    o.save(f'out/strip_{n}.png',optimize=True)
if __name__=='__main__':
    ns=sys.argv[1:] or 'ABCNE'
    with ProcessPoolExecutor(4) as ex: r=list(ex.map(frame,[(n,i) for n in ns for i in range(6)],chunksize=1))
    for k,n in enumerate(ns): sheet(n,r[k*6:k*6+6])
