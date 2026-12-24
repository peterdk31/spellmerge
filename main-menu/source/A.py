from cast import *
CX,CY,RH=446,80,62
def scene():
    p=Pic(); sx,sy=446,238
    lights=[(sx,sy,46,(1.25,.62,.25),2.4,85),(sx+30,sy+20,40,(.7,1.0,.15),.7,60)]
    i=shaftwall(p,CX,CY,RH,lights,(.10,.10,.21),courses=12,n=30,seed=4)
    F=[P['fire'][2],P['ice'][1],P['arc'][1],P['blight'][2],P['void'][2]]
    for k,(x,y,q) in enumerate([(268,26,3.4),(338,30,2.7),(600,34,3.3),(545,58,2.2),(612,226,3.0),(404,170,1.9),(376,338,3.6),(478,336,3.6),(292,152,2.6),(506,166,1.7)]):
        d=math.hypot(sx-x,sy-y); niche(p,x,y,F[k%5],q,((sx-x)/d,(sy-y)/d),mood=.2+.2*(k%2))
    room_disc(p,CX,CY,RH,None); wizard_up(p,CX,CY,RH)
    beam(p,CX,CY,RH,[(1.2,.5,.6),(2.1,.42,.75),(.45,.22,.5),(2.75,.2,.5),(-2.9,.16,.35)],(1,.8,.5),.62,3)
    p.glow(CX,CY,130,(1,.72,.38),.35,8)
    # the dark behind the buttons
    p.over(OUT,band(smooth(300,30,p.X)*.72,9,.9))
    # the merged spell: a fire with a void round it, frost off it, storm to every staff
    S=[('moon',338,268,-2.35,5.4,3,'heavy','neutral',(-.2,.6),-.3),('curl',352,128,2.5,3.3,1,'round','raised',(.7,.6),.2),
       ('star',556,166,-.75,4.5,4,'narrow','furious',(-.5,-.9),.12),('crystal',538,276,.62,5.4,2,'wide','worried',(-.4,-1),.25)]
    fireball(p,sx,sy,40,3,cols=[(.10,P['void'][0]*.8),(.16,P['void'][1]),(.2,P['void'][0])],tongues=1.3)
    ths=[]
    ls=lights+[(CX,CY-30,90,(1.15,.95,.68),1.5,190)]
    for h,x,y,a,s,rp,st,mo,lk,tn in S: ths.append(staff(h,x,y,a,s,rp))
    p.glow(sx,sy,120,(1,.5,.18),.55,8)
    fireball(p,sx,sy,30,8)
    for k,(t,sd) in enumerate(zip(ths,(5,9,14,23))): bolt(p,(sx,sy),tip(t,12),sd,.8 if k!=1 else .6,fork=2)
    for q in range(11):
        a=q*2*math.pi/11+.3; rr=44+13*math.sin(q*2.6); shard(p,sx+rr*math.cos(a),sy+rr*math.sin(a),a,7+3*math.sin(q*1.7),2.4)
    for k,(path,c) in enumerate(CARDS[:4]): b=[-2.0,-.62,1.95,1.1][k]; q=[74,78,74,80][k]; card(p,sx+q*math.cos(b),sy+q*math.sin(b),[-.5,.4,.35,-.4][k],[.72,.8,.95,.9][k],path,c)
    for t,(h,x,y,a,s,rp,st,mo,lk,tn) in zip(ths,S):
        # the way it fell, thin lines back up to the hole
        for q in(-2.2,.4,2.6):
            ox,oy=x+q*s*1.6,y+q*s*.8; dx,dy=CX-ox,CY-oy; d,tt=seg(p.X,p.Y,(ox+dx*.12,oy+dy*.12),(ox+dx*.62,oy+dy*.62)); p.add((1,.85,.6),(d<.55)*(1-tt)*.75)
        put(p,t,ls,(.2,.18,.3)); face(p,t,look=lk,mood=mo,style=st,turn=tn)
    motes(p,190,5,(1,.85,.55),fn=lambda x,y:np.clip(1.25-math.hypot(x-CX,y-CY)/330,0,1))
    motes(p,46,8,P['spark'][2],x=(sx-100,sx+100),y=(sy-80,sy+80),size=(1,1.5))
    p.c*= (1-.55*band(np.clip((np.hypot((p.X-430)/420,(p.Y-180)/260)-.72),0,1),10,.9))[...,None]
    return p
if __name__=='__main__': scene().save('A_%d.png'%R,None)
