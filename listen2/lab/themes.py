from fx2 import *
from choir import V as VOWEL, formant_gain
from acoustic import players,instruments
import json,pathlib,time as _t
from concurrent.futures import ProcessPoolExecutor
P='/home/user/spellmerge/audio/patches/'
def inst(name,**k):
    l=json.load(open(P+name+'.patch.json'))["layer"]; return {**instruments.complete(l,name),**k}
def clk(beats,tempo,breath): return lines.Clock([(beats,tempo)],breath,16)
def old(name,line,c,n,bar=4,**k):
    """An instrument of the engine as it was in the first round (piano, harp, brass, drums)."""
    s=inst(name,**k); w,b=lines.parse(line,bar,name); out=np.zeros((n,2))
    for v,voice in enumerate(lines.voices(w)):
        part=lines.timed(voice,c,s["pitch"]); part=[x.moved(.1) for x in part]; out+=players.play(part,n,s,f"{name}/{v}")
    return out
def strings(line,c,n,who,desks=1,width=.0,side=0.,oct_=1.,body="solo",**hand):
    """The simulated string: a soloist, or several players at once on one line."""
    w,b=lines.parse(line,4,who); nt=[lines.replace(x.moved(.1),hz=x.hz*oct_) for x in lines.timed(lines.voices(w)[0],c,110.)]
    out=np.zeros((n+RATE,2)); cuts=[]; cur=[]  # a few seconds at a time, cut where the bow turns or rests
    for x in nt:
        if cur and (x.start-(cur[-1].start+cur[-1].seconds)>.05 or (x.start-cur[0].start>5 and x.touch!="legato")): cuts.append(cur); cur=[]
        cur.append(x)
    cuts.append(cur)
    ln=max(q[-1].start+q[-1].seconds-q[0].start for q in cuts)+.7; H=[]; at=[]
    for i,q in enumerate(cuts):
        off=q[0].start-.2
        for p in range(desks):
            h=Hand([x.moved(-off) for x in q],ln,500,f"{who}{p}/{i}",**hand)
            for x in q:  # short notes stop short: the bow is lifted or held still between them
                if x.touch in("staccato","marcato","accent"):
                    a=x.start-off; stop=a+x.seconds*{"staccato":.5,"marcato":.75,"accent":.85}[x.touch]
                    m=(h.t>stop)&(h.t<a+x.seconds-.012); h.bow[m]*=np.exp(-(h.t[m]-stop)/.03)
            H.append(h); at.append((N(off),p))
    for g in range(0,len(H),16):
        for z,(s,p) in zip(simulate(H[g:g+16],ln),at[g:g+16]):
            z=dsp.ends(dsp.convolve(z,body_c(f"{body}{p%4}")),.003); z=players.pan(z,side+(width*((p+.5)/desks*2-1) if desks>1 else 0))
            a=max(0,-s); L=min(len(out)-s,len(z)); out[s+a:s+L]+=z[a:L]
    return out[:n]/math.sqrt(desks)
def far_strings(chords,c,n,beats,lev,who):
    """The section far off, each chord a cloud: nobody alone to be heard."""
    pts=[(60,-6),(98,0),(180,1),(300,0),(500,-2),(800,-7),(1200,-14),(2000,-24),(3500,-40),(8000,-70)]; lg=[math.log2(p) for p,_ in pts]; gg=[g for _,g in pts]
    amp=lambda f,k:db(np.interp(math.log2(max(f,61)),lg,gg))*k**-.8; out=np.zeros((n,2)); r=dsp.dice(who); at=0
    for ch,b,l in zip(chords,beats,lev):
        if ch:
            a,e=c.at(at)+.05,c.at(at+b); d=e-a
            for nm in ch.split():
                y=blurred(lines.hz(nm),d+1.5,amp,10,r); y/=np.sqrt(np.mean(y**2)); t=T(len(y))
                y*=(S(t/.7)*np.exp(-np.maximum(t-d,0)/.35)*l*(1+.1*dsp.wander(len(y),3,r)))[:,None]; s=N(a); L=min(n-s,len(y)); out[s:s+L]+=y[:L]
        at+=b
    return out
def far_choir(chords,c,n,beats,lev,vowel,who):
    out=np.zeros((n,2)); r=dsp.dice(who); at=0
    for ch,b,l,vw in zip(chords,beats,lev,vowel):
        if ch:
            a,e=c.at(at),c.at(at+b); d=e-a
            for i,nm in enumerate(ch.split()):
                sz=1.0 if lines.hz(nm)<200 else 1.13
                y=blurred(lines.hz(nm),d+1.6,lambda f,k:np.sqrt(sum(10**(q/10)/(1+((f-c_*sz)/(w*1.7))**2) for c_,w,q in VOWEL[vw]))*k**-1.1,20,r,top=4200)
                y/=np.sqrt(np.mean(y**2)); t=T(len(y)); y*=(S(t/.8)*np.exp(-np.maximum(t-d,0)/.4)*l*(1+.12*dsp.wander(len(y),2.2,r)))[:,None]
                s=N(a); L=min(n-s,len(y)); out[s:s+L]+=y[:L]
        at+=b
    return out
def hide_drum(r,f,level,big=1.):
    """A great hide drum: the slap, the skin sagging as it sounds, the shell, and the air it moves."""
    n=N(1.5*big); sk=struck.skin({"pitch":f,"hardness":.35+.3*level,"velocity":level,"ring":.7*big,"bend":.10,"knock":.3,"shell":.2},n,1,1,r)
    slap=bands(n,[(f*2.4,1,3,0,.0015,.2*big),(f*5,.9,1,0,.001,.12),(f*11,.8,-4+4*level,0,.0006,.06),(2600,.7,-13+8*level,0,.0003,.025)],r,.3,60)
    y=unit(sk)*1.+unit(slap)*(.45+.35*level)+unit(low(n,r,f*1.7,f*.95,.02,.45*big,.3))*.6
    return dsp.ends(dsp.saturate(y,5),.0008)*level**1.5
def drums(line,c,n,f,who,big=1.,men=2,spread=.4,side=0.):
    w,b=lines.parse(line,4,who); assert c.at(b)<=n/RATE,(who,b); out=np.zeros((n+N(2.5),2)); r=dsp.dice(who)
    for x in lines.timed(w,c,f):
        for p in range(men):
            y=hide_drum(r,f*r.uniform(.95,1.06),np.clip(x.level*r.uniform(.88,1.05)*(1.12 if x.touch!="legato" else 1),.05,1),big); s=N(x.start+.1+(abs(r.normal(0,.009)) if p else 0))
            out[s:s+len(y)]+=players.pan(y,side+spread*(p*2/(max(1,men-1))-1 if men>1 else 0))/math.sqrt(men)
    return out[:n]
def lv(x,g): # by its own loudest half second, so gains are a balance
    p=np.sum(x*x,1)/2; k=N(.5); c=np.cumsum(np.concatenate([[0],p])); return x*(db(g)/np.sqrt((c[k:]-c[:-k]).max()/k+1e-12))
def run(job):
    import hashlib
    f,a,k=job; key=hashlib.md5(repr([f.__name__,[x if not isinstance(x,lines.Clock) else (x._seconds[-1],len(x._seconds)) for x in a],sorted(k.items())]).encode()).hexdigest(); p=f"stem_{key}.npy"
    if not pathlib.Path(p).exists(): np.save(p,f(*a,**k).astype(np.float32))
    return np.load(p).astype(float)
def mix(parts,kind,secs,room,total,master):
    """parts: name -> (dB, send dB, job)"""
    names=list(parts)
    with ProcessPoolExecutor(4) as p: S_=dict(zip(names,p.map(run,[parts[k][2] for k in names])))
    dry=0;sent=0
    tunes=[k for k in names if k in("piano","cello","brass","horns","tune_low")]
    if len(names)>2:  # how far the tune stands over the rest between 200 and 2500 Hz, every four seconds
        q=lambda x:dsp.equalise(x,[{"type":"high","hz":200},{"type":"low","hz":2500}])
        a=q(sum(lv(S_[k],parts[k][0]) for k in tunes)); b=q(sum(lv(S_[k],parts[k][0]) for k in names if k not in tunes)); w=N(4)
        print("tune over rest dB",[round(10*np.log10((a[i:i+w]**2).sum()/(b[i:i+w]**2).sum()+1e-9)) for i in range(0,len(a)-w,w)])
    for k in names: x=lv(S_[k],parts[k][0]); dry=dry+x; sent=sent+x*db(parts[k][1])
    y=dry+space.wet(sent,kind,secs)*db(room); y=dsp.equalise(y,master.get("eq",[])); y=dsp.compress(y,master.get("t",3),master.get("ratio",1.8),.03,.3); y=dsp.saturate(y,master.get("drive",0))
    w=N(4); print("level",[round(float(10*np.log10(np.mean(y[i:i+w]**2)/np.mean(y**2)+1e-9))) for i in range(0,N(total)-w,w)])
    f=N(2.5); y=y[:N(total)]; y[-f:]*=np.linspace(1,0,f)[:,None]**1.5; y*=db(-18-meter.integrated(y)); return dsp.limit(y,.9)
j=lambda f,*a,**k:(f,a,k)
# ----------------------------------------------------------------------------------- the hub
TUNE1="mp < D4:1.5 E4:0.5 F4:1 A4:1 | > G4:3 F4:0.5 G4:0.5 mp | < F4:1.5 G4:0.5 A4:1 C5:1 | mf Bb4:1 A4:3 | f D5:2 > C5:1 Bb4:1 | mf A4:2 > F4:2 | mp G4:1.5 F4:0.5 E4:1 C#4:1 | p D4:4"
LEFT="p D2:1 A2:1 D3:1 F3:1 | C2:1 G2:1 E3:1 G3:1 | F2:1 C3:1 F3:1 A3:1 | Bb1:1 F2:1 D3:1 F3:1 | mp G1:1 D2:1 Bb2:1 D3:1 | D2:1 A2:1 F3:1 A2:1 | A1:1 E2:1 A2:1 G2:1 | p D2:1 A2:1 F3:2"
CELLO_T="mp < D3:1.5 E3:0.5 F3:1 A3:1 | > G3:3 F3:0.5 G3:0.5 mp | < F3:1.5 G3:0.5 A3:1 C4:1 | mf Bb3:1 A3:3 | f D4:2 > C4:1 Bb3:1 | mf A3:2 > F3:2 | mp G3:1.5 F3:0.5 E3:1 C#3:1 | D3:4 p"
def hub(play="all"):
    tot=64; bt=68; c=clk(bt,64,.05); n=N(tot+3); R16="r:32 | "
    ch1=["D3 F3 A3","E3 G3","F3 A3 C4","D3 F3 Bb3","D3 G3 Bb3","D3 F3 A3","E3 G3 C#4","D3 F3 A3"]
    b=["D2","C2","F2","Bb1","G1","D2","A1","D2"]
    if play=="piano":
        return mix({"r":(0,0,j(old,"piano_felt",TUNE1,c,n)),"l":(-5,0,j(old,"piano_felt",LEFT,c,n))},"chamber",.9,-12,31,{})
    parts={
     "piano":(0,0,j(old,"piano_felt",TUNE1+" | r:12 | p r:1 C5:1 A4:2 | r:8 | r:4 | r:1 A4:1 D5:2",c,n)),
     "left":(-6,0,j(old,"piano_felt",LEFT+" | "+LEFT,c,n)),
     "bed":(-9,2,j(far_strings,["","D3 A3"]+ch1[2:]+ch1,c,n,[4]*16,[0,.25,.35,.45,.55,.45,.4,.35,.55,.55,.65,.7,.9,.75,.6,.4],"bed")),
     "bass":(-8,-4,j(far_strings,["","","F2","Bb1","G1","D2","A1","D2"]+b,c,n,[4]*16,[0,0,.4,.5,.6,.5,.45,.4,.7,.7,.8,.8,1,.9,.8,.5],"bass")),
     "cello":(0,3,j(strings,R16+CELLO_T,c,n,"hubsolo",1,side=.12)),
     "under":(-8,2,j(strings,R16+"p A2:4 | G2:4 | A2:4 | < Bb2:4 | mf Bb2:4 | > A2:4 | mp A2:4 | p A2:4",c,n,"hubunder",5,.35,side=.3)),
     "voices":(-10,6,j(far_choir,[""]*10+["A3 C4 F4","Bb3 D4 F4","Bb3 D4 G4","A3 D4 F4","A3 C#4 E4","A3 D4"],c,n,[4]*16,[0]*10+[.5,.7,1,.85,.6,.4],["oo"]*10+["oh","oh","ah","oh","oo","oo"],"hubv")),
     "harp":(-11,2,j(old,"harp_low",R16+"p D3:0.5 A3:0.5 D4:0.5 F4:2.5 | C3:0.5 G3:0.5 E4:3 | F3:0.5 C4:0.5 F4:3 | Bb2:0.5 F3:0.5 D4:3 | mp G2:0.5 D3:0.5 Bb3:0.5 D4:2.5 | D3:0.5 A3:0.5 F4:3 | A2:0.5 E3:0.5 G3:3 | p D3:0.5 A3:0.5 D4:3",c,n)),
     "drum":(-13,4,j(drums,"r:32 | p x:16 | mp x:16",c,n,46.,"hubdrum",1.6,1))}
    return mix(parts,"hall",3.0,-7,tot,{"eq":[{"type":"high","hz":32},{"type":"peak","hz":240,"gain":-1.5,"q":.8}],"t":4,"ratio":1.6})
# ----------------------------------------------------------------------------------- the boss
OST="C2:0.5a C2:0.25s C2:0.25s C2:0.5s Eb2:0.5a C2:0.25s C2:0.25s C2:0.5s Db2:0.5a B1:0.5a"
def ost(root): # the same figure on another root
    st={"C":("C2","Eb2","Db2","B1"),"Ab":("Ab1","C2","Bb1","G1"),"G":("G1","B1","Ab1","F1"),"Db":("Db2","F2","Eb2","C2"),"F#":("F#1","A1","G1","Eb2")}[root]
    return OST.replace("C2","§").replace("Eb2","¤").replace("Db2","@").replace("B1","&").replace("§",st[0]).replace("¤",st[1]).replace("@",st[2]).replace("&",st[3])
TH="C3:1.5 Eb3:0.5 G3:2 | Ab3:1.5 G3:0.5 F#3:2 | C3:1.5 Eb3:0.5 G3:1 C4:1 | B3:3 G3:1 | C4:1.5 Bb3:0.5 Ab3:2 | F3:1.5 Ab3:0.5 Db4:2 | C4:1 A3:1 F#3:1 Eb3:1 | G3:4"
ROOTS=["C","C","C","G","Ab","Db","F#","G"]
def up(line,o): return re.sub(r"([A-G][#b]?)(-?\d)",lambda m:m.group(1)+str(int(m.group(2))+o),line)
import re
def boss(play="all"):
    tot=61; bars=26; c=clk(bars*4,104,.0); n=N(tot+3)
    if play=="piano":
        c=clk(32,104,.0); return mix({"r":(0,0,j(old,"piano_felt","f "+up(TH,1),c,n)),"l":(-3,0,j(old,"piano_felt","f "+" | ".join(ost(x) for x in ROOTS),c,n))},"chamber",.9,-12,20,{})
    o=" | ".join
    low_=o([ost("C")]*2+[ost("C")]*4+[ost(x) for x in ROOTS])
    end=o(ost(x) for x in ROOTS)
    BIG="x:1.5a x:0.5 x:1a x:1"; GAL="x:0.5a x:0.25 x:0.25 x:0.5 x:0.5a x:0.25 x:0.25 x:0.5 x:0.5a x:0.5a"
    chords=["C3 G3","C3 F#3","C3 G3","B2 G3","C3 Ab3","Db3 F3","C3 F#3","B2 D3"]
    hi=["G3 C4 Eb4","F#3 C4 Eb4","G3 C4 Eb4","G3 B3 D4","Ab3 C4 Eb4","Ab3 Db4 F4","A3 C4 Eb4","G3 B3 D4"]
    R=lambda k:f"r:{k*4} | "
    parts={
     "low":(-1.5,-5,j(strings,"mp < "+o([ost("C")]*6)+" f | "+low_.split(" | ",6)[6]+" | mp C2:4 | Ab1:4 | < Db2:4 | "+ost("G")+" ff | "+end,c,n,"bosslow",7,.4,side=.25,vib=5,loose=.007)),
     "deep":(-5,-8,j(strings,"mp < "+o([ost("C")]*6)+" f | "+low_.split(" | ",6)[6]+" | mp C2:4 | Ab1:4 | < Db2:4 | "+ost("G")+" ff | "+end,c,n,"bossdeep",4,.2,side=.35,oct_=.5 if 0 else 1.,vib=3,loose=.009,body="deep")),
     "big":(0,-2,j(drums,"mf x:4 | f x:4 | "+o([BIG]*4)+" | "+o(["f "+BIG]*8)+" | mf x:8 | x:4 | "+"< x:0.5 x:0.5 x:0.5 x:0.5 x:0.5 x:0.5 x:0.5 x:0.5 ff | "+o([BIG]*8),c,n,48.,"big",1.4,2,.25)),
     "gallop":(-4,-5,j(drums,"r:8 | mp < "+o([GAL]*4)+" f | "+o([GAL]*8)+" | r:8 | mp < "+GAL+" | "+"[x:0.25]x16 ff | "+o([GAL]*8),c,n,88.,"gal",.7,4,.6)),
     "brass":(5.5,0,j(old,"low_brass",R(6)+"f "+TH+" | mp C2+C3:4 | Ab1+Ab2:4 | < Db2+Db3:4 | G1+G2:4 ff | "+TH,c,n)),
     "horns":(1,3,j(old,"horns",R(18)+"f "+TH,c,n)),
     "blur":(-8,0,j(far_strings,[""]*6+chords+["C3 G3","C3 Ab3","Db3 Ab3","B2 G3 D4"]+hi,c,n,[4]*26,[0]*6+[.6]*8+[.4,.5,.7,1]+[1]*8,"bblur")),
     "voices":(-6,5,j(far_choir,[""]*14+["C3 G3","C3 Ab3 Eb4","Db3 Ab3 F4","B2 G3 D4"]+hi,c,n,[4]*26,[0]*14+[.4,.5,.7,1]+[.95]*8,["oh"]*16+["ah"]*10,"bv")),
     "timp":(-5,0,j(old,"timpani",R(5)+"mp < G2:4t f | "+"C2:4 | C2:4 | C2:4 | G2:4 | Ab2:4 | Db2:4 | C2:4 | G2:2 G2:2t | r:12 | mp < G2:4t ff | C2:2 C2:2 | C2:4 | C2:2 C2:2 | G2:4 | Ab2:2 Ab2:2 | Db2:4 | C2:4 | G2:2 G2:2",c,n)),
     "tune_low":(-2,-2,j(strings,R(18)+"ff "+up(TH,0),c,n,"bosstune",6,.4,side=-.3,vib=14,loose=.012))}
    return mix(parts,"hall",2.1,-9,tot,{"eq":[{"type":"high","hz":32},{"type":"peak","hz":200,"gain":-2,"q":.7}],"t":2,"ratio":2.2,"drive":2})
if __name__=='__main__':
    for a in sys.argv[1:]:
        f,_,p=a.partition(":"); t0=_t.time(); x=globals()[f](p or "all"); nm=f"theme_{f}{'_'+p if p else ''}"; np.save(nm+".npy",x); show(nm,x); print(round(_t.time()-t0),'s')
