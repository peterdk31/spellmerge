import sys, math
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr
from sprite_rules import rod, ball, box, poly, ring, Part, PALETTE, OUTLINE
R=sr.ROOT
P=PALETTE
WAX=dict(material="Bone"); IRON=dict(material="Stone",raised=True); BRASS=dict(material="Oil"); WOOD=dict(material="Wood")
def save(n,parts,w,h):
    p=R/f"art/mock/{n}@2x.png"; p.write_bytes(sr.draw(parts,w,h).png())
def flat(pts,c): return poly(pts,colour=c,seam=False)
def flame(x,y,s=1.0):  # root at x,y
    def f(k,c,dy=0): return poly([(x-2.6*k*s,y-2.4*k*s+dy),(x-3.0*k*s,y-5*k*s+dy),(x-.8*k*s,y-9*k*s+dy),(x+.4*k*s,y-13*k*s+dy),(x+2.0*k*s,y-8*k*s+dy),(x+3.0*k*s,y-4.6*k*s+dy),(x+2.2*k*s,y-1.6*k*s+dy),(x,y-.2*k*s+dy)],colour=c,seam=False)
    return [f(1.0,P["Fire"][1]),f(.78,P["Fire"][2]),f(.5,P["Spark"][2],-.3)]
def wick(x,y,lit,s=1.0): return [rod((x,y),(x+.3,y-3*s),.55,colour=OUTLINE,seam=False)]+(flame(x+.2,y-1.6*s,s) if lit else [ball((x+.4,y-3*s),.8,.8,colour=P["Fire"][1],seam=False)])
def column(x,top,foot,r,lit,seed,s=1.0):
    o=[ball((x,foot),r*1.75,r*.62,surface="pores",seed=seed,**WAX), box(x-r,top+1.5,x+r,foot,corner=1,bevel=r*.42,surface="worn",seed=seed,**WAX)]
    # drips down the side
    for k,(dx,l) in enumerate([(-.86,.62),(-.42,.3),(.18,.48),(.66,.8),(.95,.4)]):
        o.append(rod((x+dx*r,top+2),(x+dx*r*1.06,top+2+(foot-top)*l),1.25*s,1.8*s,seed=seed+k,**WAX))
    o+=[ball((x,top+2),r*1.1,r*.42,**WAX), ball((x,top+1.8),r*.66,r*.2,material="Skin" if lit else "Bone",seam=False,colour=P["Fire"][2] if lit else P["Bone"][0])]
    return o+wick(x,top+2,lit,s)
def tall(lit): return [box(3.5,63,28.5,69,corner=1,bevel=1,surface="worn",seed=2,**IRON)]+column(16,21,64,7.6,lit,3,1.25)
def fat(lit): return column(20,20,42,12.5,lit,7,1.3)
def trio(lit): return column(9,20,34,4.4,lit,11,.9)+column(27,17,34,4.8,lit,13,.9)+column(18,24,38,5.4,lit,17,.95)
def shelf():
    o=[box(2,4,62,56,corner=1,bevel=1.2,surface="board",seed=1,**WOOD),box(5,7,59,53,colour=P["Wood"][0],seam=False)]
    for r,y in enumerate((22,38,53)):
        for k in range(8):
            x=8.5+k*6.8; h=[9,12,7,11,8,12,10,6][(k*3+r*5)%8]
            if (k+r*3)%7==5: continue
            o+=[rod((x,y-h),(x,y),1.9,**WAX),rod((x,y-h-1.6),(x,y-h),.4,colour=OUTLINE,seam=False)]
        o.append(box(3,y,61,y+2.6,bevel=.7,surface="board",seed=r+4,**WOOD))
    return o
def stub(): return [ball((14,14),12,4.4,surface="pores",seed=4,**WAX),ball((18,11),5,3.4,**WAX),rod((18,9),(18.6,6),.5,colour=OUTLINE,seam=False)]
def chandelier():
    o=[ring((32,20),26,22.6,surface="worn",seed=3,**IRON),ring((32,20),7,4,**IRON)]
    for k in range(6):
        a=k*math.tau/6+.3; c=(32+24*math.cos(a),20+13*math.sin(a))
        o+=[rod((32+5*math.cos(a),20+5*math.sin(a)),(32+23*math.cos(a),20+16*math.sin(a)),1,**IRON)]
    for k in range(6):
        a=k*math.tau/6+.3; x,y=32+24.4*math.cos(a),20+17*math.sin(a)
        o+=[rod((x,y-5),(x,y+1),2.1,**WAX),ball((x,y+1.6),3.4,1.6,**IRON)]
    return o
# --- strays
def taper(): return [poly([(12.8,44),(17.2,44),(15.2,50)],bevel=.5,**WOOD),rod((15.4,28),(15,45),2,1.8,surface="grain",seed=3,**WOOD),box(10,26,21,29.4,corner=1,**BRASS),
   box(8.4,13,22.4,27,corner=1.4,bevel=2.6,surface="worn",seed=5,**WAX),rod((9.4,14),(9.2,24),1.2,1.7,**WAX),rod((21.4,14),(21.7,21),1.2,1.7,**WAX),ball((15.4,13.4),7.6,2.8,**WAX)]+wick(15.4,13.4,True,.85)
def douser(): return [poly([(13.4,40),(17.6,40),(15.6,46)],bevel=.5,**WOOD),rod((15.6,24),(15.4,41),1.9,1.7,surface="grain",seed=3,**WOOD),
   poly([(6,23),(11,11),(14,6),(17,6),(20,11),(25,23)],bevel=1.8,surface="worn",**BRASS),ring((15.5,4),2.8,1.3,**BRASS),box(4.6,21.4,26.4,25,corner=1.3,**BRASS),ball((15.5,26),9,3.4,colour=OUTLINE,seam=False)]
def pail(): return [poly([(13.4,42),(18.6,42),(16,48)],bevel=.5,**WOOD),rod((16,28),(16,43),2,1.8,surface="grain",seed=3,**WOOD),poly([(5,12),(27,12),(24,30),(8,30)],bevel=1.4,surface="board",seed=5,**WOOD),
   box(4.6,16,27.4,18.4,**IRON),box(6.4,25.6,25.6,28,**IRON),ball((16,12),11.6,3.8,**WAX),rod((8,13),(7.6,20),1.5,2,**WAX),rod((23.4,13),(23.8,24),1.4,2,**WAX)]
# --- the Snuffer 96x132
def snuffer(gold=False):
    B=dict(material="Spark" if False else "Oil")
    o=[poly([(45,122),(53,122),(49.5,131)],bevel=.8,**IRON),rod((48.6,62),(49,123),3.1,2.8,surface="worn",seed=2,**IRON)]
    for y in (84,104): o+=[box(44.4,y,53.6,y+3.4,corner=1,bevel=.8,**B)]
    # the hook at the top that holds the bell
    pts=[(48.6,64),(48,40),(44,20),(50,8),(62,6),(68,13),(64,19)]
    # the bell: a tall cone like a nightcap
    bell=[(14,76),(18,62),(25,46),(33,31),(41,20),(48,14.5),(55,20),(63,31),(71,46),(78,62),(82,76)]
    o+=[ball((48,77),33,12,colour=OUTLINE,seam=False),poly(bell,bevel=3.4,surface="worn",seed=4,**B)]
    o+=[rod((24,58),(34,34),1.2,.7,colour=P["Oil"][2],seam=False)]
    o+=[rod((27,48),(69,48),1.5,**B),rod((36,30),(60,30),1.2,**B)]
    # a dent and soot
    o+=[poly([(62,54),(68,57),(66,64),(60,61)],colour=P["Oil"][0],seam=False)]
    o+=[ball((48,78),35.5,11,**B),ball((48,79.6),31,8.4,colour=OUTLINE,seam=False)]
    o+=[ring((48,10),6,3.4,**B)]
    # a rag tied at the neck: a nightcap's tassel
    o+=[rod((53,8),(66,14),1.6,1.3,surface="wrap",**WAX),rod((66,14),(72,26),1.3,1.1,surface="wrap",**WAX),ball((72.6,29),3.6,3.8,surface="strands",**WAX)]
    return o
# --- the glass store
def mirror(kind):
    o=[box(6,64,34,69,corner=1.4,bevel=1,**WOOD)]
    fr=dict(material="Wood",surface="grain")
    o+=[ball((20,36),18,32,lean=.4,surface="grain",seed=3,**WOOD),ball((20,36),15.4,29,colour=OUTLINE,seam=False),ball((20,36),14.6,28.2,colour=P["Ice"][0],seam=False)]
    g=P["Ice"]; 
    def clip(p): 
        t=p.test; p.test=lambda x,y: t(x,y) if ((x-20)/14.2)**2+((y-36)/27.6)**2<1 else None; return p
    o+=[clip(flat([(4,40),(30,4),(36,12),(8,56)],"#8fb4c4")),clip(flat([(14,62),(34,30),(35,36),(20,64)],"#5b93a4")),clip(flat([(6,30),(22,8),(25,10),(7,36)],P["Bone"][2]))]
    if kind==1:
        for l in ([(20,36),(10,20)],[(20,36),(31,26)],[(20,36),(14,54)],[(20,36),(29,52)],[(20,36),(5,38)]): o.append(rod(l[0],l[1],.45,colour=OUTLINE,seam=False))
    o+=[ball((20,4.6),4.4,3.6,**WOOD)]
    return o
def bigmirror():
    o=[box(2,6,78,66,corner=1.5,bevel=2.2,surface="board",seed=2,**WOOD),box(6,10,74,60,colour=OUTLINE),box(6.8,10.8,73.2,59.2,colour=P["Ice"][0],seam=False)]
    o+=[flat([(6.8,44),(40,10.8),(56,10.8),(8,59)],"#8fb4c4"),flat([(34,59.2),(73.2,20),(73.2,30),(44,59.2)],"#5b93a4"),flat([(6.8,30),(26,10.8),(31,10.8),(6.8,36)],P["Bone"][2]),box(10,64,16,70,**WOOD),box(64,64,70,70,**WOOD)]
    return o
def shards():
    o=[]
    for x,y,s in((8,12,5),(18,17,4),(27,10,6),(37,15,4),(22,7,3)): o.append(poly([(x-s*.7,y+s*.4),(x-s*.1,y-s*.8),(x+s*.8,y+s*.1),(x+s*.1,y+s*.6)],bevel=.4,material="Ice",glint=True))
    return o
def dome():
    return [box(6,40,34,46,corner=1.4,bevel=1,surface="board",**WOOD),ball((20,24),13.6,19,colour="#5b93a4"),ball((20,25),12.4,17.6,colour=P["Ice"][0],seam=False),box(7,30,33,41,colour=P["Ice"][0],seam=False),poly([(13,40),(17,24),(20,14),(24,26),(27,40)],bevel=1,**WAX),flat([(10,24),(14,12),(16,12),(12,28)],P["Bone"][2]),ball((20,4.6),2.4,2.4,**BRASS)]
# --- the compost
def shroom(k):
    if k==0:
        o=[rod((32,34),(30,66),6.4,8.4,surface="pores",seed=4,**WAX),ball((30,67),11,4,surface="pores",seed=4,**WAX),ball((32,28),29,19,lean=1,material="Fire"),ball((32,38),25,5.6,colour=P["Bone"][0],seam=False)]
        cap=o[2]; t=cap.test; cap.test=lambda x,y: t(x,y) if y<38 else None
        for x,y,r in((20,20,4),(35,15,5),(47,24,3.6),(30,29,3),(13,29,2.6),(52,32,2)): o.append(ball((x,y),r,r*.8,**WAX))
        return o
    o=[]
    for x,y,r in((9,24,6.4),(24,19,8.6),(35,27,5.4)):
        c=ball((x,y),r,r*.8,lean=1,material="Spark"); t=c.test; c.test=lambda a,b,t=t,y=y: t(a,b) if b<y+1.6 else None
        o+=[rod((x,y),(x+.4,36),1.7,2.4,**WAX),c,ball((x,y+1.6),r*.86,1.5,colour=P["Bone"][0],seam=False)]
    return o
def thicket():
    import random
    r=random.Random(5); o=[]
    for k in range(9):
        x0=4+k*5; prev=(x0,39); a=-math.pi/2+r.uniform(-.7,.7)
        for i in range(7):
            q=(min(46,max(2,prev[0]+4.4*math.cos(a))),max(4,prev[1]+4.4*math.sin(a))); a+=r.uniform(-.6,.6)
            o.append(rod(prev,q,2-i*.14,1.9-i*.14,surface="grain",material="Wood")); prev=q
            if i%2: o.append(poly([(q[0]-1.4,q[1]+.6),(q[0]+r.choice((-3.4,3.4)),q[1]-2.6),(q[0]+1.4,q[1]+.6)],bevel=.3,material="Bone"))
    for k in range(26): o.append(ball((r.uniform(5,43),r.uniform(5,34)),3.6,2.5,lean=1,material="Leaf",surface="vein"))
    return o
def core(): return [ball((17,38),11,5,surface="pores",material="Skin"),poly([(6,9),(28,9),(21,18),(20,28),(27,39),(7,39),(13,28),(12,18)],bevel=1.6,surface="pores",seed=6,material="Skin"),ball((17,8),12,4.6,material="Fire"),ball((17,39.6),11.6,4.4,material="Fire"),rod((17,6),(20,0.8),1.1,**WOOD),ball((15.4,23),1.5,2.4,colour=P["Wood"][0],seam=False),ball((18.8,26),1.4,2.2,colour=P["Wood"][0],seam=False)]
def egg(): return [poly([(4,16),(7,11),(10,15),(14,9),(18,14),(23,8),(26,14),(31,11),(33,17),(32,26),(26,32),(18,34),(10,32),(5,26)],bevel=2.4,surface="pores",seed=3,**WAX),ball((18,17),12,3,colour=P["Bone"][0],seam=False)]
def leaf(): return [ball((26,14),24,11,material="Leaf",surface="streak"),rod((3,17),(48,11),1.2,.6,colour=P["Leaf"][2],seam=False)]+[rod((12+i*8,15.6-i*.9),(17+i*8,7+i*.4),.6,.3,colour=P["Leaf"][2],seam=False) for i in range(4)]+[rod((14+i*8,15.6-i*.9),(20+i*7,22-i*.6),.6,.3,colour=P["Leaf"][2],seam=False) for i in range(4)]
for n,f,w,h in(("tall",tall,32,72),("fat",fat,40,48),("trio",trio,36,42)):
    save(n+"_out",f(False),w,h); save(n+"_lit",f(True),w,h)
save("shelf",shelf(),64,58);save("stub",stub(),28,20);save("chandelier",chandelier(),64,50)
save("taper",taper(),32,52);save("douser",douser(),32,48);save("pail",pail(),32,50);save("snuffer",snuffer(),96,132)
save("mirror0",mirror(0),40,72);save("mirror1",mirror(1),40,72);save("bigmirror",bigmirror(),80,72);save("shards",shards(),44,24);save("dome",dome(),40,48)
save("shroom0",shroom(0),64,72);save("shroom1",shroom(1),44,40);save("thicket",thicket(),48,42);save("core",core(),34,46);save("egg",egg(),36,36);save("leaf",leaf(),52,28)
