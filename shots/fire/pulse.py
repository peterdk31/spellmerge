import sys,pickle;sys.path.insert(0,'tools');sys.path.insert(0,'/tmp/claude-0/s/365914498886/scratchpad')
import numpy as np
from takes import band,R,S
def pulse(h):
    x=band(h,150,8000);e=np.sqrt(np.convolve(x*x,np.ones(441)/441,'same')[::220]);e=np.log(e+1e-6);e-=e.mean()
    n=len(e);F=np.fft.rfft(e);a=np.fft.irfft(abs(F)**2,n);a/=a[0]
    z=int(np.argmax(a<0.0)); lag=np.arange(z,int(2*R/220)); i=lag[a[lag].argmax()]; return a[i],R/220/i
a=pickle.load(open(S/'all.pkl','rb'))
for t in a: print(t,'autocorr peak %.2f at %.1f/s'%pulse(a[t]['fire_hum'][0]))
t=np.arange(8*R)/R;print('control, 5/s pulse %.2f at %.1f'%pulse(np.random.RandomState(1).normal(size=8*R)*(1+.8*np.sin(2*np.pi*5*t))))
