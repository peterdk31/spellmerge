import json,glob,sys
R="/home/user/spellmerge/"
def M(drive,limit,high): return {"eq":[{"type":"high","hz":high}],"drive":drive,"limit":limit}
C=lambda mix,s:{"kind":"close","seconds":s,"mix":mix}
def one(family,seconds,layers,room,master,notes,gain=0,kind="sfx",vary=(.05,.05),seed=1,**k):
    d={"version":2,"kind":kind,"family":family,"seconds":seconds,**k}
    if kind!="held": d["vary"]={"pitch":vary[0],"time":vary[1],"seed":seed}
    d.update(layers=layers,room=room,master=master); 
    if gain: d["gain"]=gain
    d["notes"]=notes; return d
OUT={
# --- casts
"atom_cast":one("combat",.2,[{"source":"shot","sharp":1,"dry":1,"size":1.7}],C(-17,.2),M(5,15,70),"The Atom leaves: a whip's crack made small, for the fastest and lightest thing cast. Many a second, so it is short and thin below 100 Hz.",-10,seed=11),
"bolt_cast":one("combat",.42,[{"source":"shove","sharp":1,"dry":.35,"size":1.15}],C(-16,.3),M(4,14,45),"The Bolt leaves: air shoved off the staff with grit in it, sliding away.",-7,seed=12),
"rocket_cast":one("combat",.8,[{"source":"shot","weight":1}],C(-14,.35),M(6,15,32),"The Rocket leaves its tube: a small cannon.",-5,seed=13),
"lob_cast":one("combat",.7,[{"source":"shove","weight":1}],C(-16,.3),M(5,14,30),"The Lob is heaved up: a heavy shove of air, no crack in it.",-7,seed=14),
"pulse_cast":one("combat",.6,[{"source":"shove","weight":.6,"dry":.2,"size":.9}],C(-14,.4),M(5,14,34),"The Pulse goes out all round: the heavy shove, broader and quicker over.",-7,seed=15),
"javelin_cast":one("combat",.5,[{"source":"shot","sharp":1}],C(-14,.35),M(6,15,40),"The Javelin is hurled: the whip's crack at its full size, dry and hard, then gone.",-7,seed=16),
"chakram_throw":one("combat",.5,[{"source":"shove","sharp":.7,"weight":.15,"size":.95}],C(-16,.3),M(4,14,40),"The Chakram is thrown: a sliding shove of air, longer than the Bolt's, as a ring turns away.",-7,seed=17),
"hammer_cast":one("combat",.75,[{"source":"shove","weight":1,"size":.85}],C(-16,.3),M(5,14,30),"The Hammer is swung up: the heaviest shove of air, before the blow.",-7,seed=18),
# --- hits
"atom_hit":one("combat",.16,[{"source":"impact","dry":1,"size":1.9}],C(-20,.18),M(6,14,80),"The Atom lands: the dry hit at its smallest, thin and gone at once; many a second.",-13,seed=21),
"bolt_hit":one("combat",.28,[{"source":"impact","dry":1}],C(-20,.22),M(6,14,34),"The Bolt lands: a dry, short knock into something with bones in it.",-9,seed=22),
"pulse_hit":one("combat",.28,[{"source":"impact","dry":1,"weight":.35,"size":.9}],C(-20,.22),M(6,14,34),"The Pulse's ring passes through: the dry hit, a little rounder.",-8,seed=23),
"javelin_hit":one("combat",.45,[{"source":"impact","sharp":1,"dry":.2,"size":1.1}],C(-16,.22),M(6,14,36),"A point goes in: the sharp hit, full of small breaks.",-6,seed=24),
"chakram_hit":one("combat",.4,[{"source":"impact","sharp":1,"dry":.45,"size":1.3},{"name":"edge","source":"body","material":"iron","pitch":620,"hardness":.7,"ring":.16,"gain":-15}],C(-16,.22),M(6,14,40),"A ring blade cuts: the sharp hit, smaller, with a trace of iron.",-7,seed=25),
"hammer_hit":one("combat",.6,[{"source":"impact","weight":1,"size":.88}],C(-15,.24),M(6,14,30),"The Hammer comes down flat: the heavy hit at its largest.",-5,seed=26),
"rocket_hit":one("combat",.55,[{"source":"impact","weight":1,"sharp":.6}],C(-14,.3),M(6,14,32),"The Rocket lands, before its burst is heard: the heavy hit, more broken.",-6,seed=27),
"lob_hit":one("combat",.55,[{"source":"impact","weight":.8}],C(-15,.24),M(6,14,34),"The Lob lands: the heavy hit.",-6,seed=28),
# --- thunderbolt
"thunderbolt_crack":one("combat",2.3,[{"source":"lightning","sharp":1}],{"kind":"open","seconds":1.3,"mix":-15},{**M(8,13,27),"glue":{"threshold":-1,"ratio":2.2,"attack":.006,"release":.12}},"The Thunderbolt strikes where you stand: many shock fronts at once, more as it tears on, a low blow, stones, and the land giving it back. The one big sound of the carriers; the game plays it lower and slower for a larger one.",-1,variants=6,vary=(.07,.06),seed=31),
"thunderbolt_charge":one("combat",.4,[{"name":"gathering","source":"breaks","pitch":{"from":900,"to":4200},"count":46,"over":.36,"bunch":.45,"even":1.4,"gain":-13,"eq":[{"type":"low","hz":5000,"q":.6}]},
  {"name":"air","source":"painted","tone":[[60,-6],[150,0],[400,-3],[1200,-10],[5000,-26]],"depth":.9,"rate":38,"share":.7,"env":{"points":[[0,0],[.2,.35],[.36,1],[.4,0]]},"gain":-3}],C(-15,.25),M(4,14,45),"The air tightens before the strike: snaps coming faster, a low shudder swelling under them, cut off.",-7,seed=32),
"thunderbolt_hit":one("combat",.45,[{"source":"impact","sharp":.8,"weight":.5},{"name":"arc","source":"lightning","sharp":.6,"dry":1,"size":2.4,"length":.3,"gain":-5}],C(-16,.25),M(6,14,34),"Someone is struck by the bolt: the sharp hit with a spit of lightning in it.",-5,seed=33),
# --- frost
"frost_hint":one("combat",.62,[{"name":"takes","source":"breaks","pitch":{"from":650,"to":3600},"count":30,"over":.24,"bunch":1.5,"even":.9,"gain":-9,"eq":[{"type":"low","hz":5200,"q":.6}]},
  {"name":"slab","source":"body","material":"ice","pitch":310,"hardness":.55,"ring":.35,"gain":-3},{"name":"under","source":"push","from":120,"to":66,"fall":.02,"ring":.22,"rough":.4,"gain":-4},
  {"name":"shiver","source":"painted","tone":[[200,-22],[900,-6],[2200,0],[5000,-6],[12000,-24]],"fall":[[200,.2],[2200,.24],[9000,.1]],"attack":.03,"depth":1.1,"rate":46,"sparse":.8,"gain":-16}],C(-14,.4),M(3,15,45),"Frost on a cast: water taken by ice all at once. Small cracks running out from one place, a slab giving a low knock.",-4,seed=41),
"frost_hum":one("held",7.0,[{"name":"groan","source":"chatter","material":"ice","pitch":118,"hardness":.3,"ring":.3,"rate":{"from":46,"to":19},"bouts":1.0,"last":1.1,"uneven":.18},
  {"name":"creak","source":"chatter","material":"ice","pitch":330,"hardness":.5,"ring":.14,"rate":{"from":24,"to":70},"bouts":.7,"last":.35,"uneven":.3,"gain":-7},
  {"name":"cracks","source":"breaks","pitch":{"from":500,"to":2600},"count":40,"over":7.8,"bunch":1,"even":.8,"gain":-9,"eq":[{"type":"low","hz":4200,"q":.6}]},
  {"name":"slab","source":"debris","material":"ice","pitch":{"from":180,"to":520},"count":9,"over":7.6,"bunch":1,"hardness":.35,"ring":.45,"gain":-7}],C(-9,.8),M(3,10,34),"Frost held: a lake's ice under strain. Groans and creaks of ice sticking and slipping, a crack now and then, silence between. No steady noise. Under its family by 4.5 dB: its cracks stand far over its level.",-4.5,"held"),
# --- lightning
"lightning_hint":one("combat",.4,[{"source":"lightning","sharp":.7,"dry":1,"size":2.2}],C(-16,.25),M(5,14,50),"Lightning on a cast: the Thunderbolt's own crack, a hand's length of it.",-4,seed=51),
"lightning_hum":one("held",5.0,[{"name":"arc","source":"chatter","pitch":420,"rate":{"from":130,"to":85},"bouts":5,"last":.13,"uneven":.3,"eq":[{"type":"low","hz":4800,"q":.6}]},
  {"name":"body","source":"chatter","material":"wood","pitch":88,"hardness":.2,"ring":.09,"rate":{"from":52,"to":44},"bouts":3.4,"last":.22,"uneven":.15,"gain":-1},
  {"name":"spits","source":"breaks","pitch":{"from":800,"to":3800},"count":80,"over":5.6,"bunch":1,"even":.8,"sharp":1.4,"gain":-6,"eq":[{"type":"low","hz":5500,"q":.6}]}],C(-14,.35),M(5,11,42),"Lightning held: an arc that spits and lets go in bouts, never a steady buzz, a low knocking under it.",-2,"held"),
# --- the world
"enemy_death":one("big",1.0,[{"name":"blow","source":"impact","weight":1,"size":.85},{"name":"falls","source":"impact","weight":.7,"size":.95,"start":.17,"gain":-6},{"name":"settles","source":"impact","weight":.3,"dry":.4,"size":1.2,"start":.33,"gain":-13},
  {"name":"bones","source":"debris","material":"bone","pitch":{"from":260,"to":900},"count":16,"over":.55,"bunch":1.6,"hardness":.5,"ring":.12,"start":.08,"gain":-10},
  {"name":"breath","source":"painted","tone":[[90,-8],[220,0],[520,-1],[1100,-9],[4000,-28]],"fall":[[90,.7],[500,.6],[3000,.25]],"attack":.09,"depth":.7,"rate":15,"start":.05,"gain":-9}],C(-12,.45),{**M(6,13,30)},"An enemy dies: the last blow, the weight of it dropping in two, bones after, a breath going out. Dry enough for ten at once.",-2,seed=61),
"pickup_coin":one("combat",.45,[{"name":"coin","source":"body","material":"coin","pitch":860,"hardness":.45,"ring":.3},{"name":"second","source":"body","material":"coin","pitch":1120,"hardness":.4,"ring":.24,"start":.055,"gain":-4},
  {"name":"third","source":"body","material":"coin","pitch":990,"hardness":.3,"ring":.18,"start":.125,"gain":-10},{"name":"pouch","source":"push","from":190,"to":115,"fall":.012,"ring":.09,"rough":.5,"gain":1}],C(-18,.2),M(2,15,70),"A coin dropped in a purse of others: heavy old coins, two clinks and a settling, the purse's soft thud under them.",0,vary=(.08,.1),seed=62),
"ui_choose":one("ui",.24,[{"name":"latch","source":"body","material":"wood","pitch":205,"hardness":.5,"ring":.16},{"name":"bolt","source":"body","material":"iron","pitch":330,"hardness":.35,"ring":.1,"start":.028,"gain":-9},
  {"name":"touch","source":"breaks","pitch":{"from":800,"to":2400},"count":4,"over":.012,"gain":-14},{"name":"weight","source":"push","from":140,"to":82,"fall":.01,"ring":.09,"rough":.2,"gain":-3}],C(-18,.18),M(3,9,45),"A menu's choice: a wooden latch dropping home, a little iron in it. 3.5 dB under its family, as its knock is short.",-3.5,"ui",vary=(.02,0),seed=63),
}
for i,d in OUT.items():
    p=glob.glob(R+f"**/{i}.sound.json",recursive=True); assert len(p)==1,(i,p)
    open(p[0],"w").write(json.dumps(d,indent=1,ensure_ascii=False)+"\n")
