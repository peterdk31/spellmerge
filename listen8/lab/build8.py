import src8  # first, so the engine is the worktree one
import build6 as b6; from build6 import *; import src8; from src8 import one,play,TUNE
O=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen8'); O.mkdir(exist_ok=True); b6.OUT=O
R_=lambda d,v=1:st(render.sound(recipe.validate(d,{}),v))
from acoustic import recipe,render
def show(d,l=-24,c=1,g_=.5): 
    d={**d,"variants":max(c,1),"vary":{"pitch":.05,"time":.05,"seed":8}} if c>1 else d
    return np.concatenate([np.concatenate([lv(R_(d,i+1),l),gap(g_)]) for i in range(c)])
room={"room":{"kind":"open","seconds":1.4,"mix":-14}}
D=src8.D; held=lambda d,l=-25:np.concatenate([ends(lv(R_(d),l),.02,.6),gap(.6)])
wind=one({"source":"gale","pitch":380,"rate":.6,"last":1.1,"howl":.6},8,"held"); waves=one({"source":"surge","rate":.7,"last":.9,"spray":.5},8,"held")
b6.go([("WIND   three gusts",show({**one({"source":"gale","pitch":420,"last":.8,"howl":.6},1.5),**room},c=3)),("WIND   held",held(wind)),
("WATER   a pebble, a stone, something big",np.concatenate([show({**D[k],**room},l) for k,l in (("pebble",-28),("splash",-24),("big",-21))])),("WATER   held, waves",held(waves)),
("THE VOID   a breath that stops dead, three times",show({**D["void"],**room},-22,3,.3)),("THE VOID   held",held(D["voidheld"])),
("CREATURES   growl, groan, roar, a small one's yelp",np.concatenate([show({**D[k],**room},l) for k,l in (("growl",-22),("groan",-24),("roar",-19),("yelp",-26))]))],"voices_round8.mp4",-22.)
P="mf D2:0.4 A2:0.4 D3:0.4 F3:0.4 E3:0.4 C3:0.4 A2:0.8 f D3+A3:0.8 C#3+G3:0.8 D3:1.2"
b6.go([(t,ends(lv(R_(play(s,l,z,**k)),-20),.01,.5)) for t,s,l,z,k in (("TROMBONES","blown",TUNE,8,{}),("HORNS","blown",TUNE,8,{"pipe":"horn","players":4}),("BASSOON","blown",TUNE,8,{"pipe":"bassoon","players":1}),
("CLARINET","blown",TUNE,8,{"pipe":"clarinet","players":1}),("FLUTE, low","blown",TUNE.replace("3:","4:"),8,{"pipe":"flute","players":1}),("TREMBLING STRINGS","trembling","pp < D3:2 F3:2 f > E3:2 pp",7.5,{}),("PLUCKED STRINGS","pluck",P,7.5,{}))],"players_round8.mp4",-20.)
