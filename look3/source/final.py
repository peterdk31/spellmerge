
from PIL import Image
N={'A':'a_giant','B':'b_storm','C':'c_cockerel'}
for w in N:
    for st in ('calm','charged','daze'):
        im=Image.open(f't_{w}_{st}.png'); n=f"{N[w]}_{'dazed' if st=='daze' else st}"; im.save(f'final/{n}.png',optimize=True)
        c=im.crop((340,170,860,560)); c.resize((c.width*3,c.height*3),0).quantize(256,dither=0).save(f'final/{n}_3x.png',optimize=True)
