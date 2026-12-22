from build5 import *
from acoustic import recipe,render,instruments,lines,players
gap=lambda s:np.zeros((N(s),2))
def go(T,name,loud):
    sc.LOUD=loud
    with tempfile.TemporaryDirectory() as d: sc.video([(t.replace("   ","\n"),x) for t,x in T],OUT/name,pathlib.Path(d))
    x=np.concatenate([y for _,y in T]); print(name,round(len(x)/RATE,1),"s, peak before limiter",round(20*math.log10(np.abs(x*db(loud-meter.integrated(x))).max()),1),flush=True)
def hits(i,c=4,extra=.12): return np.concatenate([np.concatenate([st(x),gap(extra)]) for x in S_(i)[:c]]+[gap(.5)])
NAMES=[("Bolt","bolt_cast","bolt_hit"),("Atom","atom_cast","atom_hit"),("Rocket","rocket_cast","rocket_hit"),("Lob","lob_cast","lob_hit"),("Javelin","javelin_cast","javelin_hit"),("Chakram","chakram_throw","chakram_hit"),("Hammer","hammer_cast","hammer_hit"),("Pulse","pulse_cast","pulse_hit")]
# the engine's reel
def solo(spec,line,seconds,bpm=80):
    w=instruments.complete(spec,"reel"); wr,be=lines.parse(line,100,""); no=lines.timed(wr,lines.Clock([(be,bpm)],0.,100),110.)
    x=st(players.play([k.moved(.2) for k in no],N(seconds),w,"reel")); x=dsp.ends(x,.02)
    return np.concatenate([x*db(-22-meter.momentary_max(x)),gap(.4)])
P={k:json.load(open(R+f"audio/patches/{k}.patch.json"))["layer"] for k in("low_brass","horns","piano_felt","harp_low","timpani","cymbal_swell")}
def body(m,hz,h): 
    d=recipe.validate({"version":2,"kind":"sfx","family":"combat","seconds":.8,"vary":{"pitch":0},"layers":[{"source":"body","material":m,"pitch":hz,"hardness":h}],"room":{"kind":"close","seconds":.3,"mix":-16},"notes":"reel"},{}); x=st(render.sound(d,1)); return x*db(-24-meter.momentary_max(x))
T=[("ENGINE   cello",solo({"source":"cello"},"p D3:1.5 < F3:0.5 A3:2 > G3:1 F3:1 p D3:2",7)),("ENGINE   a section of strings",solo({"source":"strings","players":4},"mf D2+A2:2 F2+C3:2 D2+A2:2",6)),
 ("ENGINE   choir",solo({"source":"choir","players":8},"p D3+A3:2 < F3+A3:2 f D3+A3:2",7)),("ENGINE   low brass, horns",np.concatenate([solo(P["low_brass"],"f D2:2 A1:2",4),solo(P["horns"],"mf D3:1 F3:1 A3:2",4)])),
 ("ENGINE   felt piano, harp",np.concatenate([solo(P["piano_felt"],"p D3:0.5 A3:0.5 F4:0.5 A3:0.5 D3:2",5),solo(P["harp_low"],"mf D3:0.5 F3:0.5 A3:0.5 D4:0.5",3)])),
 ("ENGINE   timpani, cymbal",np.concatenate([solo(P["timpani"],"f D2:1 D2:1 D2:0.5 D2:0.5 A1:1",4),solo(P["cymbal_swell"],"x:2",4)]))]
from acoustic.materials import MATERIALS
T+=[(f"ENGINE   struck: {m}, small then large",np.concatenate([body(m,900,.6),body(m,450,.6),body(m,180,.6),gap(.2)])) for m in MATERIALS]
go(T,"engine_reel_round5.mp4",-20.)
