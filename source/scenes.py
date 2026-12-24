import sys; from cast import *
def base(S=2.,W=1280,H=720,c=(0,0),stand=5,cand=((258,92),(470,92),(70,330),(570,330)),lit=None,amb='a894bc',extra=(),desk=True,power=.75,holer=36,**k):
    p=Pic(W,H,S,*c); room(p,desk=desk,stand=stand,holer=holer,**k); finish(p,amb=amb,lights=[(x,y-20) for i,(x,y) in enumerate(cand) if lit is None or lit[i]],extra=extra,power=power)
    for i,q in enumerate(cand): candle(p,q,.8 if q[1]<100 else 1,lit is None or lit[i])
    p.lm[:]=1; return p
def A():
    p=base(extra=[((150,270),120,'fff3a6',.5),((470,250),120,'4fd6dc',.5)],stand=4,holer=34,cand=((52,190),(604,190),(604,330)))
    p.warn((205,290),0) if False else None
    impact(p,(132,262),86,5,44); 
    for r,w in ((78,3),(100,2)): p.ring((132,262),r,w,'fff3a6',.6)
    p.warn((398,300),34)
    # a broadside of ice down the room from the staff he holds as a pen
    giant(p,left=(132,186),right=(500,150),lt=.05,rt=.25,lpose='flat',look=(.35,.9),angry=.6,held=lambda q:staff(q,(532,128),'ice',3.42,1.35,awake=1,tag=True,look=(0,-.5)))
    for i in range(5): p.shot((388+i*30-10,302+abs(i-2)*-3),(-.12,1),5.4,'Ice',30)
    for i in range(5): p.shot((402+i*30-10,342),(-.12,1),5.4,'Ice',26)
    p.dot((499,283),9,'4fd6dc',1.2,14)
    player(p,(232,305),0,14,-1,'mad'); player(p,(262,318),1,12,-1,'mad'); player(p,(372,268),2,0,1,'up'); player(p,(590,268),3,8,-1,'up')
    p.shot((206,268),(-1,-.45),3.4,'Fire',22); p.beam((269,306),(332,212),5,'Arc'); p.sparks((332,210),20,26,'Arc',4); p.dot((332,210),6,'b4e82a',1,10)
    p.motes(160,2); return bar(p.done(),'The Wizard',.52)
def B():
    p=base(extra=[((212,250),110,'7fc0f0',.5),((430,240),120,'4fd6dc',.5)],stand=2)
    p.lane((440,262),(612,226),26)
    # thrown out: one of yours, one that still copies him, one in the air
    for at,kind,tn,aw in (((150,268),'moon',-.16,1),((520,322),'fork',.2,0)): p.shadow(at,15,5); 
    p.ring((150,268),22,2.2,'7fc0f0',.8); p.ring((150,268),27,1,'3b73c9',.5)
    staff(p,(150,268),'moon',-.16,.8,awake=2,tag=True,look=(.8,-.2)); staff(p,(520,322),'fork',.2,.8,awake=0,tag=True)
    p.ring((520,322),20,1.6,'e0592f',.4,gap=9)
    for i in range(3): p.shot((196+i*34,212-i*2),(1,-.06),4.6,'Void',26)
    def ice(q): staff(q,(-64,-22),'ice',-.38,.95,awake=0,tag=True,group=False)
    wizard(p,(398,262),left=(-66,-72),lt=2.6,lb=(-14,16),right=(70,-116),rp='open',rt=-.5,rb=(14,8),lean=6,held=dict(draw=ice,under=True))
    # the sun staff, just thrown over his shoulder
    for i,a in enumerate((.18,.3,.5)): pass
    p.smoke((505,190),12,8,3,'Bone',.4); staff(p,(512,212),'sun',1.25,.8,awake=1,tag=True,look=(0,-.7))
    for i in range(4): p.line([(478-i*9,170+i*9),(508-i*9,166+i*9)],1.2,hx('f4f1ea'),False)
    for i in range(4): p.shot((286-i*10,168+i*28),(-1,.12),5.4,'Ice',28)
    for i in range(4): p.shot((484-i*8,238+i*22),(-1,.35),4.4,'Arc',22)
    p.dot((338,152),8,'4fd6dc',1.2,14)
    player(p,(118,290),0,14,1,'mad'); player(p,(250,318),1,13,1,'mad'); player(p,(440,334),2,12,-1,'up'); player(p,(596,262),3,8,-1,'up')
    p.shot((300,300),(.8,-.6),3.4,'Fire',22); p.motes(160,2); return bar(p.done(),'The Wizard',.58)
def Cc():
    cand=((250,132),(388,150),(70,320),(590,300)); p=base(cand=cand,lit=(1,0,1,0),amb='6c5f92',power=1.15,extra=[((500,70),200,'ffa23c',1.)],stand=5,desk=False,bed=False,holer=30,holeat=(480,268))
    man=lambda q:wizard(q,(0,0),shadow=False,k=1.,left=(-96,-104),lt=2.9,lb=(0,14),right=(66,-66),held=dict(draw=lambda z:staff(z,(-120,-20),'fork',-.2,1.35,group=False),under=True))
    shadowman(p,(500,130),190,1.0,-150,man,look=(-.7,.7),eyescale=.95)
    p.lane((40,268),(262,196),44)
    def cs(q): q.box(56,-76,62,-60,'Spark',rim=1); q.mass([(53,-76),(54,-96),(64,-97),(65,-76)],'Bone',rim=3,smooth=False); q.ball((59,-76),10,3,'Spark')
    wizard(p,(500,138),k=.62,right=(60,-64),left=(-42,-52),held=dict(draw=cs)); flame(p,(536,76),.95)
    for i in range(3): a=2.7+i*.3; p.shot((236+math.cos(a)*46,208+math.sin(a)*46),(math.cos(a),math.sin(a)),5,'Void',24)
    player(p,(146,326),0,13,1,'mad'); player(p,(452,330),1,10,-1,'mad'); player(p,(110,190),2,1,1,'up'); player(p,(596,196),3,9,-1,'up')
    p.shot((428,306),(-.8,-.6),3.6,'Fire',22); p.beam((588,190),(452,196),4,'Ice'); p.sparks((450,196),16,18,'Ice',3); p.motes(110,2); return bar(p.done(),'The Wizard',.82)
if __name__=='__main__': n=sys.argv[1]; dict(A=A,B=B,C=Cc)[n]().save(f'out/scene_{n}.png')
