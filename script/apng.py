import sys,glob,os,zlib,struct
import numpy as np
from PIL import Image
S='/tmp/claude-0/s/399432314058/scratchpad'; i=sys.argv[1]
fs=sorted(glob.glob(f'{S}/runs/{i}/data/godot/app_userdata/*/screenshots/{i}/*.png'))
os.makedirs(f'{S}/out',exist_ok=True); out=f'{S}/out/{i}_clip.png'
CROP=tuple(map(int,sys.argv[2].split(','))) if len(sys.argv)>2 else (0,0,600,384)
im=[Image.open(f).convert('RGB').crop(CROP) for f in fs]; w,h=im[0].size
def chunk(t,d): return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d))
def build(step,cols,hold):
    pick=im[::step]; s=pick[::max(1,len(pick)//14)]
    # colours weighed by the root of how often they are seen, so small bright things keep theirs
    px=np.concatenate([np.asarray(x).reshape(-1,3) for x in s])>>2
    key=(px[:,0].astype(np.int32)<<12)|(px[:,1].astype(np.int32)<<6)|px[:,2]
    u,cnt=np.unique(key,return_counts=True); u=u[cnt>3]; cnt=cnt[cnt>3]
    col=np.stack([u>>12,(u>>6)&63,u&63],1)*4+2
    sat=(col.max(1)-col.min(1))/255.0
    rep=np.maximum(1,(cnt**0.5*(0.4+2*sat))).astype(int); flat=np.repeat(col,rep,0).astype(np.uint8)
    W=1024; H=len(flat)//W+1; pad=np.resize(flat,(W*H,3))
    pal=Image.fromarray(pad.reshape(H,W,3)).quantize(cols-1,method=Image.MEDIANCUT,kmeans=3,dither=0)
    p=(pal.getpalette()+[0]*768)[:3*(cols-1)]; T=cols-1
    held=None; seq=0; body=b''
    for n,x in enumerate(pick):
        a=np.asarray(x).astype(np.int16)
        q=np.asarray(x.quantize(palette=pal,dither=0)).copy()
        if held is None: held=a.copy(); cur=q.copy(); z=cur
        else:
            lit=np.maximum(a,held).max(2)>115; ch=np.abs(a-held).max(2)>np.where(lit,hold*0.6,hold); rows=(np.arange(h)[:,None]//20+n)%24==0; ch|=rows&(np.abs(a-held).max(2)>9)
            held[ch]=a[ch]; new=ch&(q!=cur); cur[new]=q[new]
            z=np.full_like(q,T); z[new]=q[new]
        raw=b''.join(b'\0'+z[y].tobytes() for y in range(h)); d=zlib.compress(raw,9)
        body+=chunk(b'fcTL',struct.pack('>IIIIIHHBB',seq,w,h,0,0,4*step,60,0,0 if n==0 else 1)); seq+=1
        if n==0: body+=chunk(b'IDAT',d)
        else: body+=chunk(b'fdAT',struct.pack('>I',seq)+d); seq+=1
    head=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,3,0,0,0))+chunk(b'acTL',struct.pack('>II',len(pick),0))
    head+=chunk(b'PLTE',bytes(p)+b'\0\0\0')+chunk(b'tRNS',b'\xff'*T+b'\0')
    return head+body+chunk(b'IEND',b'')
for c in ((1,128,12),(1,112,22),(1,96,28),(1,80,32),(1,64,36),(2,128,14),(2,112,20),(2,96,26),(2,80,30),(2,64,36)):
    b=build(*c); print(c,len(b))
    if len(b)<990000: open(out,'wb').write(b); break
o=Image.open(out); print(o.size,o.n_frames,o.info.get('loop')); o.seek(o.n_frames//2); o.convert('RGB').save(f'{S}/mid_{i}.png')
