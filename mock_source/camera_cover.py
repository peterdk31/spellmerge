# today's camera: the picture is centred on the wizard (or the middle of the wizards' box), 640x360. HUD in world px at zoom 1.
import numpy as np
BAR=(190,0,450,24); PAN=[(0,0,138,56),(502,0,640,56),(0,304,138,360),(502,304,640,360)]
def run(name,W,H,south,top,bot,half,face,heart,panels):
    # boss feet at x=W/2, south px above the floor's south edge
    bx,by=W/2,H-south; hid=[];f=[];g=[];worst=0
    for wx in np.arange(4,W,8):
        for wy in np.arange(4,H,8):
            ox,oy=320-wx,180-wy
            xs=np.arange(-half,half,2)+1; ys=np.arange(-top,-bot,2)+1
            X,Y=np.meshgrid(bx+xs+ox,by+ys+oy)
            def cov(X,Y):
                h=(X<0)|(X>640)|(Y<0)|(Y>360)
                for a,b,c,d in [BAR]+PAN[:panels]: h|=(X>a)&(X<c)&(Y>b)&(Y<d)
                return h
            s=cov(X,Y).mean(); hid.append(s)
            f.append(cov(np.array([bx+ox-8,bx+ox+8]),np.array([by-face-8+oy,by-face+8+oy])).any())
            g.append(cov(np.array([bx+ox-8.,bx+ox+8]),np.array([by-heart-8+oy,by-heart+8+oy])).any())
    hid=np.array(hid)
    print(f"{name:34s} panels {panels}: nothing hidden from {100*(hid==0).mean():.0f}% of places, over half from {100*(hid>.5).mean():.0f}%, worst {100*hid.max():.0f}% | face covered {100*np.mean(f):.0f}% heart covered {100*np.mean(g):.0f}%")
for p in (1,4):
    run("old: 704x384 middle, 116 tall",704,384,192,124,8,30,98,60,p)
    run("704x384 lower, 64 from south",704,384,64,95,8,28,77,42,p)
    run("608x288, 64 from south, 87 tall",608,288,64,95,8,28,77,42,p)
    run("560x288, 64 from south, 87 tall",560,288,64,95,8,28,77,42,p)
