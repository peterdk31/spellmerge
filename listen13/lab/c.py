"""Batch C as recipes. K(lo,hi,ms) a crack, T a tap, R a rush, A an arc, D drops, C a chime, B a body, V the void's narrow rush."""
import sys,json,pathlib; ROOT=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/batchc'); sys.path.insert(0,str(ROOT/'tools'))
import numpy as np
from acoustic import render,recipe as RR,analyse,meter
def L(name,src,g=0,at=0,**k):
    o={"name":name,"source":src,**k}
    if at: o["start"]=at
    if g: o["gain"]=g
    return o
K=lambda n,lo,hi,ms,g=0,at=0:L(n,"sharp_crack",g-4,at,pitch={"from":round(lo*.85),"to":round(hi*.78)},last=round(ms/1000,5))
T=lambda n,hz,ring,g=0,at=0:L(n,"sharp_tap",g,at,pitch=hz,ring=ring)
R=lambda n,path,wide,up,decay,g=0,at=0:L(n,"sharp_rush",g,at,path=path,wide=wide,env={"attack":up,"decay":decay})
A=lambda n,hz,a,b,dec,g=0,at=0:L(n,"element_arc",g,at,pitch=hz,rate={"from":a,"to":b},env={"attack":.0005,"decay":dec})
D=lambda n,lo,hi,c,over,g=0,at=0:L(n,"element_drops",g,at,pitch={"from":lo,"to":hi},count=c,over=over)
B=lambda n,m,hz,ring,g=0,at=0:L(n,"body",g,at,material=m,pitch=hz,hardness=1.0,ring=ring)
DB=lambda n,m,a,b,c,over,ring,g=0,at=0:L(n,"debris",g,at,material=m,pitch={"from":a,"to":b},count=c,over=over,hardness=1.0,ring=ring)
F=lambda n,g=0,at=0,dec=.55:L(n,"sharp_flame",g,at,pitch=150,tilt=-1.5,rate=16,env={"attack":.003,"decay":dec})
S=lambda n,g=0,at=0:L(n,"sharp_spark",g,at)
def V(n,hz,g=0,at=0,last=.16): # the void: narrow air drawn down and shut off dead
    return L(n,"sharp_rush",g,at,path=[[0,hz],[last,hz/7]],wide=.32,env={"points":[[0,0],[.002,1],[last*.5,.8],[last-.004,.6],[last,0]]})
LIM=dict(frost_hint=8,lightning_hint=7,lightning_hit=10,lightning_hum=11,frost_hum=12,mend_hum=12,reaction_rime=9,reaction_overload=9,reaction_superconduct=8,reaction_discharge=9,reaction_current=9,reaction_douse=10)
O={}  # id: seconds, family, seed, gain, room mix, layers, notes, limit
def one(i,sec,fam,seed,gain,layers,notes,mix=-18,room=.15,limit=11,high=80,variants=4): limit=LIM.get(i,limit); O[i]=dict(version=2,kind="sfx",family=fam,seconds=sec,variants=variants,vary=dict(pitch=.05,time=.05,seed=seed),layers=layers,room=dict(kind="close",seconds=room,mix=mix),master={"eq":[{"type":"high","hz":high}],**({"limit":limit} if limit else {})},gain=gain,notes=notes)
def held(i,sec,gain,layers,notes): limit=LIM.get(i,16); O[i]=dict(version=2,kind="held",family="held",seconds=sec,layers=layers,master={"eq":[{"type":"high","hz":60}],"limit":limit},gain=gain,notes=notes)
ICE=lambda g=0,at=0:[K("crack",2000,7500,2.5,g-3,at),B("ice","glass",1150,.16,g-4,at),B("under","ice",620,.09,g-5,at)]
HINT="Baked 1 dB under its family, played 6 dB down over the carrier's cast. "
HIT="Played 3 dB down over the carrier's own hit. "
# --- frost: thin ice
one("frost_hint",.32,"combat",621,-1,[*ICE(),DB("splinters","glass",2200,4600,5,.12,.07,-13,.015)],HINT+"Frost on a cast: a sheet of thin ice cracked once, and a few splinters of it.")
one("frost_hit",.3,"combat",622,-4,[K("crack",1500,9000,4),B("ice","glass",980,.13,-5),T("body",260,.09,-3),DB("splinters","glass",2600,4600,4,.09,.05,-14,.012)],HIT+"Frost lands: ice breaks on a body, one hard crack, a clear ring in it that dies at once.")
held("frost_hum",7.,-6,[L("splinters","chatter",0,0,pitch=1900,rate={"from":30,"to":14},bouts=1.5,last=.22,uneven=.7,material="glass",hardness=1.0,ring=.08),L("creaks","chatter",-8,0,pitch=700,rate={"from":45,"to":22},bouts=.7,last=.3,uneven=.6,material="ice",hardness=.9,ring=.06)],"Frost on a body, or held in a beam: thin ice ticking as it tightens, in short runs with silence between.")
# --- lightning
one("lightning_hint",.26,"combat",631,-3,[K("snap",2600,11000,1.2,-3),A("arc",2600,420,90,.2),T("body",300,.05,-7)],HINT+"Lightning on a cast: a snap, and an arc that spits itself out.")
one("lightning_hit",.26,"combat",632,-4,[K("snap",1700,10000,3),A("arc",2300,520,70,.17,-2),T("body",230,.08,-3)],HIT+"Lightning lands: one sharp snap with a light body, its arc spitting off.")
held("lightning_hum",5.,-8.5,[L("arc","element_arc",0,0,pitch=2200,rate={"from":130.0},bouts=2.2),L("deep","element_arc",-4,0,pitch=750,rate={"from":60.0},bouts=1.2)],"Static on a body, or held in a beam: small arcs that jump and let go in short bouts, silence between, never a buzz.")
# --- storm
one("storm_hint",.3,"combat",641,-1,[R("whip",[[0,1300],[.03,3000],[.2,1100]],.4,.003,.3),R("body",[[0,900],[.2,420]],.6,.003,.2,-5),K("edge",2000,9000,1.5,-8)],HINT+"Storm on a cast: a lash of wind, up and past in a moment.")
one("storm_hit",.3,"combat",642,-4,[K("slap",1200,8000,3.5),R("whip",[[0,2600],[.18,900]],.45,.002,.26,-1),T("body",240,.08,-3)],HIT+"A gust lands: a slap of air, and it whistles off past the body.")
held("storm_hum",7.,-6,[L("wind","element_gusts",0,0,pitch=2600,rate=.9,wide=.5),L("low","element_gusts",-5,0,pitch=1100,rate=.7,wide=.7)],"A gust on a body, or held in a beam: thin wind whistling round it, coming and going, nearly still between.")
# --- void
one("void_hint",.26,"combat",651,-1,[V("drawn",4200,0,0,.17),K("lid",1600,8000,1.5,-6),T("hollow",330,.07,-6)],HINT+"The Void on a cast: the air is drawn down a narrow hole, and shut off dead.",mix=-26)
one("void_hit",.26,"combat",652,-4,[K("snap",1300,8000,3),V("drawn",3400,-1,.002,.13),T("body",200,.09,-2)],HIT+"The Void lands: a snap, and what was there is sucked down and gone. It ends dead, with nothing after.",mix=-26)
held("void_hum",7.,-6,[L("breath","element_gusts",0,0,pitch=2500,rate=.6,wide=.36),L("deep","element_gusts",-6,0,pitch=1000,rate=.5,wide=.3),L("ticks","sharp_spark",-5,0,pitch=1300,rate=1.0)],"A hex on a body, or held in a beam: narrow, hollow breaths from far down, each gone before the next, a tick in the silence now and then.")
# --- water
one("water_hint",.32,"combat",661,-1,[K("slap",1800,8000,1.5,-5),D("drops",700,3600,7,.18),R("spray",[[0,3600],[.1,1800]],.7,.002,.1,-7)],HINT+"Water on a cast: a flick of water, a few round drops falling off it.")
one("water_hit",.32,"combat",662,-4,[K("slap",1200,8000,4,-1),D("drops",600,3000,6,.16,-2,.004),R("spray",[[0,3400],[.1,1500]],.7,.002,.12,-5),T("body",240,.07,-4)],HIT+"Water lands: a wet slap, and drops flying off it.")
held("water_hum",6.,-6,[L("drips","element_drops",0,0,pitch={"from":650,"to":3400},rate=7.0),L("run","element_gusts",-13,0,pitch=3200,rate=1.6,wide=.6)],"Soaked, or held in a beam: drops falling off it, quick and round, a thin trickle now and then.")
# --- mend
one("mend_hint",.5,"combat",671,-1,[L("first","element_chime",0,0,pitch=1046.5,ring=.4),L("second","element_chime",-2,.055,pitch=1568,ring=.42),K("touch",2600,9000,.8,-5),S("glint",-7)],HINT+"Mend on a cast: two small bars touched, a clear fifth, warm and soon gone.",mix=-14,room=.25)
held("mend_hum",6.,-6,[L("bars","element_chime",0,0,pitch=1046.5,ring=.5,rate=1.8)],"Mend held in a beam: small bars touched one by one, high and warm, each gone before the next but one.")
# --- daze, fizzle
one("daze",.5,"combat",681,-5,[K("knock",1300,8000,2.5),L("helm","element_chime",-2,0,pitch=880,ring=.3),L("rocks","element_chime",-9,.13,pitch=932,ring=.2),L("rests","element_chime",-14,.215,pitch=905,ring=.14)],"A body is dazed: a knock on a small helm, which rocks twice and is still.")
one("fizzle",.34,"combat",682,-6,[K("snap",1500,9000,3),T("stick",420,.05,-3),K("spit",2600,10000,1.2,-8,.085),K("out",3200,11000,.9,-14,.15),R("puff",[[0,3000],[.12,1100]],.7,.002,.14,-8)],"A cast is broken off: a dry snap, two spits, each less, and it is out.")
# --- reactions: two voices at once, the second doing something to the first; big, 5 dB under
def react(i,sec,seed,layers,notes,gain=-5,mix=-16): one(i,sec,"big",seed,gain,layers,notes,mix=mix,room=.25,limit=10.5)
react("reaction_thaw",.55,901,[K("crack",1500,9000,5),F("flare",-3,0,.35),B("ice","glass",900,.14,-4),T("body",190,.12,-2),D("drops",700,3200,8,.3,-6,.05)],"Fire and Frost: the ice cracks in the flame, and runs off in drops.")
react("reaction_shatter",.55,902,[K("crack",1400,9000,6),B("sheet","glass",820,.16,-3),R("gust",[[0,2600],[.2,900]],.5,.002,.3,-4),T("body",190,.12,-2),DB("pieces","glass",1500,4800,12,.32,.09,-8,.03)],"Frost and Storm: a gust goes through a sheet of ice, and it is in pieces.")
react("reaction_rift",.5,903,[K("tear",1200,9000,8),V("drawn",3600,-1,.002,.2),R("whip",[[0,3200],[.2,800]],.45,.002,.28,-3),T("body",170,.12,-1)],"Storm and the Void: the air is torn, and the wind goes down through the tear.",mix=-20)
react("reaction_drown",.6,904,[K("slap",1200,8000,5,-1),V("drawn",3000,-2,.002,.16),T("body",180,.12,-1),D("bubbles",420,1500,6,.3,-3,.06),R("spray",[[0,3400],[.12,1500]],.7,.002,.16,-5)],"Water and the Void: a slap, it is pulled under, and a few bubbles come up.",mix=-20)
react("reaction_rime",.5,905,[K("slap",1300,8500,4),R("spray",[[0,3600],[.08,2200]],.7,.002,.1,-3),B("ice","glass",1050,.18,-4),T("body",210,.11,-2),DB("takes","glass",1900,5200,9,.2,.05,-9,.02)],"Water and Frost: water is thrown, and has frozen before it lands.")
react("reaction_stillness",.42,906,[K("crack",1500,9000,5),B("slab","glass",700,.12,-3),V("drawn",4200,-3,.002,.15),T("body",170,.12,-1)],"Frost and the Void: one crack, the ring of it is drawn away, and nothing moves.",mix=-24)
react("reaction_kindle",.6,907,[K("snap",1300,8000,5),V("drawn",3400,-3,.002,.12),F("takes",-1,0,.5),T("body",170,.13,-1),S("spark",-12,.16),S("last",-16,.29)],"Fire and the Void: a snap, and fire flares out of the hole it left.")
react("reaction_overload",.55,908,[K("crack",1100,9500,8,1),F("blast",-3,0,.4),A("arc",2200,500,70,.25,-5),T("body",150,.16,1),S("spark",-13,.14)],"Fire and Lightning: the bolt lands in the fire and all of it goes off. The hardest of them.")
react("reaction_squall",.55,909,[K("slap",1200,8500,5),R("gust",[[0,1700],[.05,3000],[.3,900]],.5,.002,.36,-1),R("spray",[[0,4000],[.2,2000]],.7,.002,.2,-5),T("body",200,.11,-2),D("drops",800,3400,9,.3,-7,.03)],"Water and Storm: a gust throws a sheet of water at a wall.")
react("reaction_superconduct",.5,910,[K("snap",2000,10500,4),A("arc",2700,560,60,.24,-3),B("ice","glass",1250,.16,-4),T("body",210,.1,-2),DB("runs","glass",2200,5600,9,.24,.05,-9,.02)],"Frost and Lightning: a spark strikes ice and runs away through it.")
react("reaction_discharge",.42,911,[K("snap",1500,10000,5),A("arc",2300,520,80,.22,-3),T("body",190,.11,-1),K("jump",1900,10000,3,-7,.075),K("away",2300,10000,2.5,-12,.14)],"What a body has stored goes off at once and jumps on: one snap, two more, each further away.",gain=-6)
react("reaction_flare",.6,912,[K("snap",1300,8500,5),F("flame",0,0,.6),R("gust",[[0,1500],[.05,2700],[.3,900]],.5,.002,.36,-2),T("body",175,.13,-1),S("spark",-13,.12),S("last",-17,.24)],"Fire and Storm: a gust hits a flame and it goes up twice as big.")
react("reaction_current",.5,913,[K("slap",1400,9500,4),A("arc",2000,480,60,.26,-3),D("drops",750,3400,8,.24,-5,.01),T("body",200,.11,-2),R("spray",[[0,3400],[.1,1700]],.7,.002,.12,-6)],"Water and Lightning: a bolt into a pool: the snap, the arc spitting across it, the water jumping.")
react("reaction_douse",.55,914,[K("slap",1200,8500,5),F("flame",-3,0,.14),R("steam",[[0,2600],[.25,3400]],.6,.004,.3,-6),T("body",190,.11,-2),D("drops",700,3000,7,.28,-6,.05)],"Fire and Water: a bucket on a fire. One slap, a breath of steam, drops.")
def path(i):
    p=[q for q in list(ROOT.glob(f'audio/**/{i}.sound.json'))+list(ROOT.glob(f'content/**/{i}.sound.json'))]
    if p: return p[0]
    e=i.split('_')[0]; return ROOT/f'content/spells/elements/{e}/sounds/{i}/{i}.sound.json'
def show(ids,vs=4):
    for i in ids:
        r=RR.validate(O[i],{}); h=r["kind"]=="held"; X=[render.sound(r,v) for v in range(1,(1 if h else vs)+1)]
        q=[analyse.sharpness(x,h) for x in X]; m={k:np.median([a[k] for a in q]) for k in q[0]}; bad=analyse.not_sharp(m,r["family"])
        lv=[np.sqrt(np.mean(p**2)) for p in np.array_split(X[0],max(1,len(X[0])//2205))]; lv=20*np.log10(np.array(lv)+1e-9)
        print(f"{i:22s}"," ".join(f"{k}:{v:6.1f}" for k,v in m.items()),"pk-LUFS",np.round(np.max([meter.true_peak(x)-(meter.integrated(x) if h else meter.momentary_max(x)) for x in X]),1),("swing %.0f"%(np.percentile(lv,95)-np.percentile(lv,5)) if h else ""),"  OUTSIDE "+",".join(bad) if bad else "",flush=True)
for i in ("reaction_rime","reaction_superconduct","reaction_overload"): O[i]["gain"]=-6
O["reaction_superconduct"]["gain"]=-6.5
O["reaction_discharge"]["gain"]=-7
def write():
    for i,r in O.items():
        p=path(i); p.parent.mkdir(parents=True,exist_ok=True); p.write_text(json.dumps(r,indent="\t",ensure_ascii=False)+"\n")
if __name__=="__main__": write() if sys.argv[1:]==["write"] else show(sys.argv[1:] or O)
