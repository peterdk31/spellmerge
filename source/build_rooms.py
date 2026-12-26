import os,re,shutil
from PIL import Image
R='/home/user/spellmerge/'; P=R+'content/props/'; C=R+'content/rooms/castle/'
A='/tmp/claude-0/s/220989068895/scratchpad/art/'
hc=open(P+'hall_candle/hall_candle.tres').read()
def candle_prop(id,art,foot,light_at,reach,strength,fw,fh=10,flames=False,tint=(1,.88,.7)):
    """foot: art px of the feet in the picture (x,y)"""
    d=P+id; os.makedirs(d,exist_ok=True)
    for l in('lit','out'): shutil.copy(A+f'{art}_{l}.png',d+f'/{"unlit" if l=="out" else "lit"}@2x.png')
    w,h=Image.open(d+'/lit@2x.png').size; off=((w/2-foot[0])/2,(h-foot[1])/2)
    s=hc.replace('res://content/props/hall_candle/hall_candle_states.tres','@S@').replace('res://content/props/hall_candle/flames@2x.png','@F@').replace('res://content/props/hall_candle/','res://content/props/%s/'%id).replace('@S@','res://content/props/hall_candle/hall_candle_states.tres').replace('@F@','res://content/props/hall_candle/flames@2x.png')
    s=s.replace('id = &"hall_candle"','id = &"%s"'%id).replace('[SubResource("lit_body"), SubResource("lit_flame")]','[SubResource("lit_body")]')
    s=re.sub(r'(blown = 7.0\ntexture = ExtResource\("(?:un)?lit_art"\))',r'\1\noffset = Vector2(%g, %g)'%off,s).replace('blown = 7.0\n','')
    s=s.replace('light_reach = 176.0','light_reach = %g'%reach).replace('light_strength = 0.85','light_strength = %g'%strength).replace('light_at = Vector2(0, -52)','light_at = Vector2(%g, %g)'%light_at).replace('Color(1, 0.79, 0.5, 1)','Color(%g, %g, %g, 1)'%tint)
    s=s.replace('at = Vector2(0, -54)','at = Vector2(%g, %g)'%light_at)
    s=re.sub(r'\nsize = Vector2\(18, 50\)\noffset = .*\nfootprint_size = .*\nfootprint_offset = .*',f'\nsize = Vector2({fw}, 30)\noffset = Vector2(0, -16)\nfootprint_size = Vector2({fw}, {fh})\nfootprint_offset = Vector2(0, {-fh/2})',s)
    open(d+f'/{id}.tres','w').write(s)
sh=open(P+'wizards_shelf/wizards_shelf.tres').read()
def thing(id,art,foot,fw,fh=12):
    d=P+id; os.makedirs(d,exist_ok=True); shutil.copy(A+art+'.png',d+'/it@2x.png'); w,h=Image.open(d+'/it@2x.png').size
    s='\n'.join(l for l in sh.split('\n') if 'jars_art' not in l and 'shelf_b_art' not in l and 'wizards_shelf/shelf_c' not in l)
    s=s.replace('wizards_shelf/shelf@2x.png',id+'/it@2x.png').replace('id = &"wizards_shelf"','id = &"%s"'%id).replace('offset = Vector2(0, -34)\n\n[sub_resource','offset = Vector2(%g, %g)\n\n[sub_resource'%((w/2-foot[0])/2,(h-foot[1])/2))
    s=s.replace('footprint_size = Vector2(64, 16)','footprint_size = Vector2(%g, %g)'%(fw,fh)); open(d+f'/{id}.tres','w').write(s)
candle_prop('la_mound','mound',(165,404),(0,-120),256,1.0,120,30); candle_prop('la_wheel','wheel',(165,250),(0,-46),240,1.0,90,60)
candle_prop('la_pile1','pile1',(75,156),(0,-62),225,1.0,44); candle_prop('la_pile2','pile2',(65,126),(0,-50),215,1.0,36)
for i,w in((1,480),(2,290),(3,120)): candle_prop(f'la_row{i}',f'row{i}',(w/2,80+176),(0,-104),[0,200,190,160][i],.9,8,4)
for n,h in(('A',56),('B',26),('C',84)): candle_prop('lb_stick'+n,'stick'+n,(66,176),(0,-(h/2+22)),235,1.0,40)
thing('lb_books','books',(105,238),84); thing('lb_cup','cup',(100,136),70); thing('lb_slipper','slipper',(120,140),96)
def room(id,floor,places,spots,starts,walls,players,ambient):
    d=C+id; os.makedirs(d,exist_ok=True); shutil.copy(A+floor,d+'/floor@2x.png')
    pr=sorted({p for p,_,_ in places})
    t='[gd_scene format=3]\n\n[ext_resource type="Script" path="res://tools/prop_stand_in.gd" id="prop"]\n[ext_resource type="Texture2D" path="res://content/rooms/castle/%s/floor@2x.png" id="floor"]\n'%id
    for p in pr: t+=f'[ext_resource type="Resource" path="res://content/props/{p}/{p}.tres" id="{p}"]\n'
    for i,(x0,y0,x1,y1) in enumerate(walls): t+=f'\n[sub_resource type="RectangleShape2D" id="w{i}"]\nsize = Vector2({x1-x0}, {y1-y0})\n'
    t+=f'\n[node name="{id}" type="Node2D"]\n\n[node name="Floor" type="Sprite2D" parent="."]\nz_index = -2\ntexture_filter = 1\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource("floor")\ncentered = false\n\n[node name="Walls" type="StaticBody2D" parent="."]\ncollision_layer = 1\ncollision_mask = 0\n'
    for i,(x0,y0,x1,y1) in enumerate(walls): t+=f'\n[node name="W{i}" type="CollisionShape2D" parent="Walls"]\nposition = Vector2({(x0+x1)/2}, {(y0+y1)/2})\nshape = SubResource("w{i}")\n'
    t+='\n[node name="Decor" type="Node2D" parent="."]\n'
    for i,(x,y,r,s,tint) in enumerate(spots): t+=f'\n[node name="Spot{i}" type="Marker2D" parent="Decor" groups=["light_spot"]]\nposition = Vector2({x}, {y})\nmetadata/light_tint = Color({tint[0]}, {tint[1]}, {tint[2]}, 1)\nmetadata/light_reach = {float(r)}\nmetadata/light_strength = {float(s)}\nmetadata/light_flicker = 0.05\n'
    t+='\n[node name="Props" type="Node2D" parent="."]\n'
    for i,(p,x,y) in enumerate(places): t+=f'\n[node name="P{i}" type="Node2D" parent="Props"]\nposition = Vector2({x}, {y})\nscript = ExtResource("prop")\nprop = ExtResource("{p}")\n'
    t+='\n[node name="Foes" type="Node2D" parent="."]\n\n[node name="PlayerSpawns" type="Node2D" parent="."]\n'
    for i in range(4): t+=f'\n[node name="Player{i+1}" type="Marker2D" parent="PlayerSpawns"]\nposition = Vector2({players[0]+i*24}, {players[1]})\n'
    open(d+f'/{id}.tscn','w').write(t)
    open(d+f'/{id}.tres','w').write(f'''[gd_resource type="Resource" script_class="RoomBase" format=3]

[ext_resource type="Script" path="res://core/base/room_base.gd" id="base"]
[ext_resource type="PackedScene" path="res://content/rooms/castle/{id}/{id}.tscn" id="scene"]

[resource]
script = ExtResource("base")
id = &"{id}"
display_name = "{id}"
biome = &"castle"
kinds = Array[StringName]([&"start"])
scene = ExtResource("scene")
dark_hall = true
ambient = {ambient}
soft_light = 1.0
kind_tint = 0.0
shade = Color(0.72, 0.72, 1, 1)
''')
W=[(0,0,800,190),(0,420,800,480),(0,190,16,420),(784,190,800,420)]
room('look_wax','a_floor.png',[('la_mound',570,232),('la_wheel',236,392),('la_pile1',140,262),('la_pile2',352,212),('la_pile1',706,392),('la_pile2',452,408),('la_row1',116,186),('la_row2',392,186),('la_row3',623,186)],[],0,W,(380,300),.012)
warm=(1,.8,.54)
room('look_floor','b_floor.png',[('lb_books',650,400),('lb_cup',318,262),('lb_slipper',590,300),('lb_stickA',150,330),('lb_stickC',520,404),('lb_stickB',300,408),('lb_stickA',724,250),('lb_stickC',250,212)],[(470,92,120,.95,warm),(462,205,90,.8,warm),(436,250,80,.65,warm)],0,W,(400,320),.012)

for i,f in((1,(112,339)),(2,(112,444)),(3,(112,249))): thing(f'lk_stack{i}',f'lk_stack{i}',f,72,24)
for i,(w,h) in((1,(210,120)),(2,(130,150)),(3,(250,86))): thing(f'lp_crate{i}',f'lp_crate{i}',((w+40)/2,h+130),w/2-4,24)
thing('ld_boots','ld_boots',(110,246),84,20)
room('look_kitchen','k_floor.png',[('lk_stack1',640,268),('lk_stack2',716,236),('lk_stack3',586,398),('lk_stack3',116,214),('lb_stickA',150,384),('lb_stickC',540,226),('lb_stickB',476,398)],[(280,150,330,1.0,(1,.72,.42)),(280,215,170,.55,(1,.72,.42)),(620,60,70,.5,(.6,.85,1))],0,W,(400,320),.012)
room('look_post','p_floor.png',[('lp_crate1',610,296),('lp_crate2',330,256),('lp_crate3',652,410),('lp_crate2',700,256),('lb_stickC',384,218),('lb_stickA',548,366),('lb_stickB',196,374)],[],0,W,(400,320),.012)
D_=[(0,0,800,216),(0,420,800,480),(0,216,16,420),(784,216,800,420)]
room('look_door','d_floor.png',[('ld_boots',566,262)],[(366,186,120,.8,(1,.8,.5)),(372,262,110,.45,(1,.8,.5))],0,D_,(400,320),.85)

from PIL import Image as I_
g=I_.new('RGBA',(1600,960),(0,255,0,255)); g.save(A+'key_floor.png')
N=('candelabra','duster','knocker','latchkey','globe')
for n in N: thing('lf_'+n,'f_'+n,(66,141),20,12)
room('look_foes','key_floor.png',[('lf_'+n,190+i*105,360) for i,n in enumerate(N)],[],0,[(0,0,800,16),(0,460,800,480),(0,16,16,460),(784,16,800,460)],(400,60),1.0)
t=open(C+'look_foes/look_foes.tres').read().replace('dark_hall = true\n','').replace('ambient = 1.0\n',''); open(C+'look_foes/look_foes.tres','w').write(t)
