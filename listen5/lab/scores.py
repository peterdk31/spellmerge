import json,re,sys
R="/home/user/spellmerge/"
sys.path.insert(0,R+"tools")
o=" | ".join
def up(line,k): return re.sub(r"([A-G][#b]?)(-?\d)",lambda m:m.group(1)+str(int(m.group(2))+k),line)
def bars(line): return line.split(" | ")
def save(t,d): open(R+f"audio/music/{t}/{t}.score.json","w").write(json.dumps(d,indent=1,ensure_ascii=False)+"\n")
S=lambda pl,**k:{"source":"strings","players":pl,**k}
# ---- hub
hub={"version":2,"tempo":64,"beats":4,"breath":0.05,"phrase":4,"key":"D minor","instruments":{
 "piano":{"patch":"piano_felt","gain":0,"send":1},"left":{"patch":"piano_felt","gain":-5.5},
 "bed":{"source":"crowd","gain":-8.5,"send":2},"bass":{"source":"crowd","gain":-8,"send":-4},
 "under":S(6,width=.45,pan=.25,loose=.018,vibrato=17,gain=-7,send=2),
 "cello":{"source":"cello","pan":.1,"gain":0,"send":-2},
 "voices":{"source":"choir","players":6,"gain":-2.5,"send":3},
 "harp":{"patch":"harp_low","gain":-11,"send":2},"timpani":{"patch":"timpani","gain":-7,"send":2},
 "drum":{"source":"hide","pitch":46,"big":1.7,"players":1,"gain":-9,"send":3}},
"sections":{
 "alone":{"bars":8,"notes":"The piano has the tune, by itself; the cello answers from the fifth bar, far strings only just there.","parts":{
  "piano":"mp < D4:1.5 E4:0.5 F4:1 A4:1 | > G4:3 F4:0.5 G4:0.5 mp | < F4:1.5 G4:0.5 A4:1 C5:1 | mf Bb4:1 A4:3 | f D5:2 > C5:1 Bb4:1 | mf A4:2 > F4:2 | mp G4:1.5 F4:0.5 E4:1 C#4:1 | p D4:4",
  "left":"p D2:1 A2:1 D3:1 F3:1 | C2:1 G2:1 E3:1 G3:1 | F2:1 C3:1 F3:1 A3:1 | Bb1:1 F2:1 D3:1 F3:1 | mp G1:1 D2:1 Bb2:1 D3:1 | D2:1 A2:1 F3:1 A2:1 | A1:1 E2:1 A2:1 G2:1 | p D2:1 A2:1 F3:2",
  "cello":"r:16 | p < Bb2:2 D3:2 | > F3:4 | < E3:3 G3:1 | > F3:4 mp",
  "bed":"r:12 | ppp < D3+F3+Bb3:4 | D3+G3+Bb3:4 | D3+F3+A3:4 | E3+G3+C#4:4 | D3+F3+A3:4 pp","bass":"r:12 | ppp < Bb1:4 | G1:4 | D2:4 | A1:4 | D2:4 pp"}},
 "bloom":{"bars":8,"notes":"F major for a while: the cello sings, the piano and harp under it, then strings, voices and a far drum, up to the fullest bar.","parts":{
  "piano":"mp r:4 | r:2 G4:1 E4:1 | r:4 | r:2 F4:1 D4:1 | r:4 | mf r:2 G4:1 C5:1 | < D5:1 Bb4:1 F4:1 D4:1 | E4:1 A4:1 C#5:1 E5:1 f",
  "left":"mp F2:1 C3:1 A3:1 C3:1 | E2:1 C3:1 G3:1 C3:1 | D2:1 A2:1 F3:1 A2:1 | Bb1:1 F2:1 D3:1 F3:1 | < G1:1 D2:1 Bb2:1 D3:1 | C2:1 G2:1 E3:1 G3:1 | Bb1:1 F2:1 D3:1 F3:1 | A1:1 E2:1 C#3:1 E3:1 f",
  "cello":"mp < F3:1.5 G3:0.5 A3:1 C4:1 | mf > C4:1 G3:3 | mp < A3:1.5 Bb3:0.5 C4:1 D4:1 | mf F4:1 > D4:3 | mp < Bb3:1.5 C4:0.5 D4:1 F4:1 | f E4:3 D4:1 | mf < D4:1.5 C4:0.5 Bb3:1 D4:1 | C#4:2 E4:2 ff",
  "under":"r:16 | mp < G2:4 | C3:4 | Bb2:4 | A2:4 f",
  "voices":["r:16 | p < G2:4 | C3:4 | Bb2:4 | A2:4 f","r:16 | p < Bb3:4 | G3:4 | F3:4 | E3:4 f","r:16 | p < D4:4 | C4:4 | Bb3:2 D4:2 | C#4:4 f","r:16 | p < F4:4 | E4:2 G4:2 | F4:4 | E4:2 A4:2 f"],
  "bed":"p < F3+A3+C4:4 | E3+G3+C4:4 | D3+F3+A3:4 | D3+F3+Bb3:4 | D3+G3+Bb3:4 | E3+G3+C4:4 | F3+Bb3+D4:4 | E3+A3+C#4:4 ff","bass":"p < F2:4 | E2:4 | D2:4 | Bb1:4 | G1:4 | C2:4 | Bb1:4 | A1:4 ff",
  "harp":"p F2:0.5 C3:0.5 F3:0.5 A3:2.5 | E2:0.5 C3:0.5 G3:3 | D2:0.5 A2:0.5 F3:3 | Bb1:0.5 F2:0.5 D3:3 | mp G1:0.5 D2:0.5 Bb2:0.5 D3:2.5 | C2:0.5 G2:0.5 E3:3 | Bb1:0.5 F2:0.5 D3:0.5 F3:2.5 | A1:0.5 E2:0.5 C#3:0.5 E3:2.5",
  "timpani":"r:28 | pp < A2:4t f","drum":"r:16 | p < x:4 | x:4 | x:4 | x:2 x:1 x:1 f"}},
 "full":{"bars":5,"tempo":65,"notes":"The tune again, by everyone.","parts":{
  "piano":"f D4+D5:1.5 E4+E5:0.5 F4+F5:1 A4+A5:1 | > G4+G5:3 F4+F5:0.5 G4+G5:0.5 mf | < F4+F5:1.5 G4+G5:0.5 A4+A5:1 C5:1 f | Bb4:1 A4:3 | D5:2 > C5:1 Bb4:1 mp",
  "left":"f D2+D3:1 A3:1 D4:1 A3:1 | C2+C3:1 G3:1 C4:1 G3:1 | F2+F3:1 C4:1 F4:1 C4:1 | Bb1+Bb2:1 F3:1 Bb3:1 F3:1 | G1+G2:1 D3:1 Bb3:1 D3:1",
  "cello":"ff D3:1.5a E3:0.5 F3:1 A3:1 | > G3:3 F3:0.5 G3:0.5 f | < F3:1.5 G3:0.5 A3:1 C4:1 ff | Bb3:1 A3:3 | f D4:2 > C4:1 Bb3:1 mp",
  "under":"f D3:4a | C3:4 | F3:4 | D3:4 | > G2:4 mf",
  "voices":["f D3:4 | C3:4 | F3:4 | D3:2 Bb2:2 | > G2:4 mf","f A3:4 | G3:4 | A3:4 | F3:4 | > G3:4 mf","f F4:4 | E4:4 | C4:4 | D4:4 | > D4:4 mf","f D4:1.5 E4:0.5 F4:1 A4:1 | G4:3 F4:0.5 G4:0.5 | < F4:1.5 G4:0.5 A4:1 C5:1 ff | Bb4:1 A4:3 | D5:2 > C5:1 Bb4:1 mf"],
  "bed":"ff D3+F3+A3+D4:4 | E3+G3+C4:4 | F3+A3+C4+F4:4 | F3+Bb3+D4:4 | > G3+Bb3+D4:4 f","bass":"ff D2:4 | C2:4 | F2:4 | Bb1:4 | > G1:4 f",
  "timpani":"mf D2:4 | r:4 | F2:4 | Bb2:4 | G2:4","drum":"f x:4a | x:4 | x:4a | x:4 | > x:4 mp"}},
 "down":{"bars":3,"tempo":57,"notes":"It lets go, back to the piano it began with.","parts":{
  "piano":"mp A4:2 F4:2 | p G4:1.5 F4:0.5 E4:1 C#4:1 | > D4:4 pp","left":"mp > D2:1 A2:1 F3:1 A2:1 | A1:1 E2:1 A2:1 G2:1 | D2:4 pp",
  "cello":"mp A3:2 > F3:2 | p A2:4 | > D3:4 pp","under":"mp > A2:4 p | r:8",
  "voices":["mp > D3:4 pp | r:8","mp > A3:4 pp | r:8","mp > F4:4 pp | r:8","mp > A4:2 F4:2 pp | r:8"],
  "bed":"mf > D3+F3+A3:4 | E3+G3+C#4:4 | D3+F3+A3:4 ppp","bass":"mf > D2:4 | A1:4 | D2:4 ppp","drum":"p x:4 | r:8"}}},
"form":["alone","bloom","full","down"],
"layers":[{"id":"hub_island","instruments":["piano","left","bed","bass","under","cello","voices","harp","timpani","drum"]}],
"room":{"kind":"hall","seconds":3.0,"mix":-7.5},"ride":[[0,5],[7,4.5],[12,1.5],[16,-1],[20.5,-0.5],[23,4]],
"master":{"eq":[{"type":"high","hz":32},{"type":"peak","hz":240,"gain":-1.5,"q":.8}],"glue":{"threshold":4,"ratio":1.5,"attack":.03,"release":.3}},"gain":-2,
"notes":"The hub, the island between runs: a slow, dark, somewhat sad piece in D minor, 24 bars round at about 64 beats a minute, breathing at every fourth. A solo piano has the tune; a cello answers it, sings in F major over harp and far strings, and the whole orchestra and a choir take the tune up once before it lets go. `ride` keeps the quiet end near enough to the loud one to be heard while a player reads. 2 dB under the music's level."}
save("hub_island",hub)
# ---- Old Broom
N="C C# D Eb E F F# G Ab A Bb B".split()
from acoustic import lines; import math
midi=lambda n:round(69+12*math.log2(lines.hz(n)/440)); name=lambda m:N[m%12]+str(m//12-1)
mj={"Bb1":4,"F2":4,"D2":4,"Eb2":4}
def F(r): return " ".join(name(midi(r)+s)+b for s,b in zip((0,-5 if r in("G2","F2") else 7,0,mj.get(r,3),2 if r!="D2" else 1,0),(":0.5a",":0.5s",":0.5s",":0.5a",":0.5s",":0.5s")))
W1="G3:2 A3:1 | Bb3:2 G3:1 | D4:2 C4:1 | Bb3:3 | A3:2 Bb3:1 | C4:2 A3:1 | F#3:2 G3:1 | D3:3"
W2="G3:2 A3:1 | Bb3:2 G3:1 | D4:2 Eb4:1 | D4:3 | C4:1 Bb3:1 A3:1 | Bb3:1 A3:1 F#3:1 | G3:3 | G3:3"
WB="Eb4:2 D4:1 | C4:3 | D4:2 C4:1 | Bb3:3 | C4:2 Bb3:1 | A3:1 Bb3:1 C4:1 | D4:3 | D4:3"
T=o(bars(W2)[4:])
HI={"G2":"G3 Bb3 D4","Bb1":"F3 Bb3 D4","F2":"F3 A3 C4","D2":"F#3 A3 D4","C2":"G3 C4 Eb4","Eb2":"G3 Bb3 Eb4"}
RT={"stamp":"G2 G2","tune":"G2 G2 Bb1 G2 F2 F2 D2 D2","answer":"G2 G2 Bb1 G2 C2 D2 G2 G2","climb":"Eb2 C2 Bb1 G2 C2 F2 D2 D2","close":"C2 D2 G2 G2","hush":"Eb2 C2 Bb1 G2 C2 C2 D2 D2","gather":"D2 D2 D2 D2"}; RT["storm"]=RT["answer"]
riff=lambda s:o(F(x) for x in RT[s].split()); ch=lambda s:o(HI[x].replace(" ","+")+":3" for x in RT[s].split())
S1="x:1a x:1 x:0.5 x:0.5"; S2="x:1.5a x:0.5 x:1a"; G1="x:0.5a x:0.25 x:0.25 x:0.5 x:0.5a x:0.5 x:0.25 x:0.25"
BR="Eb3+G3:3 | C3+Eb3:3 | Bb2+D3:3 | G2+D3:3 | < C3+G3:3 | F3+A3:3 | D3+A3:3 | D3+F#3:3 ff"
CL=lambda:["ff G3:3 | F#3:3 | G3:3 | G3:3"][0]
def run(s,quiet=False):
    out=[]
    for x in RT[s].split():
        a,b,c=[midi(q)+12 for q in HI[x].split()]; seq=[a,b,c,a+12,c,b]*2
        out.append(" ".join(name(p)+":0.25"+("a" if i%6==0 else "s") for i,p in enumerate(seq)))
    return o(out)
def stab(s): return o("+".join(up(q,-1) for q in HI[x].split()[:2])+":1m r:0.5 "+"+".join(up(q,-1) for q in HI[x].split()[:2])+":0.5s r:1" for x in RT[s].split())
TM="x:0.25a x:0.25 x:0.5 x:0.5a x:0.25 x:0.25 x:0.5a x:0.5"
LOWS={"stamp":"f","tune":"mf","answer":"f","climb":"f","close":"ff","storm":"ff"}
sec={}
def add(name_,bars_,notes,**p): sec[name_]={"bars":bars_,"notes":notes,"parts":p}
def both(s): return {"low":f"{LOWS[s]} {riff(s)}","deep":f"f {riff(s)}"}
add("stamp",2,"The stamp by itself: low strings, two great drums.",**both("stamp"),big="ff x:1a x:2 | x:1a x:1 x:1",fire_runs="mf "+run("stamp"),fire_toms="f "+o([TM]*2),fire_brass="f "+stab("stamp"),fire_cymbal="r:3 | mp < x:3 f")
add("tune",8,"The tune, low, in cellos and trombones.",**both("tune"),big="f "+o([S2]*8),tune="mf "+W1,brass="mf "+W1,fire_runs="mf "+run("tune"),fire_toms="f "+o([TM]*8),fire_men="f "+stab("tune"),fire_brass="r:21 | mf < D3+A3:3 ff")
add("answer",8,"It comes back harder, horns with it, drums galloping, far strings over it.",**both("answer"),big="f "+o([S2,S1]*4),gallop="mf "+o([G1]*8),tune="f "+W2,brass="f "+W2,horns="f "+W2,far="mf "+ch("answer"),fire_runs="f "+run("answer"),fire_toms="f "+o([TM]*8),fire_men="ff "+stab("answer"),fire_brass="f "+stab("answer"),fire_cymbal="r:21 | mp < x:3 f")
add("climb",8,"The voices and horns climb over held brass; the drums open out, then drive to the close.",**both("climb"),big="f "+o(["x:3a"]*4+[S1]*2)+" | < [x:0.5]x6 | [x:0.5a]x6 ff",gallop="r:12 | mf < "+o([G1]*4)+" ff",brass="mf "+BR,horns="f "+WB,far="f "+ch("climb"),
 voices=["f "+up(WB,-1),"f G3:3 | G3:3 | F3:3 | G3:3 | G3:3 | F3:3 | F#3:3 | A3:3","f "+WB],fire_runs="f "+run("climb"),fire_toms="f "+o([TM]*8),fire_men="r:12 | f "+o(bars(stab("climb"))[4:]),fire_cymbal="r:18 | p < x:6 ff")
add("close",4,"Everyone on the tune's fall.",**both("close"),big="f "+o([S2,S1]*2),gallop="ff "+o([G1]*4),tune="ff "+T,brass="ff "+T,horns="ff "+T,far="ff "+ch("close"),voices=["ff "+up(T,-1),CL(),"ff "+T],fire_runs="ff "+run("close"),fire_toms="ff "+o([TM]*4),fire_brass="ff "+stab("close"))
add("hush",8,"The dance drops away: one cello has the climb, over far strings and a drum like a heartbeat; choir from its middle.",cello="mf < "+WB.replace(" | C4:2 Bb3:1"," f | C4:2 Bb3:1",1),far="mp "+ch("hush"),deep="mp "+o(x+":3" for x in RT["hush"].split()),
 big="mp "+o(["x:1 x:2"]*8),voices=["r:12 | p < C3:3 | C3:3 | D3:3 | D3:3 mf","r:12 | p < G3:3 | A3:3 | A3:3 | F#3:3 mf","r:12 | p < C4:3 | C4:3 | D4:3 | D4:3 mf"],fire_runs="mp "+run("hush"),fire_toms="p < "+o([TM]*8)+" f",fire_brass="r:12 | p < C3+G3:3 | C3+G3:3 | D3+A3:3 | D3+F#3:3 f")
add("gather",4,"It gathers itself on the fifth.",low="mp < "+riff("gather")+" ff",deep="mp < "+riff("gather")+" ff",big="mf < "+o(["x:1.5a x:1.5","x:1.5a x:1.5",S1])+" | [x:0.5a]x6 ff",gallop="p < "+o([G1]*4)+" ff",horns="p < D3+A3:6 | D3+C4:6 ff",brass="r:6 | p < D3+F#3:6 ff",timpani="pp < [D2:3t]x4 ff",fire_runs="mf < "+run("gather")+" ff",fire_toms="mf < "+o([TM]*4)+" ff",fire_men="r:6 | f "+o(bars(stab("gather"))[2:]),fire_cymbal="p < x:12 ff")
add("storm",8,"The answer at its full weight, the choir on it.",**both("storm"),big="ff "+o([S2,S1]*4),gallop="f "+o([G1]*8),tune="ff "+W2,brass="ff "+W2,horns="ff "+W2,far="ff "+ch("storm"),voices=["ff "+up(W2,-1),"ff G3:3 | G3:3 | F3:3 | G3:3 | G3:3 | F#3:3 | G3:3 | G3:3","ff "+W2],timpani="f "+o(x+":3" for x in RT["storm"].replace("C2","C2").split()),fire_runs="ff "+run("storm"),fire_toms="ff "+o([TM]*8),fire_brass="ff "+stab("storm"),fire_cymbal="f x:3 | r:21")
boss={"version":2,"tempo":138,"beats":3,"breath":0.0,"phrase":8,"key":"G minor","instruments":{
 "low":S(7,width=.4,pan=.25,vibrato=5,loose=.007,gain=0,send=-5),"deep":S(4,body="bass",width=.2,pan=.35,vibrato=3,loose=.009,gain=-5,send=-8),
 "big":{"source":"hide","pitch":47,"big":1.4,"players":2,"width":.25,"gain":2.5,"send":-2},"gallop":{"source":"hide","pitch":92,"big":.7,"players":4,"width":.6,"gain":-5,"send":-5},
 "tune":S(7,width=.4,pan=-.3,vibrato=14,loose=.012,gain=0,send=-1),"brass":{"patch":"low_brass","gain":1.5,"send":0},"horns":{"patch":"horns","gain":0,"send":3},
 "voices":{"source":"choir","players":6,"vowels":"ah","gain":-1.5,"send":3},"far":{"source":"crowd","gain":-9},"cello":{"source":"cello","pan":-.1,"gain":-1,"send":0},"timpani":{"patch":"timpani","gain":-5},
 "fire_runs":S(5,body="viola",width=.7,vibrato=4,loose=.006,gain=-2,send=-2),"fire_toms":{"source":"hide","pitch":128,"big":.45,"players":3,"width":.8,"gain":-3,"send":-3},
 "fire_men":{"source":"choir","players":7,"vowels":"ah","width":.8,"gain":0,"send":2},"fire_brass":{"patch":"low_brass","gain":0,"send":1},"fire_cymbal":{"patch":"cymbal_swell","gain":-9,"send":2}},
"sections":sec,"form":["stamp","tune","answer","climb","close","hush","gather","storm","climb","close"],
"layers":[{"id":"boss_broom","instruments":["low","deep","big","gallop","tune","brass","horns","voices","far","cello","timpani"],"notes":"Phase 1: the stamping dance."},
 {"id":"boss_broom_fire","instruments":["fire_runs","fire_toms","fire_men","fire_brass","fire_cymbal"],"gain":-2,"notes":"Phase 2, the broom's head on fire: racing violas, higher drums, men and trombones striking between the stamps. Over the first layer, in step with it."}],
"room":{"kind":"hall","seconds":2.0,"mix":-9},"master":{"eq":[{"type":"high","hz":32},{"type":"peak","hz":230,"gain":-2,"q":.7}],"glue":{"threshold":2,"ratio":2.2,"attack":.03,"release":.3},"drive":2},
"notes":"The Old Broom's music, two stacked layers: a heavy stamping dance in three, G minor at 138 beats a minute, 62 bars round. The low strings pull two against the bar's three; the tune climbs G A Bb and falls back to D, low in cellos and trombones, answered by horns, lifted by a choir, left once to a single cello before the storm."}
save("boss_broom",boss)
