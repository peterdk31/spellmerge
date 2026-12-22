import build6; from build6 import *; from bal import rd
O=pathlib.Path('/tmp/claude-0/s/502369666628/scratchpad/listen7'); O.mkdir(exist_ok=True); build6.OUT=O
import build6 as b6
R='/home/user/spellmerge/'
def g(T,n,l): b6.OUT=O; b6.go(T,n,l)
h=rd(R+'audio/music/hub_island/hub_island.ogg'); k=N(8)
g([("THE HUB, finished   the whole loop",h),("THE HUB, finished   and round again",ends(h[:k],.001,3))],"hub_round7.mp4",-20.)
a,f=rd(R+'audio/music/boss_broom/boss_broom.ogg'),rd(R+'audio/music/boss_broom/boss_broom_fire.ogg'); n=min(len(a),len(f)); x=a[:n]+f[:n]; bar=3*60/138*RATE; s=lambda i,j,y=x:y[int(i*bar):int(j*bar)]
g([("OLD BROOM   the first phase",ends(s(0,10,a),.02,.02)),("OLD BROOM   burning, the whole loop",x[int(10*bar):]),("OLD BROOM   burning, and round again",ends(s(0,10),.001,2))],"boss_round7.mp4",-17.)
def v(p,i): return st(rd(R+p+(f"/variants/{i}.ogg" if i else "/"+p.split("/")[-1]+".ogg"))[:,0])
e='content/spells/elements/fire/sounds/'; seq=lambda p,c,g_:np.concatenate([np.concatenate([v(p,i),gap(g_)]) for i in range(1,c+1)]); up=lambda x,l:x*db(l)
hu=v(e+'fire_hum',0); bu=v('audio/sfx/broom_burning',0)
g([("FIRE ON A CAST   the four variants",up(seq(e+'fire_hint',4,.4),4)),("FIRE IN A BEAM   the loop, twice",ends(up(np.concatenate([hu,hu]),4),.02,.4)),("   ",gap(.6)),("THE BROOM CATCHES FIRE   the three variants",seq('audio/sfx/broom_ignite',3,.5)),("THE BROOM BURNING   the loop, twice",ends(up(np.concatenate([bu,bu]),4),.02,.4)),("   ",gap(.4))],"fire_round7.mp4",-26.)
