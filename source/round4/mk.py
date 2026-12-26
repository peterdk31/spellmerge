import json,copy
fc="faster_casting"
def w(cards,turn,**k): return dict(cards=cards,wind_up=k.get('wind',.8),cooldown=k.get('cd',0.0),ring_turn=turn,pours=k.get('pours',True),**{a:b for a,b in k.items() if a in('from','to')})
up=dict(l=[-50,-48],r=[68,24],staff=0,drape=1,glow=1,shift=[-66,0],source=-6); wheel=[fc,fc,"nova","slow","reach","void","bolt"]
L=lambda t0,t1:{'from':t0,'to':t1}
P=[
 dict(name="lesson",seconds=12,after=3,pose=dict(up,opened=.15),staffs=[w(["nova","plus_three","slow","reach","bolt"],0.13,cd=1.2,pours=False),w(wheel,0.11,**L(3,12))]),
 dict(name="breath",seconds=14,after=4,pose=dict(up,opened=.6,looks=1),staffs=[w(["nova","plus_three","linger","bolt"],0.2,cd=.8,pours=False),w(wheel,-0.09,**L(1.5,14)),w(["nova","plus_two","slow","reach","void","bolt"],0.13,cd=2.0,pours=False,**L(4,14))]),
 dict(name="breathp",seconds=9,after=2,pose=dict(up,opened=.6,looks=1),staffs=[w(["nova","plus_three","linger","bolt"],0.2,cd=1.2,pours=False),w(wheel,-0.05,**L(1.5,14)),w(["nova","slow","reach","void","bolt"],0.13,cd=2.0,pours=False,**L(4,14))]),
 dict(name="breathb",seconds=14,after=4,pose=dict(up,opened=.6,looks=1),staffs=[w(["nova","plus_three","linger","bolt"],0.2,cd=1.2,pours=False),w(wheel,-0.05,**L(1.5,14)),w(["nova","slow","reach","void","bolt"],0.13,cd=2.0,pours=False,**L(4,14))]),
 dict(name="everyone",seconds=18,after=4,pose=dict(up,opened=1,looks=1),staffs=[w(wheel,0.07),w(wheel,-0.05,**L(3,18)),w(["nova","plus_two","linger","bolt"],0.17,cd=1.6,pours=False,**L(6,18)),w(["nova","slow","reach","void","bolt"],0.13,cd=2.4,pours=False,**L(9,18))]),
 dict(name="everyoneb",seconds=18,after=4,pose=dict(up,opened=1,looks=1),staffs=[w(wheel,0.04),w(["nova","plus_three","linger","bolt"],0.17,cd=1.6,pours=False,**L(3,18)),w(["nova","plus_three","slow","reach","void","bolt"],0.13,cd=2.6,pours=False,**L(6,18)),w(["nova","plus_two","linger","reach","void","bolt"],0.11,cd=2.8,pours=False,**L(9,18))]),
 dict(name="strike",seconds=5,after=.5,at=[545,296],me=[380,262],dir=3.0,pose=dict(r=[6,26],l=[-20,31],gl=1,staff=-1.76,lean=-24,opened=.1,glow=.9,ghosts=4),staffs=[w(["bigger","reach","katana"],0,cd=.7,wind=.5,pours=False),w(["nova","plus_three","slow","reach","bolt"],.13,cd=.9,wind=.4,pours=False)]),
 dict(name="end1",seconds=1,after=.3,at=[520,322],me=[395,262],pose=dict(looks=1,opened=.35,glow=.15,end=1),staffs=[w(['bolt'],0,wind=5,cd=9,**L(9,9))]),
 dict(name="end2",seconds=1,after=.3,at=[520,322],me=[395,262],pose=dict(looks=1,opened=1,l=[-52,-52],r=[50,-50],lies=[74,2],staff=.75,lean=-6,glow=0,end=2),staffs=[w(['bolt'],0,wind=5,cd=9,**L(9,9))]),
 dict(name="end3",seconds=1,after=.3,at=[520,322],me=[395,262],pose=dict(looks=1,opened=1,l=[-58,-66],r=[58,-66],lies=[92,40],staff=1.35,glow=0,parting=.42,end=3),staffs=[w(['bolt'],0,wind=5,cd=9,**L(9,9))]),
 dict(name="end4",seconds=1,after=.3,at=[520,322],me=[395,262],pose=dict(looks=1,opened=1,l=[0,0],r=[0,0],lies=[92,92],staff=1.5,glow=0,drape=0,parting=.60,end=4),staffs=[w(['bolt'],0,wind=5,cd=9,**L(9,9))]),
 dict(name="end5",seconds=1,after=.3,at=[520,322],me=[395,262],pose=dict(heap=1,lies=[44,118],staff=1.5,glow=.25,face='open',end=5),staffs=[w(['bolt'],0,wind=5,cd=9,**L(9,9))]),
 dict(name="hand",hunts=True,aimed=True,seconds=16,after=2,pose=dict(l=[-66,14],r=[36,-46],lean=-20),staffs=[w(["bigger","katana"],0,cd=.7,wind=.5,pours=False),w(["bigger","heavy","hammer"],0,cd=2.6,wind=.8,pours=False),w(["nova","plus_three","slow","reach","bolt"],.13,cd=1.3,pours=False)]),
 dict(name="weave2",hunts=True,aimed=True,seconds=16,after=2,pose=dict(l=[-60,4],r=[34,-40],opened=.6,looks=1),staffs=[w(["bigger","katana"],0,cd=.7,wind=.5,pours=False),w(["reach","javelin"],0,cd=1.7,wind=.7,pours=False),w(["nova","plus_three","linger","bolt"],.2,cd=.9,pours=False),w(["penta","rune"],0,cd=3,pours=False)]),
 dict(name="weave3",hunts=True,aimed=True,seconds=16,after=2,pose=dict(up,opened=1,looks=1),staffs=[w(["bigger","scythe"],0,cd=1.0,wind=.5,pours=False),w(wheel,.09),w(["nova","plus_three","linger","bolt"],.2,cd=1.0,pours=False),w(["faster","plus_two","void","bolt"],0,cd=.5,wind=.6,pours=False)]),
 dict(name='still',at=[575,330],me=[505,268],seconds=1,after=.5,pose=dict(glow=.5),staffs=[w(['bolt'],0,wind=5,cd=9,**L(9,9))]),
]
import sys
out=[]
for p in P:
    if len(sys.argv)>1 and p['name'] not in sys.argv[2:]: continue
    for i in range(int(sys.argv[1])):
        q=copy.deepcopy(p); q['dir']=q.get('dir',2.85)+i*1.45; q.setdefault('aimed',False)
        if i: q['name']+=str(i)
        out.append(q)
json.dump(out,open('/root/.local/share/godot/app_userdata/Spellmerge/patterns.json','w'))
