from fire4 import *
import pathlib,random,json,fx2_v1 as o
D=pathlib.Path('blind'); D.mkdir(exist_ok=True); [p.unlink() for p in D.glob('*')]
L=6.; rr=lambda *k:dsp.dice("blind",*k)
def rep(xs): return fin(np.concatenate([np.concatenate([x,np.zeros(N(.5))]) for x in xs])[:N(L)])
items={"campfire F1":f1(rr(1),L),"campfire F1 (another)":f1(rr(2),L),"torch F2":f2(rr(3),L),"fireball F3":rep([f3(rr(4)),f3(rr(5))]),"rain":rain(rr(6),L),"static":static(rr(7),L),"wind":wind(rr(8),L),"engine":engine(rr(9),L),"footsteps in gravel":footsteps(rr(10),L),"round 3 gout":rep([fire(rr(i),s=1) for i in(11,12,13)])}
k=list(items); random.Random(int(sys.argv[1])).shuffle(k); key={}
out=[]
for l,n_ in zip("ABCDEFGHIJ",k):
    x=items[n_]; key[l]=n_; analyse.picture(x,D/f"{l}.png",1200,360); a=x[N(1.4):N(1.9)] if len(x)>N(2) else x; analyse.picture(a,D/f"{l}_half_second.png",900,300); out.append(f"{l}: "+json.dumps(stats(x)))
(D/'stats.txt').write_text('\n'.join(out)); pathlib.Path('blind_key.json').write_text(json.dumps(key))
