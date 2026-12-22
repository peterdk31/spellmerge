import sys; sys.path.insert(0,'tools')
from mock_art import *
W=dict(material="Wood",surface="grain"); BB=dict(material="Bone",surface="pores")
def hd():
    # a ring head with a piece knocked out of its side: plainly a ring that broke
    return [Part(lambda x,y,r=ring((16,15),11,6.6):None if (x>19 and 6<y<15) else r.test(x,y),seed=3,**BB), rod((16,25),(16,33),2.6,seed=4,**W), box(12.6,24,19.4,28,corner=.8,material="Bone",surface="wrap")]
save("art/mock/sp_head@2x.png",hd()+[poly([(13.4,32),(14.4,36),(15.6,33.4),(17,37),(18.6,32)],bevel=.4,seam=False,**W)],32,40)
def seg(l,s): return [rod((8,6),(8,l),2.5,seed=s,**W),poly([(5.6,7),(6.4,2),(7.6,5),(8.8,1),(10.4,7)],bevel=.4,seam=False,**W),poly([(5.6,l-1),(6.6,l+4),(8,l+1),(9.2,l+5),(10.4,l-1)],bevel=.4,seam=False,**W)]
save("art/mock/sp_up@2x.png",seg(22,5),16,32); save("art/mock/sp_low@2x.png",seg(18,6),16,32)
save("art/mock/sp_foot@2x.png",[rod((8,5),(8,12),2.4,seed=7,**W),poly([(5.6,6),(7,1),(8.4,4),(10.4,2),(10.4,6)],bevel=.4,seam=False,**W),poly([(5,12),(11,12),(8,22)],bevel=.7,**ST)],16,24)
