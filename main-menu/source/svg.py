import re,sys
from PIL import Image,ImageDraw
def load(p):
    t=open(p).read(); w,h=map(int,re.search(r'width="(\d+)" height="(\d+)"',t).groups())
    im=Image.new("RGBA",(w,h)); d=ImageDraw.Draw(im)
    for x,y,a,b,c in re.findall(r'<rect x="(\d+)" y="(\d+)" width="(\d+)" height="(\d+)" fill="(#\w+)"',t):
        x,y,a,b=int(x),int(y),int(a),int(b); d.rectangle([x,y,x+a-1,y+b-1],fill=c)
    return im
