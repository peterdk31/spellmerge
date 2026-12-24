import sys; sys.path.insert(0,'/tmp/claude-0/s/972930697463/scratchpad/foes/tools')
import importlib, staff_art, sprite_rules as sr, numpy as np, os
from sprite_rules import rod,ball,box,poly,ring
D=8; sr.DETAIL=D
def own():
    W=dict(material='Wood',surface='grain') 
    try: rod((0,0),(1,1),1,1,**W)
    except Exception: W=dict(material='Wood')
    A=dict(material='Arc');F=dict(material='Fire')
    return {
    'splinter':[rod((14,14),(9,-3),1.9,1.1,**W),rod((17,13),(22,1),1.8,.9,**W),poly([(13,9),(14.6,4),(16,9),(17.4,5.4),(18.6,10)],material='Skin'),rod((16,12),(16,34),2.9,2.3,**W),rod((17.6,24),(22.5,21),.8,.5,**W),rod((20.5,22.2),(22.6,24.6),.6,.4,**W),box(12.9,28,19.1,29.6,**W),box(12.9,31.6,19.1,33.2,**W),poly([(14,34),(18,34),(16,38.5)],material='Bone')],
    'fork':[rod((9,9),(8.6,-2),1.7,1.5,**W),rod((23,9),(23.4,-2),1.7,1.5,**W),poly([(6.9,-3),(10.4,-3),(8.6,-9)],**A),poly([(21.6,-3),(25.1,-3),(23.4,-9)],**A),box(6.6,-3.4,10.7,-1.8,**A),box(21.4,-3.4,25.5,-1.8,**A),rod((9,9),(14.6,13.6),1.9,2.4,**W),rod((23,9),(17.4,13.6),1.9,2.4,**W),ball((16,12.6),6,4.3,**W),rod((16,16),(16,33),1.9,1.9,**W),box(13.2,20.4,18.8,22,**A),box(13.2,29,18.8,30.6,**A),poly([(14.6,33),(18,33),(16.6,35),(18.2,35),(15.4,39.6),(16,36.4),(14.4,36.4)],**A)],
    'torch':[poly([(10,3),(12,-3),(13.4,-.4),(16,-8.5),(18.2,-1),(20,-4),(22,3)],**F),poly([(13,3),(16,-4),(19,3)],material='Spark'),box(9.2,2,22.8,4.6,material='Oil'),poly([(10.4,4.6),(21.6,4.6),(20,12),(17.6,15),(14.4,15),(12,12)],material='Oil'),rod((16,15),(16,33),1.8,1.8,**W),box(13.4,15,18.6,16.6,**F),box(13.4,20.6,18.6,22,**W),box(13.4,26.6,18.6,28,**W),poly([(14.2,33),(17.8,33),(16,38)],material='Bone')],
    'cudgel':[rod((16,14),(16,33),2.6,2.4,**W),box(12.8,24,19.2,25.6,**W),box(12.8,28,19.2,29.6,**W),ball((16,35),3,3.4,material='Stone'),box(8.6,-3,23.4,12.4,corner=6,material='Stone'),box(10.6,-.6,21.4,11.4,corner=4,material='Stone'),box(7.6,11.4,24.4,14.4,**W)]}
EY={'splinter':(16,14.5,'fire'),'fork':(16,12.4,'arc'),'torch':(16,8.4,'fire'),'cudgel':(16,7.6,'spark')}
def art(name):
    f=f'cache_{name}.npz'
    if os.path.exists(f): z=np.load(f); return z['c'],z['m']
    if name in EY: parts=own()[name]
    else: parts=[s for q in importlib.import_module('enemy_parts.'+name).PARTS.values() for s in q.shapes]
    cv=sr.draw([sr.moved(s,12,14) for s in parts],56,56,outline=False)
    c=np.zeros((cv.height,cv.width,3)); m=np.zeros((cv.height,cv.width),bool)
    for y,row in enumerate(cv.pixels):
        for x,k in enumerate(row):
            if k: m[y,x]=1; c[y,x]=[int(k[i:i+2],16)/255 for i in(1,3,5)]
    np.savez(f,c=c,m=m); return c,m
ALL=['bone_husk','bone_scepter','crypt_mite','spitter','rime_crook','splinter','fork','torch','cudgel']
if __name__=='__main__':
    from PIL import Image
    o=np.full((448,448*len(ALL),3),.22)
    for i,n in enumerate(ALL):
        c,m=art(n); o[:,i*448:(i+1)*448][m]=c[m]
    for i in range(len(ALL)): o[::80,i*448:(i+1)*448]=.4; 
    Image.fromarray((o*255).astype('u1')).resize((1800,200)).save('foes.png')
