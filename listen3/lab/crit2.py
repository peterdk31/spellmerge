"""What the critic looks at: pictures and numbers of every new sound."""
from fx3 import *
import pickle,pathlib,json
D=pathlib.Path('crit'); D.mkdir(exist_ok=True); out=[]
for nm in("jet","blast"):
    for k in("old","w","s","t"):
        v=pickle.load(open(f"r3_{nm}_{k}.pkl","rb")); L=N({"jet":1.5,"blast":.7,"fire":1.4,"hit":.5,"cast":.8,"bolt":2.6}[nm]); 
        pad=np.concatenate([np.pad(x[:L],(0,max(0,L-len(x)))) for x in v[:2]]); analyse.picture(pad,D/f"{nm}_{k}.png",1200,420)
        out.append(f"## {nm}_{k} (2 variants in the picture, {L/RATE:.2f} s each)"); 
        for i,x in enumerate(v[:3]):
            m=analyse.measure(x); out.append(f" v{i}: "+' '.join(f"{q}={m[q]:.0f}" for q in m)); out.append("    "+report(x))
(D/'numbers2.txt').write_text('\n'.join(out))
