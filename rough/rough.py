import json,os,sys,random,struct
sys.path.insert(0,'tools')
from PIL import Image,ImageDraw,ImageChops
import numpy as np
R='content/rooms/gardens/'
LOOKS={
 'a':dict(lawn='#4c6a30',light='#5a7a37',blade='#7d9a48',dark='#3b5426',gravel='#7b5f48',gpatch='#745842',gl='#967558',gd='#5f4836',curb='#5b4a5c',shade=(52,26,74,120),sun=(255,176,84,46),ambient=1.0,tint='1, 0.95, 0.86',lamp=0.55),
 'b':dict(lawn='#2c4634',light='#35523c',blade='#4c6e4a',dark='#1f3327',gravel='#65545f',gpatch='#5e4e59',gl='#7f6a72',gd='#483b46',curb='#3a3550',shade=(14,14,44,120),sun=(255,120,130,30),ambient=0.82,tint='0.94, 0.88, 1',lamp=1.0),
}
W,H=640,352
OUT=[(16,20),(624,20),(624,336),(16,336)]
def rect(x0,y0,x1,y1): return [[x0,y0],[x1,y0],[x1,y1],[x0,y1]]
TALL=[(84,76),(212,76),(428,76),(556,76),(84,336),(556,336)]; LOW=[(212,336),(428,336)]
STATUE=(320,120)
LAMPS=[(252,122),(388,122),(40,136),(600,136),(252,264),(388,264)]
CONES=[(284,96),(356,96)]; BALLS=[(284,300),(356,300)]
BEDS=[('fire',160,136,208,232),('frost',448,160,528,208),('lightning',48,240,144,272),('fire',496,240,592,272)]
walks=[(16,144,624,224),(280,20,360,336),(240,104,400,264)]
def write(p,s):
    os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w').write(s)
for k,L in LOOKS.items():
    ids={}
    def ground(n,base,patch,sp,gr): 
        i=f'zz_{n}_{k}'; write(f'content/grounds/{i}/ground.json',json.dumps(dict(about='rough',base=base,patches=dict(colour=patch,scales=[90,40,16],above=0.56),speckle=sp,fine=dict(grains=gr)))); return i
    lawn=ground('lawn',L['lawn'],L['lawn'],[[L['blade'],.01],[L['dark'],.012]],[[L['blade'],L['dark'],.03]])
    light=ground('light',L['light'],L['light'],[[L['blade'],.01],[L['dark'],.01]],[[L['blade'],L['dark'],.03]])
    grav=ground('gravel',L['gravel'],L['gpatch'],[[L['gl'],.012],[L['gd'],.012]],[[L['gl'],L['gd'],.02]])
    curb=ground('curb',L['curb'],L['curb'],[],[])
    areas=[]
    for x in range(16,624,64): areas.append(dict(ground=light,points=rect(x+32,20,min(x+64,624),336),centre=[320,176]))
    for a in walks: areas.append(dict(ground=curb,points=rect(max(16,a[0]-2),a[1]-2,min(624,a[2]+2),a[3]+2),centre=[320,176]))
    for a in walks: areas.append(dict(ground=grav,points=rect(*a),centre=[320,176]))
    rid=f'zz_look_{k}'; d=R+rid+'/'
    write(d+rid+'.shape.json',json.dumps(dict(about='rough',size=[W,H],seed=5,edge='crypt_edge',ground=lawn,void='wall',keep_clear_round=28,outlines=[dict(points=OUT,centre=[320,176])],areas=areas)))
    # rake lines
    im=np.zeros((H*2,W*2,4),np.uint8)
    def groove(x0,y0,x1,y1,horiz):
        for t in range((y0 if horiz else x0)+5,(y1 if horiz else x1)-3,8):
            for o,c in ((0,(255,226,184,26)),(1,(255,226,184,15)),(3,(30,12,24,30)),(4,(30,12,24,14))):
                if horiz: im[t+o,x0:x1]=c
                else: im[y0:y1,t+o]=c
    groove(32,288,480,448,True); groove(800,288,1248,448,True); groove(560,40,720,208,False); groove(560,528,720,672,False)
    # plaza: squares in squares
    for r in range(4,160,8):
        for o,c in ((0,(255,226,184,26)),(1,(255,226,184,15)),(3,(30,12,24,30)),(4,(30,12,24,14))):
            q=r+o
            x0,y0,x1,y1=480+q,208+q,799-q,527-q
            if x0<x1: im[y0,x0:x1+1]=c; im[y1,x0:x1+1]=c; im[y0:y1+1,x0]=c; im[y0:y1+1,x1]=c
    n=np.random.RandomState(3).rand(H*2,W*2)<.12; im[n]=0
    write(d+'x',''); Image.fromarray(im).save(d+'rake@2x.png')
    # shade + sun
    m=Image.new('L',(W*2,H*2),0); dr=ImageDraw.Draw(m)
    def cast(x0,y0,x1,y1,h):
        for s in range(0,h*4):
            t=s/(h*4); ox,oy=h*2*1.55*t*1.0,h*2*.5*t
            dr.rectangle([x0*2+ox,y0*2+oy,x1*2+ox,y1*2+oy],fill=255)
    for x,y in TALL: cast(x-64,y-32,x+64,y,26)
    for x,y in LOW: cast(x-64,y-32,x+64,y,8)
    cast(STATUE[0]-24,STATUE[1]-14,STATUE[0]+24,STATUE[1],14); cast(STATUE[0]-12,STATUE[1]-8,STATUE[0]+12,STATUE[1],64)
    for x,y in LAMPS: cast(x-1,y-2,x+1,y,42); 
    for x,y in CONES+BALLS: cast(x-6,y-6,x+6,y,34)
    s=np.array(m)>0
    g=np.zeros((H*2,W*2,4),np.uint8)
    xs=np.linspace(1,0.15,W*2)[None,:].repeat(H*2,0)
    g[...,:3]=L['sun'][:3]; g[...,3]=(L['sun'][3]*xs).astype(np.uint8); g[s]=L['shade']
    out=np.zeros((H*2,W*2),bool); out[40:672,32:1248]=True; g[~out]=0
    Image.fromarray(g).save(d+'shade@2x.png')
    ext=[];nodes=[];n=0
    def e(t,p):
        i=f'e{len(ext)}'; ext.append(f'[ext_resource type="{t}" path="res://{p}" id="{i}"]'); return i
    gs=e('PackedScene',d+rid+'_ground.tscn'); rk=e('Texture2D',d+'rake@2x.png'); sh=e('Texture2D',d+'shade@2x.png'); ps=e('Script','tools/prop_stand_in.gd'); cf=e('Script','core/base/cover_field.gd')
    nodes.append(f'[node name="Look" type="Node2D"]\n[node name="Floor" parent="." instance=ExtResource("{gs}")]\n[node name="Lying" type="Node2D" parent="."]\nz_index = -2')
    def lie(name,tex,cx,cy): nodes.append(f'[node name="{name}" type="Sprite2D" parent="Lying"]\ntexture_filter = 1\nposition = Vector2({cx}, {cy})\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource("{tex}")')
    lie('Rake',rk,320,176); 
    for bi,(el,x0,y0,x1,y1) in enumerate(BEDS):
        x0-=8;x1+=8;y0-=14;y1+=6
        w,h=x1-x0,y1-y0; b=Image.new('RGBA',(w*2,h*2),(0,0,0,0)); q=ImageDraw.Draw(b)
        q.rectangle([0,0,w*2-1,h*2-1],fill=(20,18,31,255)); q.rectangle([1,1,w*2-2,h*2-2],fill='#4a4663'); q.rectangle([1,1,w*2-2,3],fill='#7a7694'); q.rectangle([1,1,3,h*2-2],fill='#7a7694')
        for t in range(0,w*2,32): q.line([t,1,t,h*2-2],fill='#2b2840')
        q.rectangle([8,8,w*2-9,h*2-9],fill='#2b1d20'); 
        rn=random.Random(bi)
        for _ in range(w*h//6): q.point((rn.randrange(10,w*2-10),rn.randrange(10,h*2-10)),fill=rn.choice(['#3d2a2e','#50362f','#1d1417']))
        b.save(d+f'bed{bi}@2x.png'); lie(f'Bed{bi}',e('Texture2D',d+f'bed{bi}@2x.png'),(x0+x1)/2,(y0+y1)/2)
    lie('Shade',sh,320,176)
    nodes.append('[node name="Decor" type="Node2D" parent="."]')
    for bi,(el,x0,y0,x1,y1) in enumerate(BEDS):
        l=e('PackedScene',f'content/rooms/gardens/decals/label_{el}.tscn'); nodes.append(f'[node name="Label{bi}" parent="Decor" instance=ExtResource("{l}")]\nposition = Vector2({(x0+x1)/2}, {y1+10})')
    nodes.append('[node name="Cover" type="Node2D" parent="."]')
    for bi,(el,x0,y0,x1,y1) in enumerate(BEDS):
        nodes.append(f'[node name="Flowers{bi}" type="ReferenceRect" parent="Cover"]\noffset_left = {x0}.0\noffset_top = {y0}.0\noffset_right = {x1}.0\noffset_bottom = {y1}.0\nscript = ExtResource("{cf}")\nkind = &"{el}_bed"')
    nodes.append('[node name="Props" type="Node2D" parent="."]')
    P=dict(hedge_wide=TALL,zz_hedge_low=LOW,garden_statue=[STATUE],garden_lamp=LAMPS,bush_cone=CONES,bush_balls=BALLS)
    for p,l in P.items():
        r=e('Resource',f'content/props/{p}/{p}.tres')
        for i,(x,y) in enumerate(l): nodes.append(f'[node name="{p}{i}" type="Node2D" parent="Props"]\nposition = Vector2({x}, {y})\nscript = ExtResource("{ps}")\nprop = ExtResource("{r}")')
    nodes.append('[node name="PlayerSpawns" type="Node2D" parent="."]')
    for i,(x,y) in enumerate([(300,196),(300,220),(270,196),(270,220)]): nodes.append(f'[node name="Player{i+1}" type="Marker2D" parent="PlayerSpawns"]\nposition = Vector2({x}, {y})')
    write(d+rid+'.tscn','[gd_scene format=3]\n\n'+'\n'.join(ext)+'\n\n'+'\n\n'.join(nodes)+'\n'); os.remove(d+'x')
    write(d+rid+'.tres',f'''[gd_resource type="Resource" script_class="RoomBase" format=3]

[ext_resource type="Script" path="res://core/base/room_base.gd" id="base"]
[ext_resource type="PackedScene" path="res://{d}{rid}.tscn" id="scene"]
[ext_resource type="JSON" path="res://{d}{rid}.shape.json" id="shape"]

[resource]
script = ExtResource("base")
id = &"{rid}"
display_name = "Look {k}"
biome = &"gardens"
kinds = Array[StringName]([&"start"])
scene = ExtResource("scene")
ground_shape = ExtResource("shape")
ambient = {L['ambient']}
soft_light = 1.0
body_lift = 1.1
kind_tint = 0.0
shade = Color({L['tint']}, 1)
floor_mark_colors = PackedColorArray(0.184314, 0.250980, 0.133333, 1, 0.239216, 0.164706, 0.180392, 1, 0.290196, 0.274510, 0.388235, 1)
debris_colors = PackedColorArray(0.184314, 0.250980, 0.133333, 1, 0.239216, 0.164706, 0.180392, 1, 0.290196, 0.274510, 0.388235, 1)
''')
def prop(i,tex,size,foot,extra='',name='x'):
    write(f'content/props/{i}/{i}.tres',f'''[gd_resource type="Resource" script_class="PropBase" format=3]

[ext_resource type="PackedScene" path="res://content/props/base/prop.tscn" id="scene"]
[ext_resource type="Resource" path="res://content/props/base/barrier_states.tres" id="states"]
[ext_resource type="Texture2D" path="res://{tex}" id="still"]
[ext_resource type="Script" path="res://core/base/prop_layer.gd" id="layer"]
[ext_resource type="Script" path="res://core/base/prop_state_look.gd" id="look"]
[ext_resource type="Script" path="res://core/base/prop_base.gd" id="base"]

[sub_resource type="Resource" id="still_layer"]
script = ExtResource("layer")
texture = ExtResource("still")

[sub_resource type="Resource" id="still_look"]
script = ExtResource("look")
layers = Array[ExtResource("layer")]([SubResource("still_layer")])
{extra}
[resource]
script = ExtResource("base")
id = &"{i}"
display_name = "{i}"
scene = ExtResource("scene")
invincible = true
size = Vector2({size[0]}, {size[1]})
offset = Vector2(0, {-size[1]/2})
footprint_size = Vector2({foot[0]}, {foot[1]})
footprint_offset = Vector2(0, {-foot[1]/2})
states = ExtResource("states")
looks = Array[ExtResource("look")]([SubResource("still_look")])
''')
prop('hedge_wide','content/props/hedge_wide/tall@2x.png',(128,58),(128,32))
prop('zz_hedge_low','content/props/hedge_wide/low@2x.png',(128,40),(128,32))
prop('garden_statue','content/props/garden_statue/still@2x.png',(46,60),(50,20))
prop('garden_lamp','content/props/garden_lamp/still@2x.png',(6,48),(10,6),'light_reach = 110.0\nlight_strength = 1.1\nlight_at = Vector2(0, -20)\nlight_tint = Color(1, 0.72, 0.4, 1)\n')
prop('bush_cone','content/props/bush_cone/still@2x.png',(18,50),(16,10))
prop('bush_balls','content/props/bush_balls/still@2x.png',(18,50),(16,10))
