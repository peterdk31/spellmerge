"""Round 3: the cello built overtone by overtone and the choir of single singers, both taken further."""
from cello import *
import cello as c2, choir as h2
from acoustic.players import pan
R=500
MUTE=set()
def on_(k): return 0. if k in MUTE else 1.
def pink(m,r,lo=.4,hi=120,slope=.5):
    """Restless the way living things are: slow drifts large, quick ones small, at every speed between."""
    o=np.zeros(m); f=lo; g=1.
    while f<hi: o+=wander(m,f,R,r)*g; f*=2; g*=2**-slope
    return o/1.6
STR=[("C",65.41),("G",98.),("D",146.83),("A",220.)]
BODY=[(60,-18),(95,-7),(130,-12),(180,-8),(260,-4),(420,0),(700,0),(1000,-3),(1500,-3),(2200,0),(3000,-1),(4500,-10),(8000,-30),(14000,-46)]
FIX=[(97,-1,10),(176,-4,12),(203,-4,14),(292,-1,16),(62,-20,6)]
def cello(notes,secs,name="solo",close=1.,noise=1.):
    """notes: lines.Note list. Stereo, in the room it is played in."""
    h=Hand(notes,secs,R,name,detune=5,loose=.02,vib=1,slur=2); r=h.r; m=len(h.t); n=int(secs*RATE); t=h.t
    # --- the left hand: vibrato of its own for each note (none on the short ones, late and widening on the long), slides on leaps
    semi=np.zeros(m); vib=np.zeros(m); string=np.zeros(m); ph=0.; st=[x.start+float(r.normal(0,.014)) for x in notes]; prev=None; ends=notes[-1].start+notes[-1].seconds
    own=[12*math.log2(x.hz)+r.normal(0,.045) for x in notes]; on=[]
    s_prev=None
    for k,x in enumerate(notes):
        cand=[i for i,(_,o) in enumerate(STR) if x.hz>=o*.995 and x.hz<o*2.1]; s=min(cand,key=lambda i:(abs(i-(s_prev if s_prev is not None else 1)),-i)) if cand else 0; on.append(s); s_prev=s
    tr=[.03]
    for k in range(1,len(notes)): leap=abs(own[k]-own[k-1]); tr.append((.035+.004*leap) if on[k]!=on[k-1] else .045+.018*leap*r.uniform(.7,1.3))
    semi=smooth(list(zip(st,own)),t,tr)
    for k,x in enumerate(notes):
        a=st[k]; b=st[k+1] if k+1<len(notes) else ends+.3; u=t-a; M=(t>=a)&(t<b); D=b-a
        if D<.42: amp=0*u+.05
        else:
            wait=r.uniform(.10,.24); w=r.uniform(.17,.27)*(.6+.6*x.level); amp=w*S((u-wait)/r.uniform(.3,.6))*(1+.35*np.sin(np.pi*np.clip(u/D,0,1)))*(1-.45*S((u-D*.84)/(D*.16)))
        rate=r.uniform(4.9,5.7)+.5*np.clip(u/2,0,1); 
        vib[M]=amp[M]; string[M]=on[k]
        rr=rate[M]; 
        semi[M]+=0
        h.level[M]*=1
        if M.any(): 
            i=np.nonzero(M)[0]; 
            if k==0: rates=np.full(m,5.2)
            rates[i]=rr
    ker=np.hanning(41); ker/=ker.sum(); vib=np.convolve(vib,ker,'same'); rates=np.convolve(np.pad(rates,20,'edge'),ker,'valid'); 
    p=np.cumsum(rates*(1+.16*pink(m,r,.5,6)))/R+r.uniform(); sh=np.sin(2*np.pi*p); sh=sh+.18*np.sin(4*np.pi*p+.9); wob=vib*(1+.35*pink(m,r,.6,4))
    semi=semi+wob*(sh*.95-.25)+.030*pink(m,r,.5,8)+.010*pink(m,r,8,120)*on_('flutter')
    # --- the bow: speed, weight, where it lies; each new bow bites
    lv=np.clip(h.level*(1+.07*pink(m,r,.8,10)),0,1.15); grip=h.grip; bites=np.zeros(m)
    for i,a in enumerate(h.strokes): u=t-a; bites=np.maximum(bites,np.where(u>-.012,np.exp(-np.maximum(u,0)/r.uniform(.028,.05))*r.uniform(.6,1.),0))
    place=.095+.02*pink(m,r,.3,3)-.018*lv
    f0=2.0**(semi/12); phase=np.cumsum(expand(f0,n,RATE/R))/RATE; f0n=expand(f0,n,RATE/R)
    # as the bow bites the string has not settled: its cycles are uneven, so every overtone is torn together
    rough=expand(bites,n,RATE/R); jit=on_('bite')*(dsp.wander(n,150,r)*.16*rough+dsp.wander(n,320,r)*.09*rough)+dsp.wander(n,9,r)*.010*on_('drift60')
    ph1=phase+jit; ir=modal(BODY,"r3 body",30,(14,34),9000,FIX); H=np.abs(np.fft.rfft(ir,65536)); fq=np.fft.rfftfreq(65536,1/RATE)
    ir2=modal(BODY,"r3 body side",30,(14,34),9000,FIX); H2=np.abs(np.fft.rfft(ir2,65536)); L=np.zeros(n); Rr=np.zeros(n); common=pink(m,r,1.5,60)
    bright=np.interp(string,[0,1,2,3],[1.4,.9,.2,-.6])
    for k in range(1,64):
        fk=f0*k
        if fk.min()>13000: break
        src=-20*math.log10(k)-(1-np.minimum(lv,1))*2.6*math.log2(k)-bright*.8*math.log2(k)-.42*max(k-18,0)*(1.25-.6*lv)
        nodes=20*np.log10(.16+np.abs(np.sin(np.pi*k*place))/np.abs(np.sin(np.pi*np.minimum(k,1/place*.5)*place)+.35))
        live=(1.5*common*(1+.05*k)+(1.3+.10*k**.9)*pink(m,r,1.,90))*on_('live')
        a=10**((src+nodes+live)/20)*(fk<13500)
        d=.010+.006*k**.6*r.uniform(.6,1.5); kk=np.hanning(int(d*R)*2+3); kk/=kk.sum(); g=np.convolve(grip**(1+.06*k),kk,'same')*(.08+lv**1.75)
        g=g*(1+bites*(.9 if k>6 else .1)*r.uniform(.3,1.2))
        w=np.sin(2*np.pi*k*ph1+r.uniform(0,6.28)+expand(.20*k**.45*pink(m,r,2,14)*on_('phase'),n,RATE/R))
        L+=expand(a*g*np.interp(fk,fq,H),n,RATE/R)*w; Rr+=expand(a*g*np.interp(fk,fq,H2),n,RATE/R)*w
    # --- hair on string: hiss let through as the string slips, dug out at each bow, coloured by the wood
    fr=ph1%1; pulse=.35+1.7*np.exp(-fr*7); ge=expand(grip**1.5*lv**2*(.10+.9*np.maximum(np.convolve(bites,np.ones(45)/45,'same'),bites))*(1+.6*pink(m,r,1.5,12)).clip(.1),n,RATE/R); 
    hiss=r.normal(size=n)*pulse*ge*(1+.5*dsp.wander(n,45,r)); scr=r.normal(size=n)*expand(bites*grip**.3,n,RATE/R)*(1+.8*dsp.wander(n,220,r))
    hz_=[{"type":"high","hz":350},{"type":"low","hz":5200,"q":.5}]; hiss=dsp.equalise(hiss,[{'type':'high','hz':300},{'type':'low','hz':2400,'q':.5}]*2); per=int(RATE/float(np.median(f0n))); hiss=hiss+.75*np.concatenate([np.zeros(per),hiss])[:n]+.5*np.concatenate([np.zeros(2*per),hiss])[:n]; scr=dsp.equalise(scr,[{"type":"high","hz":240},{"type":"low","hz":2600,"q":.5}])
    e=np.sqrt(np.mean(L*L)); out=[]
    for x,irr in ((L,ir),(Rr,ir2)):
        a=dsp.convolve(hiss,irr); b=dsp.convolve(scr,irr); out.append(x/e+noise*(a/np.sqrt(np.mean(a*a))*db(-29)*on_('bow')+b/np.sqrt(np.mean(b*b))*db(-25)*on_('scratch')))
    y=dsp.equalise(np.stack(out,1),[{"type":"high","hz":58}]*2); mono=y.mean(1)
    # the other strings and the wood answer a little, and go on after the bow has left
    sym=np.zeros(n); q=np.arange(int(1.6*RATE))/RATE
    ring=sum(np.sin(2*np.pi*o*j*q+r.uniform(0,6))*np.exp(-q*(2.2+.9*j))/j**1.1 for _,o in STR for j in range(1,9)); sym=dsp.convolve(mono,ring); sym*=db(-27)/np.sqrt(np.mean(sym**2))
    mid=mono+sym; side=(y[:,0]-y[:,1])*.45; near=np.stack([mid+side,mid-side],1)
    return near*.9+space.wet(near,"chamber",1.1)*db(-9-4*close)*on_("room")
db=dsp.db
# ---------------------------------------------------------------------------------------- the choir
VO={ # Hz, width, dB: a man's; a woman's throat is shorter
 "ah":[(640,85,0),(1080,105,-4),(2450,190,-9),(2850,200,-10),(3350,240,-15),(4500,300,-34)],
 "oh":[(450,75,0),(800,85,-8),(2450,140,-24),(2800,150,-23),(3250,190,-29),(4400,300,-42)],
 "oo":[(330,65,0),(680,85,-13),(2300,140,-32),(2700,150,-31),(3200,190,-37),(4400,300,-50)]}
def sing(notes,vowels,who,secs,woman,side,back,r):
    """One singer through a line. notes: lines.Note; vowels: one a note. Grains: each closing of the cords rings the throat."""
    m=int(secs*R); t=np.arange(m)/R; n=int(secs*RATE); size=(1.17 if woman else 1.)*r.uniform(.93,1.08); lag=r.normal(.0,.05)
    st=[x.start+lag+r.normal(0,.04) for x in notes]; own=[12*math.log2(x.hz)+r.normal(0,.11) for x in notes]; tr=[.05]+[r.uniform(.07,.15)+.006*abs(b-a) for a,b in zip(own,own[1:])]
    p=smooth(list(zip(st,own)),t,tr); vib=np.zeros(m); lv=np.zeros(m); env=np.zeros(m); w=r.uniform(.22,.5)*(1.15 if woman else 1); rate=r.uniform(4.9,6.3)
    rest=[k==0 or x.start-(notes[k-1].start+notes[k-1].seconds)>.05 for k,x in enumerate(notes)]
    for k,x in enumerate(notes):
        b=st[k]+x.seconds+r.normal(0,.05); u=t-st[k]; M=(u>=0)&(t<(st[k+1] if k+1<len(notes) else 1e9)); D=x.seconds
        vib[M]=(w*S((u-r.uniform(.15,.5))/.6))[M] if D>.5 else w*.25; lv[M]=(x.level+(x.level_end-x.level)*np.clip(u/D,0,1)+.05*np.sin(np.pi*np.clip(u/D,0,1)))[M]
        last=k+1==len(notes) or rest[k+1]
        o=S(u/r.uniform(.10,.26)) if rest[k] else np.ones(m)
        off=S((b-t)/r.uniform(.12,.3)+.5) if last else 1.
        env[M]=(o*off*(1 if rest[k] else 1-r.uniform(.05,.28)*np.exp(-(u/.05)**2)))[M]
    ker=np.hanning(31); ker/=ker.sum(); vib=np.convolve(vib,ker,'same'); lv=np.convolve(np.pad(lv,15,'edge'),ker,'valid')
    lv[t<st[0]]=notes[0].level
    # they scoop up to a first note and drift, each their own way
    for k,x in enumerate(notes):
        if rest[k]: p=p-r.uniform(.1,1.1)*np.exp(-np.maximum(t-st[k],0)/r.uniform(.03,.08))*(t>=st[k]-.1)*(t<st[k]+.6)
    q=np.cumsum(rate*(1+.12*pink(m,r,.5,5)))/R+r.uniform(); sh=np.sin(2*np.pi*q)
    p=p+vib*(1+.4*pink(m,r,.5,4))*sh+.13*pink(m,r,.25,6)+.03*pink(m,r,8,120)*on_('flutter')
    f0=expand(2.**(p/12),n,RATE/R); ph=np.cumsum(f0)/RATE; k=np.arange(1,int(ph[-1])); at=np.interp(k,ph,np.arange(n)); T=at/RATE*R; I=lambda c:np.interp(T,np.arange(m),c)
    jz=np.convolve(r.normal(size=len(k)+8),np.ones(3)/3,'same')[:len(k)]; at=np.clip(at+on_('jitter')*jz*.005*RATE/np.interp(at,np.arange(n),f0),0,n-1)
    am=I(env)*(.10+I(lv)**1.5)*(1+.07*on_('shimmer')*r.normal(size=len(k)))*(1+.16*I(pink(m,r,.8,20))); live=am>1e-4; at,am,T=at[live],am[live],T[live]
    G=int(.026*RATE); tg=np.arange(G)/RATE; x=np.zeros(n+G+8); i0=np.floor(at).astype(int); fr=(at-i0)/RATE; tt=np.maximum(tg[None]-fr[:,None],0); I=lambda c:np.interp(T,np.arange(m),c)
    vv=[(a,VO[v]) for a,v in zip(st,vowels)]; loud=I(lv); shi=I(sh); f_=np.interp(at,np.arange(n),f0); idx=(i0[:,None]+np.arange(G)[None]).ravel()
    for i in range(6):
        c=smooth([(a,v[i][0]) for a,v in vv],t,[.1]+[r.uniform(.12,.26)]*(len(vv)-1))*size**(1 if i<3 else .8)*(1+(.035 if i<2 else .02)*pink(m,r,.6,10))*r.uniform(.93,1.07)
        c=I(c); 
        if i==0: c=np.maximum(c,f_*1.02)  # the mouth opens as the note climbs over the throat's lowest tone
        a=I(smooth([(q_,v[i][2]) for q_,v in vv],t,[.1]+[.2]*(len(vv)-1)))+r.normal(0,2.)*(i>1)-(1-loud)*(0,3.5,9,9,10,12)[i]
        bw=VO["ah"][i][1]*r.uniform(.85,1.2)*(1+.2*shi); ex=(.0026,.0014,.0007,.0006,.0005,.0004)[i]*(1.5-.7*loud)
        g=(10**(a/20)*am)[:,None]*np.exp(-np.pi*bw[:,None]*tt)*np.sin(2*np.pi*c[:,None]*tt)*np.where(tt<ex[:,None],.5-.5*np.cos(np.pi*tt/ex[:,None]),1)*np.linspace(1,0,G)**.7
        x+=np.bincount(idx,g.ravel(),n+G+8)[:n+G+8]
    x=x[:n]; e=np.sqrt(np.mean(x*x))
    # breath: through the same mouth, most while the cords stand open, and a little of it before the note
    op=.3+np.maximum(0,np.sin(2*np.pi*ph))**1.5; ev=expand(np.clip(env*.10+.9*r.uniform(.3,1.)*sum(np.exp(-((t-a+.10)/.06)**2) for a,z in zip(st,rest) if z),0,1.3)*(.35+.5*lv)*S((1.5*env.max()-env)*2),n,RATE/R)
    z=r.normal(size=n)*op*ev; br=np.zeros(n)
    for i in range(6): c=float(np.mean([v[i][0] for _,v in vv]))*size; g=np.mean([v[i][2] for _,v in vv]); br+=dsp.equalise(z,[{"type":"band","hz":c,"q":4 if i<2 else 5}])*db(g*.8)*(1 if i<4 else .5)
    x+=br/np.sqrt(np.mean(br*br))*e*db(-35)*on_('breath')
    # from where they stand: to one side and some way back, the far ears later and duller
    x=dsp.equalise(x,[{"type":"high","hz":75},{"type":"low_shelf","hz":260,"gain":8 if not woman else 4,"q":.7},{"type":"low","hz":9000-3800*back,"q":.6}]); a=pan(x,side); d=N(.0006*abs(side)); far=0 if side>0 else 1; a[:,far]=np.concatenate([np.zeros(d),a[:,far]])[:n]; lagb=N(.004*back+.0015*r.uniform())
    return np.concatenate([np.zeros((lagb,2)),a])[:n]*(1-.3*back)
N=lambda s:int(s*RATE)
def _one(a): parts,vow,secs,i,q,per,name=a; r=dsp.dice(name,i,q); nt=parts[i]; return sing(nt,vow[i],q,secs,np.mean([x.hz for x in nt])>205,((q+.5)/per*2-1)*.6+r.normal(0,.06),(q%3)/2,r)
def choir(parts,vowels,secs,per=7,name="r3",pool=None,room=(2.4,-6)):
    """parts: a list of note lists, low to high; vowels alike."""
    J=[(parts,vowels,secs,i,q,per,name) for i in range(len(parts)) for q in range(per)]; out=sum((pool.map if pool else map)(_one,J)); return out+space.wet(out,"hall",room[0])*db(room[1])*on_('room')
