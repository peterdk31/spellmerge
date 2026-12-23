import json,re,subprocess,sys
from pathlib import Path
R=Path(".")
# grounds
G={"beach_sand":{"about":"mock","base":"#c9a86c","patches":{"colour":"#d3b47a","scales":[70,26,10],"above":0.5},"speckle":[["#b08d56",0.02],["#e2c891",0.012]],"fine":{"grains":[["#dcc088","#a88650",0.02]]}},
 "jungle_floor":{"about":"mock","base":"#3b5230","patches":{"colour":"#456036","scales":[50,20,8],"above":0.5},"speckle":[["#2c4026",0.04],["leaf.light",0.005]],"fine":{"grains":[["#5f7c42","#283a22",0.04]]}},
 "jungle_path":{"about":"mock","base":"#6b5438","patches":{"colour":"#765e40","scales":[30,12],"above":0.5},"speckle":[["#54412b",0.03],["leaf.base",0.004]]},
 "garden_lawn":{"about":"mock","base":"#4f6b3a","patches":{"colour":"#577542","scales":[60,24],"above":0.5},"speckle":[["#3f572f",0.03]],"fine":{"grains":[["#6d8b4e","#3a5030",0.05]]}},
 "garden_gravel":{"about":"mock","base":"#a39a86","patches":{"colour":"#ada48f","scales":[20,8],"above":0.5},"speckle":[["#837a6c",0.06],["#c2b9a4",0.04]]}}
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
    if boss: t=t.replace("contact_damage = 0","contact_damage = 0\nboss = true\nlore = \"Taken on holiday once. The wizard packed in a hurry.\"\nstagger = &\"boss\"").replace("mass = 20.0","mass = 20.0\nspell_scale = 1.5").replace("cost = 3","cost = 1")
    (d/f"{id_}.tres").write_text(t)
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

for n,s,f in(("palm",(14,60),(14,8)),("bigleaf",(20,40),(16,8)),("jtrunk",(40,80),(44,14)),("drift",(50,14),(48,10)),("sandcastle",(44,30),(42,12)),("young",(36,10),(20,4)),("thicket_burn",(42,28),(44,12)),("hedge64",(62,30),(62,20)),("hedge32",(30,54),(30,46)),("topiary",(26,50),(26,10)),("statue",(38,56),(38,14)),("armour",(24,54),(24,10)),("table",(74,30),(74,18)),("throne",(42,56),(42,16)),("wizard",(26,56),(24,10))):
    if n=="thicket_burn": prop("m_"+n,n,s,0,f,(130,-20,1.0,W))
    else: prop("m_"+n,n,s,0,f)
foe("m_paddle","Paddle","paddle",22,(0,-26),"0.44, 0.86, 0.75",["water","spray"])
foe("m_rain","Rain Stick","rainstick",22,(0,-20),"0.44, 0.86, 0.75",["slow","water","bolt"])
foe("m_blow","Blowpipe","blowpipe",21,(0,-22),"1, 0.635, 0.235",["sniper","bolt"])
foe("m_rod","Long Line","fishrod",22,(4,-16),"1, 0.95, 0.65",["reach","whip"])
foe("m_rake","Rake","rake",22,(0,-24),"1, 0.635, 0.235",["triple","bolt"])
foe("m_can","Watering Can","can",22,(-3,-22),"1, 0.95, 0.65",["homing","slow","water","bolt"])
foe("m_topiary","Topiary","topiary",30,(0,-40),"0.6, 1, 0.5",["deflect","nova"])
foe("m_cane","Polished Cane","cane",22,(0,-14),"0.7, 0.9, 1",["triple","bolt"])
foe("m_duster","Feather Duster","duster",22,(0,-30),"0.6, 0.4, 1",["void","pulse"])
foe("m_shoot","Hidden","shards",0,(0,-900),"1, 1, 1",["fire","bolt"])
foe("m_castaway","The Castaway","parasol",66,(0,-56),"1, 0.95, 0.65",["nova","slow","water","bolt"],hp=1150,boss=True)
foe("m_shears","The Shears","shears",62,(0,-62),"1, 0.95, 0.65",["nova","slow","chakram"],hp=1300,boss=True)
foe("m_fav","The Favourite","fav",58,(0,-90),"0.6, 1, 1",["nova","frost","slow","bolt"],hp=1600,boss=True)
import random,re as _re
for b in("m_shears","m_fav","m_snuffer"):  # only the Castaway is drawn as the place's boss
    q=R/f"content/bosses/{b}/{b}.tres"; q.write_text(_re.sub(r"biomes = .*","biomes = Array[StringName]([])",q.read_text()))
BIG=[960,640]; BP=[[920,288,960,352],[0,288,40,352]]; BS=[("East",928,320,1),("West",32,320,3)]
def beach():
    A=[area("jungle_floor",[200,40],[330,90],3),area("jungle_floor",[760,30],[300,80],4),area("jungle_path",[430,150],[90,40],6)]
    p=[("m_palm",250,160),("m_palm",620,190),("m_palm",790,140),("m_palm",330,130),("m_drift",420,330),("m_drift",690,300),("m_sandcastle",560,250),("m_thicket",400,150),("m_thicket",444,144),("m_thicket",488,150),("m_bigleaf",300,190),("m_bigleaf",700,160),("m_bigleaf",210,220)]
    d=[("sea_beach",480,320),("shell",350,300),("shell",520,340),("shell",640,370),("shell",470,250),("towel",360,235),("fern",270,190),("fern",660,200),("fern",540,150),("fern",590,160)]
    room("beach_room",BIG,shape(BIG,"beach_sand",A,31,BP),p,d,[(390,290),(360,320),(420,360),(340,350)],BS,(0.95,"1.0, 0.97, 0.88",1.15,0),[(480,240,420,0.35,"1, 0.93, 0.75")])
def jungle():
    A=[area("jungle_path",[480,330],[430,46],3),area("jungle_path",[480,250],[60,110],4),area("jungle_path",[640,410],[90,50],5)]
    p=[("m_jtrunk",300,235),("m_jtrunk",660,220),("m_jtrunk",380,460),("m_jtrunk",590,480),("m_bigleaf",350,235),("m_bigleaf",250,260),("m_bigleaf",610,240),("m_bigleaf",720,250),("m_palm",200,300),("m_palm",560,210)]
    p+=[("m_thicket",500,y) for y in(240,262,284)]+[("m_thicket_burn",500,308),("m_thicket_burn",504,332)]+[("m_young",500,358),("m_young",502,382)]+[("m_thicket",498,y) for y in(408,430,452)]
    p+=[("m_thicket",420,214),("m_thicket",460,220),("m_thicket",300,420),("m_thicket",340,426)]
    d=[("fern",330,270),("fern",420,250),("fern",560,260),("fern",690,280),("fern",300,380),("fern",440,440),("fern",640,430),("fern",700,440),("fern",250,340),("leaf",380,330),("leaf",600,350),("leaf",460,390),("fern",560,440)]
    room("jungle_room",BIG,shape(BIG,"jungle_floor",A,32,BP),p,d,[(390,330),(360,320),(420,360),(340,350)],BS,(0.62,"0.72, 0.95, 0.72",1.25,0),[(430,300,190,0.7,"1, 0.95, 0.65"),(620,360,170,0.6,"1, 0.95, 0.65"),(300,350,120,0.5,"1, 0.95, 0.65"),(690,300,110,0.45,"1, 0.95, 0.65")])
def boss():
    A=[area("jungle_floor",[220,60],[330,90],3),area("jungle_floor",[740,50],[300,90],4)]
    p=[("m_palm",220,190),("m_palm",740,190),("m_palm",290,150),("m_palm",670,150),("m_thicket",380,190),("m_thicket",340,206),("m_thicket",590,192),("m_thicket",630,208),("m_thicket",300,330),("m_thicket",300,352),("m_young",660,330),("m_young",664,356),("m_bigleaf",260,220),("m_bigleaf",700,220)]
    d=[("sea_boss",480,320),("shell",400,380),("shell",570,360),("towel",480,322),("fern",420,190),("fern",550,186),("fern",320,190)]
    room("beach_boss",BIG,shape(BIG,"beach_sand",A,33,BP),p,d,[(390,390),(360,400),(560,400),(600,390)],BS,(0.9,"1.0, 0.92, 0.80",1.15,0),[(480,240,420,0.3,"1, 0.85, 0.6")])
def garden():
    A=[area("garden_gravel",[480,330],[440,44],3),area("garden_gravel",[480,300],[52,200],4),area("garden_gravel",[480,320],[110,80],5)]
    p=[("m_statue",480,250)]+[("m_hedge64",x,y) for y in(216,452) for x in(230,294,358,602,666,730)]+[("m_hedge32",342,y) for y in(262,)]+[("m_hedge32",618,y) for y in(262,)]+[("m_hedge32",342,438),("m_hedge32",618,438),("m_topiary",410,240),("m_topiary",550,240),("m_topiary",410,440),("m_topiary",550,440)]
    d=[("bed_fire",430,330),("bed_ice",560,372),("bed_arc",280,270),("bed_fire",690,280),("bed_arc",690,400),("bed_ice",280,400),("leaf",372,392),("leaf",640,262)]
    room("garden_room",BIG,shape(BIG,"garden_lawn",A,34,BP),p,d,[(350,332),(360,320),(420,360),(340,350)],BS,(0.84,"1.0, 0.86, 0.90",1.2,0),[(300,240,300,0.45,"1, 0.6, 0.35"),(430,325,70,0.5,"1, 0.6, 0.3"),(560,368,70,0.5,"0.6, 0.95, 1")])
def castle():
    p=[("m_throne",480,212),("m_wizard",560,226)]
    for x in(300,660): p+=[("m_armour",x,206),("m_armour",x,470)]
    for x,y in((250,220),(710,220),(390,206),(620,206),(250,440),(710,440)): p.append(("m_tall_lit",x,y))
    p+=[("m_trio_lit",350,450),("m_trio_lit",610,450),("m_table",400,466),("m_table",560,466)]
    d=[("checker",480,370),("castlewall",480,138)]
    room("castle_room",BIG,shape(BIG,"cellar_brick",[],35,BP),p,d,[(390,390),(360,400),(560,400),(600,390)],BS,(0.6,"0.40, 0.38, 0.56",1.5,0),[(480,150,300,0.3,"0.55, 0.65, 1"),(480,330,260,0.55,"1, 0.75, 0.45")])
F=dict(beach=beach,jungle=jungle,boss=boss,garden=garden,castle=castle)
for k in sys.argv[1:]: F[k]()
