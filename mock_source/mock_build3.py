import json,re,subprocess,sys
from pathlib import Path
R=Path(".")
# grounds
G={"cellar_brick":{"about":"mock","base":"#4d4048","slabs":{"size":17,"jitter":0.5,"squash":1.7,"tone":"#574850","vary":0.8,"joint":"#2c2430","joint_width":1.0,"light":"#62525a","light_width":1.0},"toward_edge":{"colour":"#5e5058","reach":22,"most":0.5,"scales":[11,4]},"speckle":[["#3a3038",0.005]]},
 "cellar_wax":{"about":"mock","base":"#6f6468","patches":{"colour":"#7a6e70","scales":[14,6],"above":0.5},"speckle":[["#857a7a",0.01]]},
 "glass_floor":{"about":"mock","base":"#59647a","slabs":{"size":44,"jitter":0.35,"squash":1.0,"tone":"#64708a","vary":0.9,"joint":"#3c465c","joint_width":1.0,"light":"#7d8ba6","light_width":1.2},"speckle":[["#76849e",0.002]]},
 "glass_carpet":{"about":"mock","base":"#5b3f5e","patches":{"colour":"#644768","scales":[20,8],"above":0.5},"speckle":[["#4c334f",0.03]]},
 "compost_soil":{"about":"mock","base":"#3f3222","patches":{"colour":"#4a3b26","scales":[60,24,9],"above":0.5},"speckle":[["#2e2419",0.03],["#6b5a34",0.008],["leaf.base",0.004]],"fine":{"grains":[["#5a4a30","#2a2118",0.02]]}},
 "compost_moss":{"about":"mock","base":"#4a5a2c","patches":{"colour":"#566a32","scales":[24,9],"above":0.5},"speckle":[["#38461f",0.03],["leaf.light",0.006]],"fine":{"grains":[["#7b8f44","#33401c",0.03]]}}}
for k,v in G.items():
    d=R/f"content/grounds/{k}"; d.mkdir(exist_ok=True); (d/"ground.json").write_text(json.dumps(v,indent=1))
def prop(id_,tex,size,h,foot,light=None):
    d=R/f"content/props/{id_}"; d.mkdir(exist_ok=True)
    l="" if not light else f"light_reach = {light[0]}\nlight_at = Vector2(0, {light[1]})\nlight_strength = {light[2]}\nlight_flicker = 0.1\nlight_tint = Color({light[3]}, 1)\n"
    f="" if foot else ""
    (d/f"{id_}.tres").write_text(f'''[gd_resource type="Resource" script_class="PropBase" format=3]

[ext_resource type="PackedScene" path="res://content/props/base/prop.tscn" id="1"]
[ext_resource type="Resource" path="res://content/props/base/post_states.tres" id="2"]
[ext_resource type="Texture2D" path="res://art/mock/{tex}@2x.png" id="3"]
[ext_resource type="Script" path="res://core/base/prop_layer.gd" id="4"]
[ext_resource type="Script" path="res://core/base/prop_state_look.gd" id="5"]
[ext_resource type="Script" path="res://core/base/prop_base.gd" id="6"]

[sub_resource type="Resource" id="l"]
script = ExtResource("4")
texture = ExtResource("3")
offset = Vector2(0, 4)

[sub_resource type="Resource" id="k"]
script = ExtResource("5")
layers = Array[ExtResource("4")]([SubResource("l")])
{l}
[resource]
script = ExtResource("6")
id = &"{id_}"
display_name = "Mock"
scene = ExtResource("1")
invincible = true
size = Vector2({size[0]}, {size[1]})
offset = Vector2(0, {-size[1]/2})
footprint_size = Vector2({foot[0]}, {foot[1]})
footprint_offset = Vector2(0, {-foot[1]/2})
states = ExtResource("2")
looks = Array[ExtResource("5")]([SubResource("k")])
''')
W="1, 0.72, 0.36"
for n,s,f,reach,at in(("tall",(16,46),(18,10),150,-54),("fat",(26,24),(28,14),130,-32),("trio",(26,20),(26,12),112,-26)):
    prop("m_"+n,n+"_out",s,0,f); prop(f"m_{n}_lit",n+"_lit",s,0,f,(reach,at,1.0,W))
prop("m_shelf","shelf",(58,46),0,(58,12)); prop("m_chandelier","chandelier",(48,20),0,(48,18))
for n in("mirror0","mirror1"): prop("m_"+n,n,(28,56),0,(28,10),(60,-34,0.35,"0.8, 0.92, 1"))
prop("m_bigmirror","bigmirror",(72,50),0,(72,10),(90,-34,0.4,"0.8, 0.92, 1")); prop("m_dome","dome",(28,36),0,(28,10),(44,-20,0.4,"0.8, 0.92, 1"))
prop("m_shroom0","shroom0",(18,40),0,(20,10),(120,-34,0.6,"1, 0.74, 0.45")); prop("m_shroom1","shroom1",(20,14),0,(20,8),(76,-16,0.6,"1, 0.85, 0.4"))
prop("m_thicket","thicket",(42,28),0,(44,12)); prop("m_core","core",(20,36),0,(22,8)); prop("m_egg","egg",(28,24),0,(28,10))
# enemies
ES=(R/"content/enemies/fallen_fire/fallen_fire.tscn").read_text(); E=(R/"content/enemies/fallen_fire/fallen_fire.tres").read_text()
def foe(id_,name,tex,h,anchor,glow,cards,hp=20,scale=1.0,boss=False,light=None,style=4):
    d=R/f"content/{'bosses' if boss else 'enemies'}/{id_}"; d.mkdir(exist_ok=True); p=str(d)
    s=ES.replace("content/enemies/fallen_fire/idle@2x.png",f"art/mock/{tex}@2x.png").replace("FallenFire","Mock").replace("position = Vector2(0, -22)",f"position = Vector2(0, {-h})").replace("planted = true","planted = false")
    s=re.sub(r"anchor = .*",f"anchor = Vector2{anchor}",s); s=re.sub(r"glow = .*",f"glow = Color({glow}, 1)",s); s=re.sub("style = 4",f"style = {style}",s)
    if boss: s=s.replace("radius = 11.0","radius = 26.0\noffset = Vector2(0, -56)").replace('script = ExtResource("1_actor")','script = ExtResource("1_actor")\nbody_offset = Vector2(0, -56)\nhand_offset = Vector2(0, -56)',1)
    if light: s+=f'\n[node name="Light" type="Marker2D" parent="." groups=["light_spot"]]\nposition = Vector2(0, {light[1]})\nmetadata/light_tint = Color({W}, 1)\nmetadata/light_reach = {light[0]}\nmetadata/light_strength = 0.9\nmetadata/light_flicker = 0.1\n'
    (d/f"{id_}.tscn").write_text(s)
    t=E.replace("content/enemies/fallen_fire/fallen_fire",f"{p}/{id_}").replace("fallen_fire",id_).replace("Fallen Flame",name)
    t=re.sub(r"cards = .*","cards = Array[StringName]([%s])"%", ".join(f'&"{c}"' for c in cards),t).replace("slots = 5","slots = 10").replace("max_mana = 5","max_mana = 300").replace("mana_regen = 2.5","mana_regen = 200.0").replace("max_health = 20.0",f"max_health = {hp}").replace('spawn_style = &"rise"\n','')
    t=re.sub(r"biomes = .*",'biomes = Array[StringName]([%s])'%('&"third"' if boss else ''),t)
    if boss: t=t.replace("contact_damage = 0","contact_damage = 0\nboss = true\nstagger = &\"boss\"").replace("mass = 20.0","mass = 20.0\nspell_scale = 1.5").replace("cost = 3","cost = 1")
    (d/f"{id_}.tres").write_text(t)
foe("m_taper","Taper Staff","taper",22,(0,-24),"1, 0.635, 0.235",["fire","slow","bolt"],light=(96,-34))
foe("m_douser","Douser","douser",21,(0,-18),"0.44, 0.86, 0.75",["nova","slow","water","bolt"])
foe("m_pail","Tallow Pail","pail",22,(0,-22),"1, 0.95, 0.65",["oil","lob"])
foe("m_snuffer","The Snuffer","snuffer",62,(0,-48),"1, 0.95, 0.65",["nova","bigger","slow","bolt"],hp=1000,boss=True)
foe("m_mirror_shot","Mirror","shards",0,(0,-900),"1, 1, 1",["bounce","bolt"])
STAND='script = ExtResource("ps")\nprop = ExtResource("%s")\n'
def room(id_,size,shape,props,decor,players,sockets,look,lights=()):
    d=R/f"content/rooms/graveyard/{id_}"; d.mkdir(exist_ok=True); (d/f"{id_}.shape.json").write_text(json.dumps(shape))
    o=['[gd_scene format=3]\n',f'[ext_resource type="PackedScene" path="res://{d}/{id_}_ground.tscn" id="g"]','[ext_resource type="Script" path="res://tools/prop_stand_in.gd" id="ps"]','[ext_resource type="Script" path="res://core/base/room_socket.gd" id="cb"]']
    for n in sorted({p[0] for p in props}): o.append(f'[ext_resource type="Resource" path="res://content/props/{n}/{n}.tres" id="{n}"]')
    for n in sorted({x[0] for x in decor}): o.append(f'[ext_resource type="Texture2D" path="res://art/mock/{n}@2x.png" id="d_{n}"]')
    o.append('\n[node name="Room" type="Node2D"]\n\n[node name="Floor" parent="." instance=ExtResource("g")]\n\n[node name="Decor" type="Node2D" parent="."]\n')
    for k,(n,x,y) in enumerate(decor): o.append(f'[node name="D{k}" type="Sprite2D" parent="Decor"]\ntexture_filter = 1\nposition = Vector2({x}, {y})\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource("d_{n}")\n')
    for k,(x,y,r,s,c) in enumerate(lights): o.append(f'[node name="L{k}" type="Marker2D" parent="Decor" groups=["light_spot"]]\nposition = Vector2({x}, {y})\nmetadata/light_tint = Color({c}, 1)\nmetadata/light_reach = {r}\nmetadata/light_strength = {s}\nmetadata/light_flicker = 0.0\n')
    o.append('[node name="PlayerSpawns" type="Node2D" parent="."]\n')
    for k,(x,y) in enumerate(players): o.append(f'[node name="Player{k+1}" type="Marker2D" parent="PlayerSpawns"]\nposition = Vector2({x}, {y})\n')
    o.append('[node name="EnemySpawns" type="Node2D" parent="."]\n')
    for k,(x,y) in enumerate([(size[0]*.6,size[1]*.4),(size[0]*.7,size[1]*.6)]): o.append(f'[node name="Enemy{k+1}" type="Marker2D" parent="EnemySpawns"]\nposition = Vector2({x}, {y})\n')
    o.append('[node name="Props" type="Node2D" parent="."]\n')
    for k,(n,x,y) in enumerate(props): o.append(f'[node name="T{k}" type="Node2D" parent="Props"]\nposition = Vector2({x}, {y})\n'+STAND%n)
    for nm,x,y,f in sockets: o.append(f'[node name="Socket{nm}" type="Node2D" parent="."]\nposition = Vector2({x}, {y})\nscript = ExtResource("cb")\nfacing = {f}\n')
    (d/f"{id_}.tscn").write_text("\n".join(o))
    amb,sh,lift,mist=look
    (d/f"{id_}.tres").write_text(f'''[gd_resource type="Resource" script_class="RoomBase" format=3]

[ext_resource type="Script" path="res://core/base/room_base.gd" id="b"]
[ext_resource type="PackedScene" path="res://{d}/{id_}.tscn" id="s"]
[ext_resource type="JSON" path="res://{d}/{id_}.shape.json" id="j"]
[ext_resource type="Resource" path="res://content/rooms/crypt/crypt_air.tres" id="a"]

[resource]
script = ExtResource("b")
id = &"{id_}"
display_name = "Mock"
biome = &"third"
scene = ExtResource("s")
ground_shape = ExtResource("j")
ambient = {amb}
soft_light = 1.0
body_lift = {lift}
kind_tint = 0.0
cover_fill = false
shade = Color({sh}, 1)
air = ExtResource("a")
''')
    r=subprocess.run([sys.executable,"tools/ground_shape.py",str(d/f"{id_}.shape.json")],capture_output=True,text=True); print(id_,r.returncode,(r.stdout+r.stderr)[-300:])
def shape(size,ground,areas,seed,pins): return {"about":"mock","size":size,"seed":seed,"edge":"crypt_edge","ground":ground,"void":"wall","keep_clear_round":28,"frame":{"inset":32,"corner":44,"wander":[10,14],"rough":[52,19,6],"seed":seed,"pins":pins,"bays":[],"clear":{"round":28,"of":["PlayerSpawns","EnemySpawns","Props","Decor"]}},"areas":areas}
def area(g,c,r,s): return {"ground":g,"centre":c,"radii":r,"rough":[[60,0.12],[20,0.08],[7,0.04]],"seed":s}
S=[704,416]; PIN=[[664,160,704,224],[0,160,40,224]]; SOCK=[("East",672,192,1),("West",32,192,3)]; PL=[(170,214),(140,240),(140,180),(200,240)]
WAX=[area("cellar_wax",[158,130],[34,16],3),area("cellar_wax",[352,214],[46,22],4),area("cellar_wax",[566,318],[36,18],5),area("cellar_wax",[540,112],[30,14],6),area("cellar_wax",[250,330],[30,14],7)]
CP=[("tall",158,128),("fat",352,212),("tall",566,316),("trio",540,112),("fat",250,330),("trio",432,300),("tall",300,110),("trio",96,300),("fat",626,200),("tall",430,150)]
CD=[("stub",210,120),("stub",400,236),("stub",500,330),("stub",120,250),("stub",470,96),("stub",330,350)]
OTHER=[("m_shelf",226,92),("m_shelf",372,92),("m_shelf",626,110),("m_chandelier",480,240),("crate",110,110),("crate",600,350),("crate",626,336),("m_shelf",150,372),("m_shelf",380,378)]
for nm,litset in(("dark",{0}),("half",{0,1,4,6,7}),("lit",set(range(10)))):
    room("cellar_"+nm,S,shape(S,"cellar_brick",WAX,14,PIN),[("m_"+n+("_lit" if k in litset else ""),x,y) for k,(n,x,y) in enumerate(CP)]+OTHER,CD,PL,SOCK,(0.3,"0.10, 0.09, 0.17",1.0,0))
B=[672,384]
BP=[("tall",150,120),("tall",522,120),("fat",110,222),("fat",562,222),("tall",150,322),("tall",522,322),("trio",260,96),("trio",412,96)]
BL={0,2,4,6}
room("cellar_boss",B,shape(B,"cellar_brick",[area("cellar_wax",[336,220],[96,46],3)]+[area("cellar_wax",[x,y],[34,16],k+4) for k,(n,x,y) in enumerate(BP)],8,[[632,160,672,224],[0,160,40,224]]),[("m_"+n+("_lit" if k in BL else ""),x,y) for k,(n,x,y) in enumerate(BP)],[("stub",220,300),("stub",470,250),("stub",330,330)],[(250,290),(290,300),(380,300),(420,290)],[("East",640,192,1),("West",32,192,3)],(0.3,"0.16, 0.14, 0.26",1.0,0))
room("glass_room",S,shape(S,"glass_floor",[area("glass_carpet",[352,208],[330,34],5)],9,PIN),[("m_mirror0",200,130),("m_bigmirror",352,120),("m_mirror0",500,130),("m_mirror1",590,300),("m_mirror0",120,310),("m_bigmirror",420,330),("m_dome",270,320),("m_dome",620,130),("m_mirror1",250,240),("m_mirror0",470,250),("m_dome",100,130)],[("shards",600,320),("shards",268,256),("shards",330,300),("shards",540,170)],PL,SOCK,(0.75,"0.86, 0.92, 1.0",1.2,0),[(352,200,260,0.35,"0.85, 0.93, 1")])
room("compost_room",S,shape(S,"compost_soil",[area("compost_moss",[180,120],[90,44],3),area("compost_moss",[540,310],[110,50],4),area("compost_moss",[400,130],[60,28],5),area("compost_moss",[130,330],[56,26],6)],10,PIN),[("m_shroom0",190,130),("m_shroom0",560,320),("m_shroom1",120,300),("m_shroom1",410,120),("m_shroom1",620,130),("m_core",300,120),("m_egg",250,330),("m_egg",600,220)]+[("m_thicket",x,y) for x,y in((380,190),(376,214),(384,238),(372,262),(380,286),(380,310),(384,334),(500,90),(540,96))]+[("m_shroom1",440,330)],[("leaf",290,240),("leaf",500,200),("leaf",150,220),("leaf",460,360)],PL,SOCK,(0.7,"1.0, 0.93, 0.78",1.2,0),[(352,60,240,0.3,"1, 0.9, 0.6")])
