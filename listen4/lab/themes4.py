from fx2 import *
from choir import V as VOWEL, formant_gain
import voice4 as v3
from acoustic import players,instruments
import json,pathlib,time as _t
from concurrent.futures import ProcessPoolExecutor
P='/home/user/spellmerge/audio/patches/'
def inst(name,**k):
    l=json.load(open(P+name+'.patch.json'))["layer"]; return {**instruments.complete(l,name),**k}
def clk(beats,tempo,breath): return lines.Clock([(beats,tempo)],breath,16)
def old(name,line,c,n,bar=4,**k):
    """An instrument of the engine as it was in the first round (piano, harp, brass, drums)."""
    s=inst(name,**k); w,b=lines.parse(line,BAR[0],name); out=np.zeros((n,2))
    for v,voice in enumerate(lines.voices(w)):
        part=lines.timed(voice,c,s["pitch"]); part=[x.moved(.1) for x in part]; out+=players.play(part,n,s,f"{name}/{v}")
    return out
def strings(line,c,n,who,desks=1,width=.0,side=0.,oct_=1.,body="solo",**hand):
    """The simulated string: a soloist, or several players at once on one line."""
    w,b=lines.parse(line,BAR[0],who); nt=[lines.replace(x.moved(.1),hz=x.hz*oct_) for x in lines.timed(lines.voices(w)[0],c,110.)]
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
    w,b=lines.parse(line,BAR[0],who); assert c.at(b)<=n/RATE,(who,b); out=np.zeros((n+N(2.5),2)); r=dsp.dice(who)
    for x in lines.timed(w,c,f):
        for p in range(men):
            y=hide_drum(r,f*r.uniform(.95,1.06),np.clip(x.level*r.uniform(.88,1.05)*(1.12 if x.touch!="legato" else 1),.05,1),big); s=N(x.start+.1+(abs(r.normal(0,.009)) if p else 0))
            out[s:s+len(y)]+=players.pan(y,side+spread*(p*2/(max(1,men-1))-1 if men>1 else 0))/math.sqrt(men)
    return out[:n]
BAR=[4]; import hashlib as _h; VOX=_h.md5(open("voice4.py","rb").read()).hexdigest()
def lv(x,g): # by its own loudest half second, so gains are a balance
    p=np.sum(x*x,1)/2; k=N(.5); c=np.cumsum(np.concatenate([[0],p])); return x*(db(g)/np.sqrt((c[k:]-c[:-k]).max()/k+1e-12))
def run(job):
    import hashlib
    f,a,k=job; key=hashlib.md5(repr([BAR,VOX if f.__name__ in("voices3","solo") else 0,f.__name__,[x if not isinstance(x,lines.Clock) else (x._seconds[-1],len(x._seconds)) for x in a],sorted(k.items())]).encode()).hexdigest(); p=f"stem_{key}.npy"
    if not pathlib.Path(p).exists(): np.save(p,f(*a,**k).astype(np.float32))
    return np.load(p).astype(float)
def mix(parts,kind,secs,room,total,master):
    """parts: name -> (dB, send dB, job)"""
    names=list(parts)
    with ProcessPoolExecutor(4) as p: S_=dict(zip(names,p.map(run,[parts[k][2] for k in names])))
    dry=0;sent=0
    tunes=[k for k in names if k in("piano","cello","brass","horns","tune_low","voices")]
    if len(names)>2:  # how far the tune stands over the rest between 200 and 2500 Hz, every four seconds
        q=lambda x:dsp.equalise(x,[{"type":"high","hz":200},{"type":"low","hz":2500}])
        a=q(sum(lv(S_[k],parts[k][0]) for k in tunes)); b=q(sum(lv(S_[k],parts[k][0]) for k in names if k not in tunes)); w=N(4)
        print("tune over rest dB",[round(10*np.log10((a[i:i+w]**2).sum()/(b[i:i+w]**2).sum()+1e-9)) for i in range(0,len(a)-w,w)])
    for k in names: x=lv(S_[k],parts[k][0]); dry=dry+x; sent=sent+x*db(parts[k][1])
    y=dry+space.wet(sent,kind,secs)*db(room); y=master.get("ride",lambda q:q)(y); y=dsp.equalise(y,master.get("eq",[])); y=dsp.compress(y,master.get("t",3),master.get("ratio",1.8),.03,.3); y=dsp.saturate(y,master.get("drive",0))
    w=N(4); print("level",[round(float(10*np.log10(np.mean(y[i:i+w]**2)/np.mean(y**2)+1e-9))) for i in range(0,N(total)-w,w)])
    f=N(2.5); y=y[:N(total)]; y[-f:]*=np.linspace(1,0,f)[:,None]**1.5; y*=db(-18-meter.integrated(y)); return dsp.limit(y,.9)
j=lambda f,*a,**k:(f,a,k)

import re
def notes_(line,c): return [x.moved(.1) for x in lines.timed(lines.voices(lines.parse(line,BAR[0],"n")[0])[0],c,110.)]
def solo(line,c,n,name,side=.1,old_=False):
    ns=notes_(line,c); t0=ns[0].start-.3; e=ns[-1].start+ns[-1].seconds-t0+1.2; out=np.zeros((n,2)); q=[x.moved(-t0) for x in ns]
    if old_:
        nt,lt=lines.timed,None; lines.timed=lambda *a:[x.moved(-.15) for x in q]
        try: y=cello_b(line,e); y=np.stack([y,y],1)
        finally: lines.timed=nt
    else: y=v3.cello(q,e,name)
    k=N(t0); L=min(n-k,len(y)); out[k:k+L]=y[:L]; return out
def voices3(parts,vows,c,n,name,per=6,old_=False):
    P=[notes_(l,c) for l in parts]; t0=min(q[0].start for q in P)-.3; e=max(q[-1].start+q[-1].seconds for q in P)-t0+.8; P=[[x.moved(-t0) for x in q] for q in P]
    V_=[(v.split()*99)[:len(q)] if isinstance(v,str) else v for v,q in zip(vows,P)]
    if old_: import solo3; y=solo3.old_choir(P,V_,e)
    else: y=v3.choir(P,V_,e,per,name,None,(2.4,-60))
    out=np.zeros((n,2)); k=N(t0); L=min(n-k,len(y)); out[k:k+L]=y[:L]; return out
TUNE1="mp < D4:1.5 E4:0.5 F4:1 A4:1 | > G4:3 F4:0.5 G4:0.5 mp | < F4:1.5 G4:0.5 A4:1 C5:1 | mf Bb4:1 A4:3 | f D5:2 > C5:1 Bb4:1 | mf A4:2 > F4:2 | mp G4:1.5 F4:0.5 E4:1 C#4:1 | p D4:4"
LEFT="p D2:1 A2:1 D3:1 F3:1 | C2:1 G2:1 E3:1 G3:1 | F2:1 C3:1 F3:1 A3:1 | Bb1:1 F2:1 D3:1 F3:1 | mp G1:1 D2:1 Bb2:1 D3:1 | D2:1 A2:1 F3:1 A2:1 | A1:1 E2:1 A2:1 G2:1 | p D2:1 A2:1 F3:2"
# --- the hub, ninety seconds
def hub3(cut=None,old_c=False,old_h=False,only=None):
    BAR[0]=4; c=lines.Clock([(60,64),(26,65),(6,60),(4,50)],.05,16); tot=c.at(96)+3.4; n=N(tot+1); R=lambda k:f"r:{k*4} | " if k else ""
    LB="mp F2:1 C3:1 A3:1 C3:1 | E2:1 C3:1 G3:1 C3:1 | D2:1 A2:1 F3:1 A2:1 | Bb1:1 F2:1 D3:1 F3:1 | < G1:1 D2:1 Bb2:1 D3:1 | C2:1 G2:1 E3:1 G3:1 | Bb1:1 F2:1 D3:1 F3:1 | A1:1 E2:1 C#3:1 E3:1 f"
    LA="f D2+D3:1 A3:1 D4:1 A3:1 | C2+C3:1 G3:1 C4:1 G3:1 | F2+F3:1 C4:1 F4:1 C4:1 | Bb1+Bb2:1 F3:1 Bb3:1 F3:1 | G1+G2:1 D3:1 Bb3:1 D3:1 | > D2:1 A2:1 F3:1 A2:1 | A1:1 E2:1 A2:1 G2:1 | D2:4 pp"
    TB="mp r:4 | r:2 G4:1 E4:1 | r:4 | r:2 F4:1 D4:1 | r:4 | mf r:2 G4:1 C5:1 | < D5:1 Bb4:1 F4:1 D4:1 | E4:1 A4:1 C#5:1 E5:1 f"
    TA="f D4+D5:1.5 E4+E5:0.5 F4+F5:1 A4+A5:1 | > G4+G5:3 F4+F5:0.5 G4+G5:0.5 mf | < F4+F5:1.5 G4+G5:0.5 A4+A5:1 C5:1 f | Bb4:1 A4:3 | D5:2 > C5:1 Bb4:1 | mp A4:2 F4:2 | p G4:1.5 F4:0.5 E4:1 C#4:1 | > D4:4 pp"
    CC="p < Bb2:2 D3:2 | > F3:4 | < E3:3 G3:1 | > F3:4 mp | < F3:1.5 G3:0.5 A3:1 C4:1 | mf > C4:1 G3:3 | mp < A3:1.5 Bb3:0.5 C4:1 D4:1 | mf F4:1 > D4:3 | mp < Bb3:1.5 C4:0.5 D4:1 F4:1 | f E4:3 D4:1 | mf < D4:1.5 C4:0.5 Bb3:1 D4:1 | C#4:2 E4:2 ff | D3:1.5a E3:0.5 F3:1 A3:1 | > G3:3 F3:0.5 G3:0.5 f | < F3:1.5 G3:0.5 A3:1 C4:1 ff | Bb3:1 A3:3 | f D4:2 > C4:1 Bb3:1 | mp A3:2 > F3:2 | p A2:4 | > D3:4 pp"
    ch=["D3 A3","E3 G3","F3 A3 C4","D3 F3 Bb3","D3 G3 Bb3","D3 F3 A3","E3 G3 C#4","D3 F3 A3","F3 A3 C4","E3 G3 C4","D3 F3 A3","D3 F3 Bb3","D3 G3 Bb3","E3 G3 C4","F3 Bb3 D4","E3 A3 C#4","D3 F3 A3 D4","E3 G3 C4","F3 A3 C4 F4","F3 Bb3 D4","G3 Bb3 D4","D3 F3 A3","E3 G3 C#4","D3 F3 A3"]
    bs="D2 C2 F2 Bb1 G1 D2 A1 D2 F2 E2 D2 Bb1 G1 C2 Bb1 A1 D2 C2 F2 Bb1 G1 D2 A1 D2".split()
    le=[0,0,0,.06,.14,.2,.24,.22,.35,.4,.45,.5,.55,.65,.75,.85,1,.9,1,.95,.85,.55,.3,.15]
    VC=["p < G2:4 | C3:4 | Bb2:4 | A2:4 f | D3:4 | C3:4 | F3:4 | D3:2 Bb2:2 | > G2:4 | D3:4 p","p < Bb3:4 | G3:4 | F3:4 | E3:4 f | A3:4 | G3:4 | A3:4 | F3:4 | > G3:4 | A3:4 p","p < D4:4 | C4:4 | Bb3:2 D4:2 | C#4:4 f | F4:4 | E4:4 | C4:4 | D4:4 | > D4:4 | F4:4 p",
        "p < F4:4 | E4:2 G4:2 | F4:4 | E4:2 A4:2 f | D4:1.5 E4:0.5 F4:1 A4:1 | G4:3 F4:0.5 G4:0.5 | < F4:1.5 G4:0.5 A4:1 C5:1 ff | Bb4:1 A4:3 | D5:2 > C5:1 Bb4:1 | A4:2 F4:2 p"]
    VV=["oo oo oh ah ah ah ah ah ah oh oo".split()+["oo"]*3,"oo oo oh ah ah ah ah ah ah oo".split()+["oo"]*3,"oo oo oh oh ah ah ah ah ah ah oo".split()+["oo"]*3,"oo oo oh oh ah ah ah ah ah ah ah ah ah ah ah ah ah ah ah oh oh oo oo".split()+["oo"]*3]
    parts={
     "piano":(0,1,j(old,"piano_felt",TUNE1+" | "+TB+" | "+TA,c,n)),
     "left":(-5.5,0,j(old,"piano_felt",LEFT+" | "+LB+" | "+LA,c,n)),
     "bed":(-8.5,2,j(far_strings,[x if l else "" for x,l in zip(ch,le)],c,n,[4]*24,le,"bed3")),
     "bass":(-8,-4,j(far_strings,[x if l else "" for x,l in zip(bs,le)],c,n,[4]*24,le,"bass3")),
     "under":(-7,2,j(strings,R(12)+"mp < G2:4 | C3:4 | Bb2:4 | A2:4 f | D3:4a | C3:4 | F3:4 | D3:4 | > G2:4 | A2:4 mp",c,n,"hub3under",6,.45,side=.25)),
     "cello":(0,-2,j(solo,R(4)+CC,c,n,"hub3solo",.1,old_c)),
     "voices":(-2.5,3,j(voices3,[R(12)+l for l in VC],VV,c,n,"hub3v",6,old_h)),
     "harp":(-11,2,j(old,"harp_low",R(8)+"p F2:.5 C3:.5 F3:.5 A3:2.5 | E2:.5 C3:.5 G3:3 | D2:.5 A2:.5 F3:3 | Bb1:.5 F2:.5 D3:3 | mp G1:.5 D2:.5 Bb2:.5 D3:2.5 | C2:.5 G2:.5 E3:3 | Bb1:.5 F2:.5 D3:.5 F3:2.5 | A1:.5 E2:.5 C#3:.5 E3:2.5".replace(":.5",":0.5"),c,n)),
     "timp":(-7,2,j(old,"timpani",R(15)+"pp < A2:4t f | D2:4 | r:4 | F2:4 | Bb2:4 | mf G2:4",c,n)),
     "drum":(-9,3,j(drums,R(12)+"p < x:4 | x:4 | x:4 | x:2 x:1 x:1 f | x:4a | x:4 | x:4a | x:4 | > x:4 | x:4 p",c,n,46.,"hub3drum",1.7,1))}
    if only: parts={k:v for k,v in parts.items() if k in only}
    ride=lambda x:x*db(np.interp(np.arange(len(x))/RATE,[0,c.at(28),c.at(48),c.at(64),c.at(82),c.at(90)],[5,4.5,1.5,-1,-.5,4]))[:,None]
    y=mix(parts,"hall",3.0,-7.5,tot,{"eq":[{"type":"high","hz":32},{"type":"peak","hz":240,"gain":-1.5,"q":.8}],"t":4,"ratio":1.5,"ride":ride})
    return y if not isinstance(cut,tuple) else y[N(c.at(cut[0]*4)):N(c.at(cut[1]*4))]
# ------------------------------------------------------------------------------------------ two bosses
NAMES="C C# D Eb E F F# G Ab A Bb B".split()
def name(m): return NAMES[m%12]+str(m//12-1)
def midi(nm): return round(69+12*math.log2(lines.hz(nm)/440))
def fig(root,steps,beats): return " ".join(name(midi(root)+s)+b for s,b in zip(steps,beats))
def sh(line,o): return up(line,o)
def up(line,o): return re.sub(r"([A-G][#b]?)(-?\d)",lambda m:m.group(1)+str(int(m.group(2))+o),line)
o_=" | ".join
MASTER={"eq":[{"type":"high","hz":32},{"type":"peak","hz":230,"gain":-2,"q":.7}],"t":2,"ratio":2.2,"drive":2}
W1="G3:2 A3:1 | Bb3:2 G3:1 | D4:2 C4:1 | Bb3:3 | A3:2 Bb3:1 | C4:2 A3:1 | F#3:2 G3:1 | D3:3"
W2="G3:2 A3:1 | Bb3:2 G3:1 | D4:2 Eb4:1 | D4:3 | C4:1 Bb3:1 A3:1 | Bb3:1 A3:1 F#3:1 | G3:3 | G3:3"
WB="Eb4:2 D4:1 | C4:3 | D4:2 C4:1 | Bb3:3 | C4:2 Bb3:1 | A3:1 Bb3:1 C4:1 | D4:3 | D4:3"
def boss1(play="all"):
    """A heavy stamping dance in three, the low strings pulling two against it."""
    BAR[0]=3; tail=W2.split(" | ")[4:]
    roots="G2 G2 Bb1 G2 F2 F2 D2 D2 G2 G2 Bb1 G2 C2 D2 G2 G2 Eb2 C2 Bb1 G2 C2 F2 D2 D2 C2 D2 G2 G2".split(); mj={"Bb1":4,"F2":4,"D2":4,"Eb2":4}
    F=lambda r:fig(r,(0,-5 if r in("G2","F2") else 7,0,mj.get(r,3),2 if r!="D2" else 1,0),(":0.5a",":0.5s",":0.5s",":0.5a",":0.5s",":0.5s"))
    if play=="piano":
        c=clk(72,138,0); return mix({"r":(0,0,j(old,"piano_felt","f "+up(o_([W1,W2,WB]),1),c,N(36))),"l":(-3,0,j(old,"piano_felt","f "+o_(F(x) for x in roots[:24]),c,N(36)))},"chamber",.9,-12,34,{})
    bars=31; c=lines.Clock([(24*3,138),(6*3,140),(3,110)],0,24); tot=c.at(bars*3)+2.4; n=N(tot+1); R=lambda k:f"r:{k*3} | " if k else ""
    S1="x:1a x:1 x:0.5 x:0.5"; S2="x:1.5a x:0.5 x:1a"; G1="x:0.5a x:0.25 x:0.25 x:0.5 x:0.5a x:0.5 x:0.25 x:0.25"
    hi={"G2":"G3 Bb3 D4","Bb1":"F3 Bb3 D4","F2":"F3 A3 C4","D2":"F#3 A3 D4","C2":"G3 C4 Eb4","Eb2":"G3 Bb3 Eb4"}
    low_=o_(F(x) for x in roots[2:]); 
    parts={
     "low":(0,-5,j(strings,"f "+o_([F("G2")]*2)+" | mf "+o_(F(x) for x in roots[:8])+" | f "+o_(F(x) for x in roots[8:])+" | ff G2:3a",c,n,"b1low",7,.4,side=.25,vib=5,loose=.007)),
     "deep":(-5,-8,j(strings,"f "+o_([up(F("G2"),0)]*2)+" | "+o_(F(x) for x in roots)+" | ff G2:3a",c,n,"b1deep",4,.2,side=.35,vib=3,loose=.009,body="deep")),
     "big":(2.5,-2,j(drums,"ff x:1a x:2 | x:1a x:1 x:1 | f "+o_([S2]*8)+" | "+o_([S2,S1]*4)+" | "+o_(["x:3a","x:3a"]*2+[S1]*2)+" | < x:0.5 x:0.5 x:0.5 x:0.5 x:0.5 x:0.5 | [x:0.5a]x6 ff | "+o_([S2,S1]*2)+" | x:3a",c,n,47.,"b1big",1.4,2,.25)),
     "gallop":(-5,-5,j(drums,R(10)+"mf "+o_([G1]*8)+" | r:12 | < "+o_([G1]*4)+" ff | "+o_([G1]*4)+" | x:3a",c,n,92.,"b1gal",.7,4,.6)),
     "tune_low":(0,-1,j(strings,R(2)+"mf "+W1+" | f "+W2+" | "+R(8)+"ff "+o_(tail)+" | G3:3a",c,n,"b1tune",7,.4,side=-.3,vib=14,loose=.012)),
     "brass":(1.5,0,j(old,"low_brass",R(2)+"mf "+W1+" | f "+W2+" | mf Eb3+G3:3 | C3+Eb3:3 | Bb2+D3:3 | G2+D3:3 | < C3+G3:3 | F3+A3:3 | D3+A3:3 | D3+F#3:3 ff | "+o_(tail)+" | G2+G3:3a",c,n)),
     "horns":(0,3,j(old,"horns",R(10)+"f "+W2+" | "+WB+" | ff "+o_(tail)+" | G3+D4:3a",c,n)),
     "voices":(-1.5,3,j(voices3,[R(18)+"f "+up(WB,-1)+" | ff "+up(o_(tail),-1)+" | G2:3",R(18)+"f G3:3 | G3:3 | F3:3 | G3:3 | G3:3 | F3:3 | F#3:3 | A3:3 | ff G3:3 | F#3:3 | G3:3 | G3:3 | Bb3:3",R(18)+"f "+WB+" | ff "+o_(tail)+" | G3:3"],["ah","ah","ah"],c,n,"b1v",6)),
     "blur":(-9,0,j(far_strings,[""]*10+[hi[x] for x in roots[8:]]+[hi["G2"]],c,n,[3]*31,[0]*10+[.5]*8+[.7]*6+[1]*2+[1]*5,"b1blur"))}
    return mix(parts,"hall",2.0,-9,tot,MASTER)
V1="E3:1 G3:1 B3:1.5 | A3:1 G3:1 F#3:1.5 | E3:1 G3:1 B3:1.5 | C4:3.5 | B3:1 D4:1 E4:1.5 | D4:1 B3:1 A3:1.5 | G3:1 A3:1 F#3:1.5 | E3:3.5"
VB="E4:2 D4:1.5 | B3:3.5 | C4:2 B3:1.5 | G3:3.5 | A3:1 B3:1 C4:1.5 | B3:1 A3:1 G3:1.5 | F#3:2 G3:1.5 | B3:3.5"
def boss2(play="all"):
    """A hunt in seven (two, two, three): quick, uneven, always falling forward; piano and strings hammer, the tune calls and answers."""
    BAR[0]=3.5; RA="E2 D2 E2 C2 E2 G2 B1 E2".split(); RB="C2 G2 A1 E2 A1 E2 B1 B1".split()
    F=lambda r:fig(r,(0,0,3 if r[0] in "EAB" else 4,0,1 if r[0] in "EB" else 2,0,-2),(":0.5a",":0.5s",":0.5a",":0.5s",":0.5a",":0.5s",":0.5s"))
    if play=="piano":
        c=clk(56,172,0); return mix({"r":(0,0,j(old,"piano_felt","f "+up(V1+" | "+VB,1),c,N(23))),"l":(-3,0,j(old,"piano_felt","f "+o_(F(x) for x in RA+RB),c,N(23)))},"chamber",.9,-12,21,{})
    roots=["E2"]*2+RA+RA+RB+RA; bars=len(roots)+1; c=lines.Clock([(bars*3.5,172)],0,28); tot=c.at(bars*3.5)+2.2; n=N(tot+1); R=lambda k:f"r:{k*3.5} | " if k else ""
    A7="x:1a x:1 x:1.5a"; B7="x:1a x:0.5 x:0.5a x:0.5 x:1a"; G7="x:0.5a x:0.25 x:0.25 x:0.5a x:0.5 x:0.5a x:0.25 x:0.25 x:0.5"
    hi={"E2":"G3 B3 E4","D2":"F#3 A3 D4","C2":"G3 C4 E4","G2":"G3 B3 D4","B1":"F#3 B3 D4","A1":"A3 C4 E4"}
    H=lambda n_:o_([" ".join(f"{x}{b}" for x,b in zip(["x"]*3,(":1a",":1",":1.5a")))]*n_)
    parts={
     "low":(0,-5,j(strings,"mf "+o_(F(x) for x in roots[:10])+" | f "+o_(F(x) for x in roots[10:])+" | ff E2:3.5a",c,n,"b2low",7,.4,side=.25,vib=5,loose=.006)),
     "hammer":(-3,-4,j(old,"piano_felt","f "+o_(up(F(x),-1) if x not in("A1","B1") else F(x) for x in roots)+" | ff E1+E2:3.5",c,n)),
     "big":(2,-2,j(drums,"ff x:3.5a | f x:1a x:1a x:1.5a | "+o_([A7]*8)+" | "+o_([A7,B7]*4)+" | "+o_(["x:3.5a"]*4+[A7]*3)+" | [x:0.5]x7 | ff "+o_([B7]*8)+" | x:3.5a",c,n,50.,"b2big",1.2,2,.25)),
     "gallop":(-4,-5,j(drums,R(2)+"mp "+o_([G7]*8)+" | f "+o_([G7]*8)+" | "+R(4)+"mp < "+o_([G7]*4)+" ff | "+o_([G7]*8)+" | x:3.5a",c,n,98.,"b2gal",.6,4,.6)),
     "tune_low":(.5,-1,j(strings,R(2)+"f "+V1+" | "+V1+" | "+R(8)+"ff "+V1+" | E3:3.5a",c,n,"b2tune",7,.4,side=-.3,vib=12,loose=.012)),
     "brass":(1,0,j(old,"low_brass",R(10)+"f "+V1+" | mf C3+G3:3.5 | G2+D3:3.5 | A2+E3:3.5 | E3+G3:3.5 | A2+E3:3.5 | E3+G3:3.5 | < B2+F#3:3.5 | B2+F#3:3.5 ff | "+V1+" | E2+E3:3.5a",c,n)),
     "horns":(.5,3,j(old,"horns",R(18)+"f "+VB+" | ff "+up(V1,0)+" | E3+B3:3.5a",c,n)),
     "voices":(-1.5,3,j(voices3,[R(18)+"f "+up(VB,-1)+" | ff "+up(V1,-1)+" | E2:3.5",R(18)+"f G3:3.5 | G3:3.5 | E3:3.5 | E3:3.5 | E3:3.5 | E3:3.5 | D#3:3.5 | F#3:3.5 | ff G3:3.5 | A3:3.5 | G3:3.5 | G3:3.5 | G3:3.5 | G3:3.5 | F#3:3.5 | G3:3.5 | G3:3.5".replace("D#3","D3"),R(18)+"f "+VB+" | ff "+V1+" | B3:3.5"],["ah","ah","ah"],c,n,"b2v",6)),
     "timp":(-4,0,j(old,"timpani",R(10)+"f "+o_(["E2:2 B2:1.5"]*8)+" | "+R(7)+"mp < B2:3.5t ff | "+o_(["E2:2 B2:1.5"]*8)+" | E2:3.5",c,n)),
     "blur":(-9,0,j(far_strings,[""]*10+[hi[x] for x in roots[10:]]+[hi["E2"]],c,n,[3.5]*bars,[0]*10+[.55]*8+[.6]*7+[.8]+[1]*9,"b2blur"))}
    return mix(parts,"hall",1.8,-9,tot,MASTER)
def excerpt(k):
    return hub3((8,12) if k[0]=="c" else (16,20),old_c=k=="cold",old_h=k=="hold")
if __name__=='__main__':
    for a in sys.argv[1:]:
        f,_,p=a.partition(":"); t0=_t.time(); x=globals()[f](p or "all"); nm=f"theme_{f}{'_'+p if p else ''}"; np.save(nm+".npy",x); show(nm,x); print(round(_t.time()-t0),'s')
