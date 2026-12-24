from lib import *; import giant,storm,cock; from PIL import ImageFont
D='../ref3/'; a=Image.open(D+'1_all_bosses_now.png').convert('RGB'); b=Image.open(D+'2_all_bosses_now_silhouettes.png').convert('RGB'); F=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',13); f2=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',11)
N=dict(A=(giant,'A: the giant'),B=(storm,'B: the storm wears it'),C=(cock,'C: the cockerel'))
def trim(r,k): ys,xs=np.where(k); s=np.s_[ys.min():ys.max()+1,xs.min():xs.max()+1]; return r[s],k[s]
cut={(w,st):trim(*N[w][0].draw(st)[:2]) for w in N for st in ('calm','charged','daze')}
for w in N:
    for st in ('calm','charged','daze'): k=cut[w,st][1]; print(w,st,'%.0f x %.0f units'%(k.shape[0]/2,k.shape[1]/2))
def ext(im,items,black):
    base=np.asarray(im,float); wide=sum(cut[i][1].shape[1]+46 for i in items)+20; top=60; o=np.zeros((base.shape[0]+top,base.shape[1]+wide,3)); o[top:]=np.concatenate([base,np.repeat(base[:,-2:-1],wide,1)],1); o[:top]=base[4,-2]
    x=base.shape[1]+10; lab=[]
    for i in items: r,k=cut[i]; over(o,np.zeros_like(r)+hexc('14121f') if black else r,k,x,top+377-k.shape[0]); lab.append((x+k.shape[1]/2,i,k)); x+=k.shape[1]+46
    im=Image.fromarray(np.clip(o,0,255).astype(np.uint8)); d=ImageDraw.Draw(im)
    for c,(w,st),k in lab: d.text((c,top+420),N[w][1],font=F,fill=(240,240,244),anchor='mm'); d.text((c,top+440),{'daze':'dazed'}.get(st,st)+', %d units'%(k.shape[0]/2),font=f2,fill=(160,156,180),anchor='mm')
    return im
def states(black):
    bg=hexc('cdcad6') if black else hexc('3b384c'); o=np.zeros((1080,1300,3))+bg; lab=[]
    for j,w in enumerate(N):
        for i,st in enumerate(('calm','charged','daze')): r,k=cut[w,st]; c=230+i*420; over(o,np.zeros_like(r)+hexc('14121f') if black else r,k,c-k.shape[1]//2,(j+1)*352-32-k.shape[0]); lab.append((c,(j+1)*352-14,N[w][1]+', '+{'daze':'dazed'}.get(st,st)))
    im=Image.fromarray(np.clip(o,0,255).astype(np.uint8)); d=ImageDraw.Draw(im)
    for x,y,t in lab: d.text((x,y),t,font=F,fill=(20,18,31) if black else (240,240,244),anchor='mm')
    return im
import os; os.makedirs('final',exist_ok=True); I=[(w,'calm') for w in N]
ext(a,I,0).save('final/1_in_the_row.png',optimize=True); ext(b,I,1).save('final/2_in_the_row_black.png',optimize=True); states(0).save('final/3_calm_charged_dazed.png',optimize=True); states(1).save('final/4_calm_charged_dazed_black.png',optimize=True)
