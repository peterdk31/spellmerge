import sys,json,copy; sys.path.insert(0,'/home/user/spellmerge/tools')
from scores_lib import *
import sound,numpy as np,pathlib,time
from acoustic import score,render,meter,dsp,analyse
P=sound.load_patches()
def play(name_,d):
    t0=time.time(); s=score.validate(d,P); L=render.music(s)
    for k,x in L.items(): np.save(f"m6_{k}.npy",x.astype(np.float32)); m=analyse.measure(x); analyse.picture(x,pathlib.Path(f"m6_{k}.png"),1000,220); print(name_,k,f"{time.time()-t0:.0f}s len {len(x)/44100:.1f} lufs {m['lufs']:.1f} centroid {m['centroid']:.0f} finite {np.isfinite(x).all()} levels/5s",[round(20*math.log10(np.sqrt(np.mean(p**2))+1e-9)) for p in np.array_split(x,max(1,int(len(x)/220500)))],flush=True)
# A: the hearth. One felt piano in F, long rests, a cello that comes once.
CH="F F D Bb A G Bb C D A Bb A G C F".split()
LH={"F":"F2:1 C3:1 A3:2","D":"D2:1 A2:1 F3:2","Bb":"Bb1:1 F2:1 D3:2","A":"A1:1 F2:1 C3:2","G":"G1:1 D2:1 Bb2:2","C":"C2:1 G2:1 F3:1 E3:1"}
A={"version":2,"tempo":59,"beats":4,"breath":.06,"phrase":4,"key":"F major","instruments":{
 "piano":{"patch":"piano_felt","gain":0,"send":0},"left":{"patch":"piano_felt","gain":-6},"drone":{"source":"crowd","gain":-15,"send":0},"cello":{"source":"cello","pan":.15,"gain":-5,"send":0}},
 "sections":{"hearth":{"bars":15,"parts":{
  "piano":"p r:2 C4:1 A4:1 | > G4:3 r:1 pp | p r:1 D4:0.5 E4:0.5 F4:1 A4:1 | > D4:4 pp | p r:2 C4:1 F4:1 | < G4:1.5 A4:0.5 Bb4:2 mp | > A4:3 F4:1 p | G4:4 | p r:1 D4:0.5 E4:0.5 F4:1 A4:1 | < G4:3 E4:1 | mp > F4:1 D4:1 C4:2 pp | r:4 | p Bb3:1 D4:1 F4:1 A4:1 | > G4:2 F4:1 E4:1 pp | F4:4",
  "left":"p "+o(LH[c] for c in CH[:-1])+" | > F2:1 C3:3 pp",
  "drone":"ppp "+o(["F2+C3:4"]*15),
  "cello":"r:40 | pp < D3:3 F3:1 | p E3:2 C3:2 | > Bb2:4 | C3:4 ppp | r:4"}}},
 "form":["hearth"],"layers":[{"id":"hub_a","instruments":["piano","left","drone","cello"]}],"room":{"kind":"chamber","seconds":1.6,"mix":-9},"master":{"eq":[{"type":"high","hz":32}]},"notes":"idea A"}
# B: the lantern walk. A harp turning over in six, D dorian, plucked notes high now and then, a cello twice.
H={"d":"D2:1 A2:1 D3:1 F3:1 E3:1 A2:1","g":"D2:1 G2:1 B2:1 D3:1 B2:1 G2:1","c":"C2:1 G2:1 C3:1 E3:1 D3:1 G2:1","f":"F2:1 C3:1 F3:1 A3:1 G3:1 C3:1","a":"A1:1 E2:1 A2:1 C3:1 B2:1 E2:1"}
B={"version":2,"tempo":120,"beats":6,"breath":.04,"phrase":4,"key":"D dorian","instruments":{
 "harp":{"patch":"harp_low","gain":0,"send":-2},"high":{"patch":"harp_low","pan":-.35,"gain":1,"send":2},"drone":{"source":"crowd","gain":-13,"send":-2},"cello":{"source":"cello","pan":.2,"gain":-1,"send":0},"heart":{"source":"hide","pitch":44,"big":1.6,"players":1,"gain":-15,"send":0}},
 "sections":{"walk":{"bars":20,"parts":{
  "harp":"p "+o(H[c] for c in "ddgdddcdfcgdfcadgdcd"),
  "high":"r:12 | p r:2 A4:1 G4:3 | F4:2 E4:4 | r:12 | r:2 E4:1 G4:3 | D4:6 | r:24 | p r:2 C5:1 A4:3 | G4:2 E4:4 | r:2 C4:1 E4:3 | D4:6 | r:12 | r:2 E4:1 D4:3 | r:6",
  "drone":"ppp "+o(["D2+A2:6"]*20),
  "cello":"r:48 | pp < A3:4 G3:2 | p E3:5 D3:1 | > B2:3 D3:3 | A2:6 ppp | r:24 | pp < G3:4 B3:2 | p > A3:6 | G3:3 E3:3 | D3:6 ppp",
  "heart":"pp "+o(["x:6","r:6"]*10)}}},
 "form":["walk"],"layers":[{"id":"hub_b","instruments":["harp","high","drone","cello","heart"]}],"room":{"kind":"hall","seconds":1.9,"mix":-9},"master":{"eq":[{"type":"high","hz":32}]},"notes":"idea B"}
# the Old Broom, burning
fm=["stamp","tune","answer","climb","close"]; b=copy.deepcopy(boss)
for k in [k for k in b["instruments"] if k.startswith("fire_")]: b["instruments"].pop(k)
b["instruments"].pop("cello"); b["instruments"].pop("timpani")
b["sections"]={q:{**b["sections"][q],"parts":{k:v for k,v in b["sections"][q]["parts"].items() if not k.startswith("fire_")}} for q in fm}; b["form"]=fm
rt=lambda s:RT[s].split()
def drive(s,k=0):
    out=[]
    for x in rt(s):
        r0=midi(x)+k; f=12 if midi(x)+k<36 else 0; r0+=f
        out.append(" ".join(name(r0+i)+":0.25"+("a" if j%3==0 else "s") for j,i in enumerate((0,0,0,12,0,0,7,0,0,12,0,0))))
    return o(out)
def grind(s):
    out=[]
    for x in rt(s):
        m=x in mj; q=(0,0,2 if m else 1,0,4 if m else 3,0); out.append(" ".join(name(midi(x)+12*(midi(x)<38)+i)+":0.25"+("a" if j%3==0 else "s") for j,i in enumerate(q*2)))
    return o(out)
HV="x:0.5a x:0.5 x:0.5a x:0.5 x:0.5a x:0.25a x:0.25a"; X3="x:0.75a x:0.75a x:0.5a x:0.5a x:0.5a"; TT=" ".join("x:0.25"+("a" if i%3==0 else "") for i in range(12)); T2=" ".join("x:0.25"+("a" if i in(0,3,6,8,10) else "") for i in range(12))
CT={"answer":"f D3:2 C3:1 | Bb2:3 | F3:2 D3:1 | Bb2:2 D3:1 | Eb3:2 C3:1 | D3:1 C3:1 A2:1 | < Bb2:1 C3:1 D3:1 | G2:3a ff","climb":"f G2:1 Bb2:1 Eb3:1 | G3:2 Eb3:1 | F3:2 D3:1 | Bb2:2 D3:1 | < Eb3:1 F3:1 G3:1 | A3:2 F3:1 | F#3:2 A3:1 | A3:1a F#3:1a D3:1a ff","close":"ff Eb3:1 F3:1 G3:1 | A3:1 F#3:1 D3:1 | Bb2:1a D3:1a G3:1a | G2:1a D3:1a G2:1a"}
W={"answer":W2,"climb":WB,"close":T}; HT={"answer":8,"climb":8,"close":4}
low=lambda s:o("+".join((up(q,-1)) for q in HI[x].split())+":0.5m r:1 "+"+".join(up(q,-1) for q in HI[x].split())+":0.5m r:1" for x in rt(s))
for s in fm[2:]:
    n=HT[s]; b["sections"][s]["parts"].update(
     a_drive="f "+drive(s),a_sub="f "+o(f"{x}:0.5a r:0.25 {x}:0.25 {x}:0.5a {x}:0.5a {x}:0.5a {x}:0.5" for x in rt(s)),a_drum="ff "+o([HV]*n),a_toms="f "+o([TT]*n),a_brass=CT[s],a_horns=CT[s].replace(CT[s],up(CT[s],0)),a_men="ff "+low(s),a_timp="f "+o((x if 38<=midi(x)<=46 else {"C2":"C3","Eb2":"Eb2"}.get(x,x))+":1.5a "+x+":1.5a" for x in rt(s)),
     b_grind="ff "+grind(s),b_sub="ff "+o(f"{x}:0.75a {x}:0.75a {x}:0.5a {x}:0.5a {x}:0.5a" for x in rt(s)),b_drum="ff "+o([X3]*n),b_toms="ff "+o([T2]*n),b_tune="ff "+up(W[s],-1),b_horns="ff "+W[s],b_runs="ff "+run(s),b_men=["ff "+up(W[s],-1),"ff "+o(HI[x].split()[1]+":3a" for x in rt(s)),"ff "+W[s]],b_timp="ff "+o(x+":0.75a "+x+":0.75a "+x+":1.5t" for x in rt(s)))
b["sections"]["tune"]["parts"].update(a_swell="r:18 | p < x:6 ff",b_swell="r:18 | p < x:6 ff")
I=b["instruments"]
I.update({"a_drive":S(8,width=.7,vibrato=3,loose=.005,gain=2,send=-5),"a_sub":S(5,body="bass",width=.2,vibrato=3,loose=.007,gain=0,send=-8),"a_drum":{"source":"hide","pitch":45,"big":1.1,"players":4,"width":.4,"gain":4,"send":-3},"a_toms":{"source":"hide","pitch":104,"big":.5,"players":4,"width":.9,"gain":-1,"send":-4},
 "a_brass":{"patch":"low_brass","gain":3.5,"send":0},"a_horns":{"patch":"horns","gain":1,"send":2},"a_men":{"source":"choir","players":7,"vowels":"ah","width":.8,"gain":0,"send":2},"a_timp":{"patch":"timpani","gain":-2},"a_swell":{"patch":"cymbal_swell","gain":-10,"send":2},
 "b_grind":S(9,width=.7,vibrato=3,loose=.005,gain=2.5,send=-5),"b_sub":S(6,body="bass",width=.2,vibrato=3,loose=.007,gain=1,send=-8),"b_drum":{"source":"hide","pitch":43,"big":1.2,"players":5,"width":.4,"gain":5,"send":-2},"b_toms":{"source":"hide","pitch":98,"big":.5,"players":5,"width":.9,"gain":0,"send":-4},
 "b_tune":{"patch":"low_brass","gain":4,"send":0},"b_horns":{"patch":"horns","gain":2.5,"send":2},"b_runs":S(6,body="viola",width=.8,vibrato=4,loose=.005,gain=-3,send=-2),"b_men":{"source":"choir","players":7,"vowels":"ah","width":.8,"gain":1,"send":2},"b_timp":{"patch":"timpani","gain":-1},"b_swell":{"patch":"cymbal_swell","gain":-9,"send":2}})
b["layers"]=[b["layers"][0] | {"id":"broom_base","instruments":[k for k in I if k[:2] not in("a_","b_")]},{"id":"broom_a","instruments":[k for k in I if k.startswith("a_")]},{"id":"broom_b","instruments":[k for k in I if k.startswith("b_")]}]
for w in sys.argv[1:]: play(w,{"a":A,"b":B,"boss":b}[w])
