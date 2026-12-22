import json,math,sys
R='/home/user/spellmerge/'
def pts(f,ts,k=1): return [[t,round(f(t),k)] for t in ts]
E=math.exp
HI={"eq":[{"type":"high","hz":34}]}
def ck(rate,**k): return {"name":"wood","source":"crackle","rate":rate,**k}
def fl(gain,ps=None): return {"name":"flame","source":"flame","gain":gain,**({"env":{"points":[[t,round(math.sqrt(v),3)] for t,v in ps]}} if ps else {})}
rec={
"content/spells/elements/fire/sounds/fire_hint":{"version":2,"kind":"sfx","family":"combat","seconds":.62,"variants":4,"vary":{"pitch":.05,"time":.05,"seed":611},"layers":[ck(pts(lambda t:9+60*E(-t/.1),(0,.03,.06,.1,.15,.22,.35,.62)),snaps=[[0,.8],[.028,.5],[.07,.45]],deep=1.1),fl(-16,[(0,0),(.08,1),(.62,1)])],"master":HI,"gain":-4,"notes":"A spell catching: a campfire's crackle, dense for a moment as it takes, then thinning to a few last breaks; only a little flame. The owner chose it (2026-12-22). A hint of fire under a cast, never a cast of its own, so 4 dB under its family."},
"content/spells/elements/fire/sounds/fire_hum":{"version":2,"kind":"held","family":"held","seconds":6.,"layers":[ck(11),fl(-10)],"master":{**HI,"limit":14},"gain":-7,"notes":"A held burn: a campfire a little livelier than one left alone, breaking in runs with silence between, low laps of flame under it. The owner chose it (2026-12-22). 7 dB under its family: its breaks stand far over its level."},
"audio/sfx/broom_ignite":None,"audio/sfx/broom_burning":None}
p=.42
rec["ignite"]={"version":2,"kind":"sfx","family":"boss","seconds":2.8,"variants":3,"vary":{"pitch":.03,"time":.04,"seed":614},"layers":[ck(pts(lambda t:6+70*(t/p)**2,(0,.15,.28,.41))+pts(lambda t:8+95*E(-(t-p)/.16)+9*E(-(t-p)/.9),(.42,.5,.58,.7,.85,1.1,1.6,2.8)),snaps=[[p,1.],[.427,.9],[.442,.8],[.47,.7],[.53,.6],[.62,.5]],deep=1.7),fl(-16.5,[(0,.19),(p,.56),(.43,1),(.7,.75),(1.1,.51),(1.8,.38),(2.8,.33)])],"master":HI,"notes":"x"}
if __name__=="__main__":
    import subprocess
    for k,v in rec.items():
        if v: 
            f=k if "/" in k else None
            if f: open(R+f+"/"+f.split("/")[-1]+".sound.json","w").write(json.dumps(v,indent=1)+"\n")
    ig={**rec["ignite"],"master":{**HI,"limit":13},"gain":-5,"notes":"The Old Broom's head catching fire: a campfire's crackle quickens for a moment, then the whole head goes up in one dense run of breaks and burns down to a few. No burst of air, only a little more flame than a campfire has. The owner chose it as a fireball (2026-12-22). 5 dB under its family: its breaks stand far over its level."}
    bu={"version":2,"kind":"held","family":"held","seconds":7.,"layers":[ck(12,deep=1.6),fl(-9)],"master":{**HI,"limit":14},"gain":-6.5,"notes":"The Old Broom's head burning all through its second phase: the held burn the owner chose (2026-12-22), of bigger wood. Breaks in runs with silence between, low laps of flame under them. 6.5 dB under its family: its breaks stand far over its level."}
    for n,v in (("broom_ignite",ig),("broom_burning",bu)): open(R+f"audio/sfx/{n}/{n}.sound.json","w").write(json.dumps(v,indent=1)+"\n")
