import sys; from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import mock_art3 as A
from mock_art3 import *
from PIL import Image
import inspect
LEAF=dict(material="Leaf")
th=[f for n,f in vars(A).items() if n=="thicket"]
print("thicket fn",th)
def young(): 
    o=[]
    for x,h in((8,8),(16,13),(24,9),(32,12),(38,7)): o+=[rod((x,26),(x+1,26-h),1,**LEAF),ball((x-2,24-h),3.2,2,surface="vein",**LEAF),ball((x+4,25-h),3.2,2,surface="vein",**LEAF)]
    return o
def fire(): return flame(9,28,1.3)+flame(22,24,1.7)+flame(35,28,1.3)+flame(15,34,1.1)+flame(29,34,1.1)
def wizard(): # robed, seen from the front
    G=dict(material="Spark")
    return [poly([(12,28),(32,28),(38,66),(6,66)],bevel=2.4,surface="strands",material="Water"),box(20,30,24,66,material="Spark"),rod((12,31),(3,46),4,4.6,material="Water"),rod((32,31),(41,42),4,4.6,material="Water"),ball((2.6,49),2.4,2.4,material="Skin"),ball((42,45),2.4,2.4,material="Skin"),ball((22,22),7.4,7,material="Skin"),poly([(14,23),(30,23),(28,36),(22,44),(16,36)],bevel=1.4,surface="strands",material="Bone"),box(18,19.4,19.8,22,colour=OUTLINE,seam=False),box(24.2,19.4,26,22,colour=OUTLINE,seam=False),ball((22,16),16,3.8,**G),poly([(13,15),(20,-1),(25,1),(31,15)],bevel=2,**G),box(13.6,12,30.4,14.6,material="Fire")]
def fav(): # the Favourite, large
    G=dict(material="Spark")
    o=[rod((20,40),(20,112),4.2,3.4,**G),ball((20,113),4.2,3.6,material="Bone")]
    for y in(48,66,84,100): o.append(box(14.6,y,25.4,y+4,material="Bone"))
    return o+[poly([(20,1),(31,16),(27,34),(20,41),(13,34),(9,16)],bevel=2.6,material="Bone"),poly([(20,6),(24,17),(20,33),(16,17)],colour=P["Ice"][3] if len(P["Ice"])>3 else P["Ice"][2],seam=False),poly([(9,42),(13,33),(16,42)],**G),poly([(31,42),(27,33),(24,42)],**G)]
save("young",young(),44,30); save("fire",fire(),44,38); save("wizard",wizard(),46,70); save("fav",fav(),40,120)
t=Image.open("art/mock/thicket@2x.png").convert("RGBA"); f=Image.open("art/mock/fire@2x.png").convert("RGBA")
b=Image.new("RGBA",t.size); b.paste(t,(0,0),t); b.paste(f,((t.width-f.width)//2,t.height-f.height-4),f); b.save("art/mock/thicket_burn@2x.png"); print(t.size)
# canopy shade & light: leaf shadows on the jungle floor
