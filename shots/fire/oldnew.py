import sys,subprocess;S='/tmp/claude-0/s/365914498886/scratchpad';sys.path.insert(0,'tools');sys.path.insert(0,S)
import numpy as np, tempfile, os
from pathlib import Path
from takes import files,R
from acoustic import analyse,meter
import glob
def old(i):
    d=str(Path([p for p in glob.glob(f'**/{i}.sound.json',recursive=True)][0]).parent)
    n=subprocess.run(['git','ls-tree','-r','--name-only','origin/main',d],capture_output=True,text=True).stdout.split()
    out=[]
    for f in sorted(x for x in n if x.endswith('.ogg')):
        t=Path(S)/'o.ogg';t.write_bytes(subprocess.run(['git','show',f'origin/main:{f}'],capture_output=True).stdout);out.append(analyse.read(t))
    return out
parts=[];at=0.
def add(x):
    global at;parts.append(x);at+=len(x)/R
def held(h):
    n=int(5*R);x=np.tile(h,3)[:n].copy();k=int(.2*R);x[:k]*=np.linspace(0,1,k);x[-k:]*=np.linspace(1,0,k);return x
for i in('fire_chime','broom_burning','broom_ignite','snuffer_smoulders','reaction_flare','reaction_kindle','reaction_thaw','reaction_overload','reaction_douse'):
    line=i; a,b=old(i),files(i); ref=(meter.integrated if len(a)==1 else meter.momentary_max)
    lift=10**((-20-np.mean([ref(np.tile(v,2) if len(a)==1 else v) for v in a]))/20) # one lift for both, so new keeps its level against old
    for name,vs in(('old',a),('new',b)):
        line+=f'  {name} {int(at//60)}:{at%60:04.1f}'
        for v in ([held(vs[0])] if len(vs)==1 else vs[:2]): add(v*lift);add(np.zeros(int(.35*R)))
        add(np.zeros(int(.3*R)))
    add(np.zeros(int(.6*R)));print(line)
x=np.concatenate(parts);pk=meter.true_peak(x);print('peak %.1f'%pk,'secs %.1f'%(len(x)/R));g=min(1,10**((-1.5-pk)/20));x*=g
subprocess.run(['ffmpeg','-v','error','-y','-f','s16le','-ar','44100','-ac','1','-i','-','-c:a','libvorbis','-q:a','5',S+'/out/old_then_new.ogg'],input=(x*32767).astype('<i2').tobytes(),check=True)
