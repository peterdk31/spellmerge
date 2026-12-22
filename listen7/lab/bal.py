import numpy as np,subprocess,json
def rd(p): return np.frombuffer(subprocess.run(["ffmpeg","-v","error","-i",p,"-f","f32le","-ac","2","-ar","44100","-"],capture_output=True).stdout,np.float32).reshape(-1,2).astype(float)
R='/home/user/spellmerge/audio/music/boss_broom/'
bar=3*60/138*44100; lv=lambda x:20*np.log10(np.sqrt((x**2).mean())+1e-9)
def tab(b,f,form,g=0):
    at=0
    for n,k in form: s=slice(int(at*bar),int((at+k)*bar)); at+=k; print(n.ljust(7),f"base {lv(b[s])+g:6.1f} layer {lv(f[s])+g:6.1f} diff {lv(f[s])-lv(b[s]):5.1f} together over base {lv(b[s]+f[s])-lv(b[s]):4.1f}")
B={"stamp":2,"tune":8,"answer":8,"climb":8,"close":4,"hush":8,"gather":4,"storm":8}
if __name__=="__main__":
  print("approved"); tab(np.load("m6_broom_base.npy").astype(float),np.load("m6_broom_a.npy")*10**(-5.8/20),[(k,B[k]) for k in ("stamp","tune","answer","climb","close")],-24)
  print("baked"); tab(rd(R+"boss_broom.ogg"),rd(R+"boss_broom_fire.ogg"),[(k,B[k]) for k in "stamp tune answer climb close hush gather storm climb close".split()])
  h=rd('/home/user/spellmerge/audio/music/hub_island/hub_island.ogg'); print("hub",len(h)/44100,[round(lv(p)) for p in np.array_split(h,20)])
