import re,sys
from music6 import *
def oo(l): return o(l)
G=json.load(open(R+"audio/music/staff_graveyard/staff_graveyard.score.json"))
def left(ch): return "p "+oo(LH[c] for c in ch.split())
dr=lambda n:"ppp "+oo(["F2+C3:4"]*n)
hub=copy.deepcopy(A); hub["layers"]=[{"id":"hub_island","instruments":["piano","left","drone","cello"]}]
hub["sections"]={
 "hearth":{"notes":"The piano has the tune, with long rests; the cello comes once, near the end.",**A["sections"]["hearth"]},
 "window":{"bars":8,"notes":"Lower and barer, in D minor: the tune's first rising notes, turned over.","parts":{
  "piano":"p r:1 A3:1 D4:2 | > F4:3 D4:1 pp | p r:1 C4:1 F4:1 G4:1 | > E4:4 pp | p r:1 D4:0.5 E4:0.5 F4:1 D4:1 | > Bb3:3 r:1 pp | r:1 p Bb3:1 D4:2 | > C4:2 Bb3:2 pp",
  "left":left("D Bb F C D Bb G C"),"drone":dr(8)}},
 "again":{"bars":12,"notes":"The cello begins the tune, the piano answers and takes it home.","parts":{
  "cello":"pp < r:2 C3:1 A3:1 p | > G3:3 r:1 pp | < r:1 D3:0.5 E3:0.5 F3:1 A3:1 p | > D3:4 ppp | r:32",
  "piano":"r:4 | pp r:2 C5:1 A4:1 | > G4:4 ppp | p r:2 F4:1 D4:1 | r:2 C4:1 F4:1 | < G4:1.5 A4:0.5 Bb4:2 mp | > D4:3 F4:1 p | > E4:4 pp | p r:1 D4:0.5 E4:0.5 F4:1 A4:1 | > F4:3 D4:1 pp | p G4:2 E4:2 | > F4:4 pp",
  "left":left("F F D Bb A G Bb C D Bb C F"),"drone":dr(12)}},
 "embers":{"bars":5,"notes":"Almost nothing: a few single notes over the drone before it comes round.","parts":{
  "piano":"pp r:2 C4:2 | r:4 | r:2 A3:2 | > G3:4 ppp | r:4","left":"p F2:1 C3:1 A3:2 | r:4 | D2:1 A2:1 F3:2 | > C2:1 G2:1 E3:2 pp | r:4","drone":dr(5)}}}
hub["form"]=["hearth","window","again","embers"]; hub["gain"]=-2
hub["notes"]="The hub, the island between runs: a felt piano by a low fire, F major with D minor in it, 40 bars round at 59 beats a minute, breathing at every fourth. Long rests, a soft low drone, a cello that comes twice; no build and nothing that insists, for a player who stays a long while. The owner chose it (2026-12-22). 2 dB under the music's level."
save("hub_island",hub)
bb=copy.deepcopy(boss); I=bb["instruments"]
for k in [k for k in I if k.startswith("fire_")]: I.pop(k)
for q in bb["sections"].values(): q["parts"]={k:v for k,v in q["parts"].items() if not k.startswith("fire_")}
mi={"a_drive":"fire_drive","a_sub":"fire_sub","a_drum":"fire_drum","a_toms":"fire_toms","a_brass":"fire_brass","a_horns":"fire_horns","a_men":"fire_men","a_timp":"fire_timpani","a_swell":"fire_cymbal"}
for a,c in mi.items(): I[c]=b["instruments"][a]
for s in fm[2:]:
    for a,c in mi.items():
        if a in b["sections"][s]["parts"]: bb["sections"][s]["parts"][c]=b["sections"][s]["parts"][a]
def sub(s): return o(f"{x}:0.5a r:0.25 {x}:0.25 {x}:0.5a {x}:0.5a {x}:0.5a {x}:0.5" for x in rt(s))
def timp(s): return o((x if 38<=midi(x)<=46 else {"C2":"C3","Eb2":"Eb2"}.get(x,x))+":1.5a "+x+":1.5a" for x in rt(s))
def ext(s,**p): bb["sections"][s]["parts"].update({"fire_"+k:v for k,v in p.items()})
ext("stamp",drive="f "+drive("stamp"),sub="f "+sub("stamp"),drum="ff "+o([HV]*2),toms="f "+o([TT]*2),men="ff "+low("stamp"),timpani="f "+timp("stamp"))
CTt="mf G2:2 Bb2:1 | D3:3 | F3:2 D3:1 | Bb2:3 | < C3:2 A2:1 | F2:2 A2:1 | D3:2 C3:1 | A2:1a F#2:1a D2:1a f"
ext("tune",drive="f "+drive("tune"),sub="f "+sub("tune"),drum="ff "+o([HV]*8),toms="mf < "+o([TT]*8)+" f",brass=CTt,horns="r:12 | "+"mf < "+o(bars(CTt)[4:]).replace("< ",""),timpani="f "+timp("tune"),cymbal="r:18 | p < x:6 ff")
ext("hush",drive="mp < "+drive("hush")+" f",sub="mp < "+sub("hush")+" f",drum="mf "+o(["x:1.5a x:1.5a"]*4+[HV]*4),toms="p < "+o([TT]*8)+" f",brass="r:12 | p < C3:3 | Eb3:3 | F#3:3 | A3:3 f",timpani="r:12 | mp < "+o(bars(timp("hush"))[4:])+" f",cymbal="r:18 | pp < x:6 mf")
ext("gather",drive="mf < "+drive("gather")+" ff",sub="mf < "+sub("gather")+" ff",drum="f "+o([HV]*3+[X3]),toms="mf < "+o([TT]*4)+" ff",brass="f D3:3 | Eb3:3 | < F#3:3 | A3:1a F#3:1a D3:1a ff",men="r:6 | f "+o(bars(low("gather"))[2:]).replace("ff ",""),cymbal="p < x:12 ff")
bb["sections"]["storm"]["parts"].update({c:b["sections"]["answer"]["parts"][a] for a,c in mi.items() if a in b["sections"]["answer"]["parts"] and a!="a_timp"})
LG=float(sys.argv[2]) if len(sys.argv)>2 else -5.8
bb["layers"]=[bb["layers"][0],{"id":"boss_broom_fire","instruments":list(mi.values()),"gain":LG,"notes":"Phase 2, the broom's head on fire: great drums on every half beat, low strings in racing sixteenths, trombones and horns on a tune of their own against the first, men's voices striking. Over the first layer, in step with it."}]
bb["gain"]=float(sys.argv[3]) if len(sys.argv)>3 else 1.0
bb["notes"]=bb["notes"].rstrip(".")+". The owner chose the second layer as it is (2026-12-22)."
save("boss_broom",bb)
