s=open('tools/mock_build.py').read()
i=s.index('def room(id_,size'); j=s.index('A=shape(')
import json, re, shutil, subprocess, sys
from pathlib import Path
R=Path(".")
STAND=eval(re.search(r'^STAND=(.*(?:\n(?!\w).*)*)',s,re.M).group(1)) if re.search(r'^STAND=',s,re.M) else None
exec(s[i:j])
A=shape([672,352],[[632,160,672,224],[0,160,40,224],[288,0,376,40]],[[500,320,18],[120,320,18]],
 [area("earth",[336,232],[150,66],6),area("earth",[110,120],[56,28],3),area("earth",[556,250],[58,28],4)],21)
tA=[(0,200,118),(1,464,118),(2,148,206),(0,516,206),(1,240,170),(2,424,170),(0,226,296),(1,438,296)]
dA=[("tree",92,88),("fence0",168,54),("fence0",200,54),("fence1",232,54),("fence0",432,54),("fence1",464,54),("fence0",496,54),("lantern",262,70),("lantern",402,70),("lantern",60,260),("lantern",604,268),
 ("grave",112,126),("grave",556,252),("stuck0",70,200),("stuck1",590,176),("stuck2",176,268),("stuck0",486,266),("stuck1",336,96),("stuck2",96,288),("stuck0",560,120),("lying0",300,132),("lying1",392,214),("lying0",560,304),("lying1",128,246),("stub",372,120),("stub",270,226)]
room("yard_low",[672,352],"boss",A,tA,dA,[(284,284),(316,284),(348,284),(380,284)],[(336,256),(96,130),(590,100),(96,250),(590,220)],[("East",640,192,1),("West",32,192,3),("North",320,32,0)],0.62)
