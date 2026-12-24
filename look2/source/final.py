
import os; from PIL import Image
os.makedirs('final',exist_ok=True); N={'A':'a_giant','B':'b_storm','C':'c_cockerel'}
for w,st in (('A','calm'),('A','charged'),('B','calm'),('B','charged'),('B','daze'),('C','calm'),('C','charged')):
    im=Image.open(f't_{w}_{st}.png'); n=f"look2_{N[w]}_{'dazed' if st=='daze' else st}"; im.save(f'final/{n}.png',optimize=True)
    c=im.crop((236,64,846,604)); c=c.resize((c.width*3,c.height*3),0).quantize(256,dither=0); c.save(f'final/{n}_3x.png',optimize=True)
Image.open('t_roof.png').save('final/look2_the_roof.png',optimize=True); Image.open('t_sheet.png').save('final/look2_all_beside_todays_bosses.png',optimize=True)
