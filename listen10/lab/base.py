from wm import *; import src8
from src8 import D,one; from acoustic import render,recipe
R=np.random.RandomState(1)
def show(k,x): print(k.ljust(12),wind_measure(x),flush=True)
show("static",dsp.equalise(R.normal(size=8*RATE),[{"type":"low","hz":400.}]*2))
for k in ("gust","gale","surge","splash","voidheld","roar"): show(k,render.sound(recipe.validate(D[k],{}),1))
show("reel wind",render.sound(recipe.validate(one({"source":"gale","pitch":380,"rate":.6,"last":1.1,"howl":.6},8,"held"),{}),1))
