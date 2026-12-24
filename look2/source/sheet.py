from lib import *; import giant,storm,cock
from scene import player,HEAD
from PIL import ImageFont
ref=Image.open('../ref2/castaway-body/lineup.png').convert('RGB'); bg=np.array(ref.getpixel((5,300)),float)
def cutref(x0,x1,y0,y1):
    a=np.asarray(ref.crop((x0,y0,x1,y1)),float); im=ref.crop((x0,y0,x1,y1)).copy(); m=Image.new('L',(im.width+2,im.height+2),0)
    k=np.abs(a-bg).sum(-1)<14; f=Image.fromarray((k*255).astype(np.uint8)); 
    f=f.copy(); ImageDraw.floodfill(f,(0,0),128); f=np.asarray(f)!=128; return a,f
def trim(r,k): ys,xs=np.where(k); s=np.s_[ys.min():ys.max()+1,xs.min():xs.max()+1]; return r[s],k[s]
def notowel(r,k): k=k.copy(); k[340-110:,641-485:]=0; return r,k
br=trim(*cutref(150,320,185,400)); ca=trim(*notowel(*cutref(485,725,110,372)))
pl=np.zeros((96,96,3)); pk=HEAD[96*0:96,96*15:96*16,3]>128; pl=HEAD[0:96,96*15:96*16,:3]
A=trim(*giant.draw(0)[:2]); A1=trim(*giant.draw(1)[:2]); B=trim(*storm.draw('calm')); B1=trim(*storm.draw('charged')); C=trim(*cock.draw(0)[:2]); C1=trim(*cock.draw(1)[:2])
L=[('a player',trim(pl,pk)),('Old Broom',br),('Castaway',ca),('A calm',A),('A charged',A1),('B calm',B),('B charged',B1),('C calm',C),('C charged',C1)]
W0=sum(x[1][1].shape[1]+34 for x in L)+30; o=np.zeros((1130,W0,3))+hexc('2a3054'); o[:570]=hexc('39406b'); x=30; pos=[]
for n,(r,k) in L: over(o,r,k,x,540-k.shape[0]); over(o,np.zeros_like(r)+hexc('07070f'),k,x,1070-k.shape[0]); pos.append((n,x)); x+=k.shape[1]+34
im=Image.fromarray(np.clip(o,0,255).astype(np.uint8)); d=ImageDraw.Draw(im); F=ImageFont.load_default(18)
for n,x in pos: d.text((x,546),n,(230,232,240),font=F); d.text((x,1090),n,(230,232,240),font=F)
im.save('t_sheet.png',optimize=True); print(im.size,[k.shape for _,(r,k) in L])
