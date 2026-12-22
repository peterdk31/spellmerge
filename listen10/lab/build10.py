import wind10 as w; import build6 as b6; from build6 import *; from acoustic import render,recipe; from src8 import one
O=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen10'); O.mkdir(exist_ok=True); b6.OUT=O
short=dict(A=lambda n,r:w.edges(n,r,w.speed(n,r,((.05,.35,.35,1.1),),.35)),B=lambda n,r:w.ground(n,r,w.speed(n,r,((.05,.35,.35,1.1),),.35)),C=lambda n,r:w.through(n,r,w.speed(n,r,((.03,.16,.3,1.35),),.3)))
room=dict(A={"kind":"open","seconds":1.6,"mix":-12},B={"kind":"open","seconds":1.2,"mix":-20},C={"kind":"open","seconds":1.2,"mix":-15})
def play(k,s,held,v=1):
    f=(w.W if held else short)[k]; render.SOURCES["gale"]=lambda layer,n,p,t,r:f(n,r)
    return st(render.sound(recipe.validate(one({"source":"gale","pitch":300},s,"held" if held else "sfx",room=room[k]),{}),v))
music=st(files("staff_graveyard")[0]); music=music[N(20):N(31)]*db(-23-meter.integrated(music[N(20):N(31)]))
NAME=dict(A="WIND A   past posts and gaps",B="WIND B   over open ground",C="WIND C   a storm's gust")
T=[]
for k in "ABC":
    x=play(k,8.,True); m=w.wind_measure(x); s=[play(k,1.7,False,v) for v in (1,2)]; print(k,m,"short",w.wind_measure(s[0]),"peak",round(float(np.abs(x).max()),2),flush=True)
    T+=[(NAME[k],ends(lv(x,-24),.15,.8)),("   ",gap(.5)),(f"WIND {k}   short, twice",np.concatenate([np.concatenate([lv(q,-21),gap(.4)]) for q in s]))]
    y=play(k,11.,True)[:len(music)]; y=np.concatenate([y,np.zeros((len(music)-len(y),2))]); T+=[(f"WIND {k}   under the music",ends(music+y*db(-29-meter.integrated(y)),.3,1.)),("   ",gap(.8))]
b6.go(T,"wind_round10.mp4",-23.)
