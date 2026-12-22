# reachability of a wizard among rings/spiral: a set of cells which can still be safe at each time.
import numpy as np, sys
from math import *
N=8; LIFE=3.6; V=56.1; R=12+8; DT=0.05; CELL=4
def dist(t,even):
    u=min(t/LIFE,1.)
    if even: a,b=1.0,0.8; e=1.5
    else: a,b,e=2.2,0.2,1.5
    # v=b+(a-b)*(1-u)^e
    return V*LIFE*(b*u+(a-b)*(1-(1-u)**(e+1))/(e+1))
xs=np.arange(-300,301,CELL); X,Y=np.meshgrid(xs,xs); D=np.hypot(X,Y)
def run(even,every,T=16,walk=90,ways=N,burst=None,rest=0):
    ok=(D>60)&(D<=190); band=ok.copy()
    casts=[];t=0;k=0
    while t<T:
        casts.append((t,k*0.618*2*pi/ways)); k+=1; t+=every
        if burst and k%burst==0: t+=rest
    s=int(ceil(walk*DT/CELL*10))/10
    fr=[];carry=0
    for i in range(int(T/DT)):
        t=i*DT
        carry+=walk*DT
        while carry>=CELL:
            carry-=CELL
            g=ok.copy(); g[1:]|=ok[:-1]; g[:-1]|=ok[1:]; g[:,1:]|=ok[:,:-1]; g[:,:-1]|=ok[:,1:]; ok=g&band
        for c,a in casts:
            if 0<=t-c<LIFE:
                d=dist(t-c,even)
                for w in range(ways):
                    th=a+w*2*pi/ways
                    ok&=(X-d*cos(th))**2+(Y-d*sin(th))**2>R*R
        fr.append(ok.sum()/band.sum())
    return min(fr[80:]),np.mean(fr[80:])
for even in(True,False):
    for every in(2.4,1.2,0.8):
        for w in(90,54): print("even" if even else "default",every,"walk",w,"min/mean reachable share %.3f %.2f"%run(even,every,walk=w))
print([ (round(t,1),round(dist(t,False))) for t in np.arange(0,3.7,.6)])
print("--- with beams (px 240, half width 6+8), turning 10.8 deg/s")
def runb(every,angles,walk,T=26,dps=10.8,ways=8,bolts=True):
    ok=(D>45)&(D<=190); band=ok.copy(); TH=np.arctan2(Y,X)
    for a in angles: ok&=~((np.abs(D*np.sin(TH-radians(a)))<14)&(np.cos(TH-radians(a))>0))
    casts=[(k*every,k*0.618*2*pi/ways) for k in range(int(T/every)+1)] if bolts else []
    fr=[];carry=0
    for i in range(int(T/DT)):
        t=i*DT; carry+=walk*DT
        while carry>=CELL:
            carry-=CELL
            g=ok.copy(); g[1:]|=ok[:-1]; g[:-1]|=ok[1:]; g[:,1:]|=ok[:,:-1]; g[:,:-1]|=ok[:,1:]; ok=g&band
        for a0 in angles:
            a=radians(a0+dps*t); ok&=~((np.abs(D*np.sin(TH-a))<14)&(np.cos(TH-a)>0))
        for c,a in casts:
            if 0<=t-c<LIFE:
                d=dist(t-c,False)
                for w in range(ways):
                    th=a+w*2*pi/ways; ok&=(X-d*cos(th))**2+(Y-d*sin(th))**2>R*R
        fr.append(ok.sum()/band.sum())
    return "%.2f/%.2f"%(min(fr[80:]),np.mean(fr[80:]))
B={"2 mirror":[0,180],"8 nova":[45*k for k in range(8)],"6 mirror+plus_two":[-15,0,15,165,180,195]}
for n,b in B.items():
    for every in(2.4,1.2,0.8): print(n,every,"walk90",runb(every,b,90),"walk54",runb(every,b,54))
