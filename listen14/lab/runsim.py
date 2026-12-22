from fightsim import *
S='/tmp/claude-0/s/502369666628/scratchpad/'; H='/home/user/spellmerge'
mp=next(pathlib.Path(H).rglob('boss_broom.score.json'),None) or next(pathlib.Path(H).rglob('*boss_broom*.json')); print(mp)
q=[mono(analyse.read(p)) for p in sorted(mp.parent.rglob('*.ogg'))]; n=min(map(len,q)); mus=sum(x[:n] for x in q)[N(40):]
new=Bank(H); old=Bank(S+'old')
for pl in (2,4):
    print(pl,"players"); a=sim(old,pl,elhit=False,music=mus); b=sim(new,pl,status=-8,music=mus)
    for k in sorted(set(a)|set(b)): print("   %-20s old %5.1f  new %5.1f  %+.1f"%(k,a.get(k,(np.nan,))[0],b.get(k,(np.nan,))[0],b.get(k,(np.nan,))[0]-a.get(k,(np.nan,))[0]))
