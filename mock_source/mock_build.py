import json, re, shutil, subprocess, sys
from pathlib import Path
R=Path(".")
# ---- cards
def card(new, src, name, **kv):
    d=R/f"content/spells/modifiers/{new}"; shutil.rmtree(d,ignore_errors=True); d.mkdir()
    t=(R/f"content/spells/modifiers/{src}/{src}.tres").read_text()
    t=re.sub(rf'^id = &"{src}"',f'id = &"{new}"',t,flags=re.M)
    t=re.sub(r'levels = .*\n','',t)
    for k,v in kv.items():
        if re.search(rf'^{k} = .*$',t,re.M): t=re.sub(rf'^{k} = .*$',f'{k} = {v}',t,flags=re.M)
        else: t=t.replace('blueprint = SubResource',f'{k} = {v}\nblueprint = SubResource',1) if 'blueprint = SubResource' in t else t+f'{k} = {v}\n'
    t=re.sub(r'display_name = .*',f'display_name = "{name}"',t)
    (d/f"{new}.tres").write_text(t)
card("steady","faster","Steady",speed_mult="1.0",speed_start="0.4545",speed_end="4.0")
card("wheel","orbit","Wheel",behaviour_strength="0.035",lifetime_base="8.0")
card("cross","nova","Cross",behaviour_strength="4.0")
# ---- tombstones
T=(R/"content/props/crypt_pillar/crypt_pillar.tres").read_text()
def prop(id_,name,looks,states,hp,size,offset,foot,shaft):
    d=R/f"content/props/{id_}"; d.mkdir(exist_ok=True)
    ext=['[ext_resource type="PackedScene" path="res://content/props/base/prop.tscn" id="1"]',
     '[ext_resource type="Script" path="res://core/base/prop_layer.gd" id="4"]',
     '[ext_resource type="Script" path="res://core/base/prop_state_look.gd" id="5"]',
     '[ext_resource type="Script" path="res://core/base/prop_base.gd" id="10"]']
    if states: ext.append('[ext_resource type="Resource" path="res://content/props/crypt_pillar/crypt_pillar_states.tres" id="2"]')
    sub=[];ids=[]
    for i,(st,tex) in enumerate(looks):
        ext.append(f'[ext_resource type="Texture2D" path="res://{tex}" id="t{i}"]')
        sub.append(f'[sub_resource type="Resource" id="l{i}"]\nscript = ExtResource("4")\ntexture = ExtResource("t{i}")\n\n[sub_resource type="Resource" id="k{i}"]\nscript = ExtResource("5")\nstate_id = &"{st}"\nlayers = Array[ExtResource("4")]([SubResource("l{i}")])\n')
        ids.append(f'SubResource("k{i}")')
    body=f'''[resource]
script = ExtResource("10")
id = &"{id_}"
display_name = "{name}"
scene = ExtResource("1")
max_health = {hp}
size = Vector2{size}
offset = Vector2{offset}
footprint_size = Vector2{foot}
footprint_offset = Vector2(0, -4)
blocks_light = false
''' + ('states = ExtResource("2")\n' if states else '') + f'looks = Array[ExtResource("5")]([{", ".join(ids)}])\n'
    (d/f"{id_}.tres").write_text('[gd_resource type="Resource" script_class="PropBase" format=3]\n\n'+"\n".join(ext)+"\n\n"+"\n".join(sub)+"\n"+body)
for i in range(3):
    p=f"content/props/tombstone_{i}/"
    prop(f"tombstone_{i}","Tombstone",[("intact",p+"stone0@2x.png"),("cracked",p+"stone1@2x.png"),("split",p+"stone2@2x.png"),("rubble",p+"rubble@2x.png")],True,40.0,(22,34),(0,-18),(24,10),None)
# ---- enemies: fallen staffs, bosses
E=(R/"content/enemies/ember_imp/ember_imp.tres").read_text(); ES=(R/"content/enemies/ember_imp/ember_imp.tscn").read_text()
G=["Color(1, 0.635, 0.235, 1)","Color(0.45, 0.9, 1, 1)","Color(0.75, 0.95, 0.3, 1)"]
def fallen(n,el,glow,cards):
    id_=f"fallen_{el}"; d=R/f"content/enemies/{id_}"; d.mkdir(exist_ok=True)
    s=ES.replace("content/enemies/ember_imp/idle@2x.svg",f"art/mock/fallen{n}@2x.png").replace("EmberImp","Fallen").replace("position = Vector2(0, -14)","position = Vector2(0, -20)")
    s=s.replace('[node name="Face"','[node name="FaceOff"').split('[node name="FaceOff"')[0]
    (d/f"{id_}.tscn").write_text(s)
    t=E.replace("ember_imp","%s"%id_).replace("Cinder Rod","Fallen staff").replace("shooter.tres","post.tres")
    t=re.sub(r'cards = .*',"cards = Array[StringName]([%s])"%", ".join('&"%s"'%c for c in cards),t)
    t=t.replace("slots = 2","slots = 8").replace("wind_up = 0.7","wind_up = 0.5").replace("max_mana = 10.0","max_mana = 200.0").replace("mana_regen = 3.0","mana_regen = 100.0").replace("max_health = 10.0","max_health = 60.0").replace("move_speed = 45.0","move_speed = 0.0")
    t=re.sub(r'biomes = .*','biomes = Array[StringName]([])',t)
    (d/f"{id_}.tres").write_text(t)
fallen(0,"fire",G[0],["cross","bigger","steady","slow","fire","bolt"])
fallen(1,"frost",G[1],["cross","bigger","steady","slow","frost","bolt"])
fallen(2,"arc",G[2],["cross","bigger","steady","slow","lightning","bolt"])
BS=(R/"content/bosses/old_broom/old_broom.tscn").read_text()
def boss(look,face,staffs):
    id_=f"mourner_{look}"; d=R/f"content/bosses/{id_}"; d.mkdir(exist_ok=True)
    s=ES.replace("content/enemies/ember_imp/idle@2x.svg",f"art/mock/boss_{look}@2x.png").replace("EmberImp","Mourner").replace("position = Vector2(0, -14)","position = Vector2(0, -66)").replace("radius = 11.0","radius = 22.0\noffset = Vector2(0, -60)")
    s=s.split('[node name="Face"')[0].replace('script = ExtResource("1_actor")','script = ExtResource("1_actor")\nbody_offset = Vector2(0, -60)\nhand_offset = Vector2(0, -60)',1)
    (d/f"{id_}.tscn").write_text(s)
    subs="";ent=[]
    for i,(nm,cards,cd,wu) in enumerate(staffs):
        subs+=f'''[sub_resource type="Resource" id="s{i}"]
script = ExtResource("3_staff")
id = &"{id_}"
display_name = "{nm}"
slots = 12
draw = 1
wind_up = {wu}
cooldown = {cd}
max_mana = 400.0
mana_regen = 400.0

[sub_resource type="Resource" id="e{i}"]
script = ExtResource("4_entry")
staff = SubResource("s{i}")
cards = Array[StringName]([{", ".join('&"%s"'%c for c in cards)}])

'''
        ent.append(f'SubResource("e{i}")')
    (d/f"{id_}.tres").write_text(f'''[gd_resource type="Resource" script_class="EnemyBase" format=3]

[ext_resource type="Script" path="res://core/base/enemy_base.gd" id="1_base"]
[ext_resource type="PackedScene" path="res://content/bosses/{id_}/{id_}.tscn" id="2_scene"]
[ext_resource type="Script" path="res://core/base/staff_base.gd" id="3_staff"]
[ext_resource type="Script" path="res://core/base/staff_cards.gd" id="4_entry"]
[ext_resource type="Resource" path="res://content/enemies/profiles/post.tres" id="5_profile"]
[ext_resource type="Script" path="res://core/base/actor_stats.gd" id="9_stats"]

{subs}[sub_resource type="Resource" id="st"]
script = ExtResource("9_stats")
power = 1.0
mass = 20.0
spell_scale = 1.5

[resource]
script = ExtResource("1_base")
id = &"{id_}"
display_name = "The Last Mourner"
lore = "Nobody buried it, so it stayed to bury everyone else."
max_health = 1100.0
move_speed = 30.0
contact_damage = 0
scene = ExtResource("2_scene")
boss = true
stats = SubResource("st")
stagger = &"boss"
hit_color = Color(0.45, 0.9, 1, 1)
staffs = Array[ExtResource("4_entry")]([{", ".join(ent)}])
profile = ExtResource("5_profile")
biomes = Array[StringName]([&"{'yard' if look=='veil' else 'yard_'+look}"])
cost = 1
''')
# which staffs the boss has is swapped by the shot script through these variants
SETS={
 "veil":[("Vigil beams",["mirror","wheel","beam"],7,0.6),("Vigil ring",["nova","bigger","steady","slow","bolt"],0.8,0.4)],
 "waking":[("Beams",["cross","wheel","frost","beam"],7,0.6),("Spiral",["faster_casting","nova","bigger","steady","slow","frost","bolt"],0.0,0.4)],
 "rites":[("Ring",["faster_casting","nova","nova","bigger","steady","slow","bolt"],0.0,0.4)],
 "crook":[("a",["bolt"],2,0.6)],"spade":[("a",["bolt"],2,0.6)]}
for k,v in SETS.items(): boss(k,None,v) if k in("veil","crook","spade") else None
def variant(id_,v):
    boss(id_,None,v)
    p=R/f"content/bosses/mourner_{id_}/mourner_{id_}.tscn"; p.write_text(p.read_text().replace(f"boss_{id_}@2x",f"boss_veil@2x"))
variant("waking",SETS["waking"]); variant("rites",SETS["rites"])
# ---- rooms
STAND='script = ExtResource("8_prop")\nprop = ExtResource("%s")\n'
def room(id_,size,kind,shape,tombs,decor,players,enemies,sockets,light):
    d=R/f"content/rooms/crypt/{id_}"; d.mkdir(exist_ok=True)
    (d/f"{id_}.shape.json").write_text(json.dumps(shape,indent=1))
    o=['[gd_scene format=3]\n',f'[ext_resource type="PackedScene" path="res://content/rooms/crypt/{id_}/{id_}_ground.tscn" id="g"]',
     '[ext_resource type="Script" path="res://tools/prop_stand_in.gd" id="8_prop"]','[ext_resource type="Script" path="res://core/base/room_socket.gd" id="cb"]']
    for i in range(3): o.append(f'[ext_resource type="Resource" path="res://content/props/tombstone_{i}/tombstone_{i}.tres" id="ts{i}"]')
    names=sorted({x[0] for x in decor})
    for n in names: o.append(f'[ext_resource type="Texture2D" path="res://art/mock/{n}@2x.png" id="d_{n}"]')
    o.append('\n[node name="Room" type="Node2D"]\n\n[node name="Floor" parent="." instance=ExtResource("g")]\n\n[node name="Decor" type="Node2D" parent="."]\n')
    for k,(n,x,y) in enumerate(decor):
        o.append(f'[node name="D{k}" type="Sprite2D" parent="Decor"]\ntexture_filter = 1\nposition = Vector2({x}, {y})\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource("d_{n}")\n')
        if n=="lantern": o.append(f'[node name="L{k}" type="Marker2D" parent="Decor" groups=["light_spot"]]\nposition = Vector2({x}, {y-10})\nmetadata/light_tint = Color(0.5, 0.85, 1, 1)\nmetadata/light_reach = 72.0\n')
    o.append('[node name="PlayerSpawns" type="Node2D" parent="."]\n')
    for k,(x,y) in enumerate(players): o.append(f'[node name="Player{k+1}" type="Marker2D" parent="PlayerSpawns"]\nposition = Vector2({x}, {y})\n')
    o.append('[node name="EnemySpawns" type="Node2D" parent="."]\n')
    for k,(x,y) in enumerate(enemies): o.append(f'[node name="Enemy{k+1}" type="Marker2D" parent="EnemySpawns"]\nposition = Vector2({x}, {y})\n')
    o.append('[node name="Doors" type="Node2D" parent="."]\n\n[node name="Entry" type="Marker2D" parent="Doors"]\nposition = Vector2(%d, %d)\n'%(size[0]//2,size[1]-16))
    o.append('[node name="Props" type="Node2D" parent="."]\n')
    for k,(n,x,y) in enumerate(tombs): o.append(f'[node name="T{k}" type="Node2D" parent="Props"]\nposition = Vector2({x}, {y})\n'+STAND%f"ts{n}")
    for nm,x,y,f in sockets: o.append(f'[node name="Socket{nm}" type="Node2D" parent="."]\nposition = Vector2({x}, {y})\nscript = ExtResource("cb")\nfacing = {f}\n')
    (d/f"{id_}.tscn").write_text("\n".join(o))
    (d/"mist.tres").write_text((R/"content/rooms/crypt/boss_broom/boss_mist.tres").read_text().replace("thickness = 0.55","thickness = 0.6").replace("middle = 0.1","middle = 0.22").replace("0.7, 0.76, 0.94","0.66, 0.82, 0.92"))
    t=(R/"content/rooms/crypt/boss_broom/boss_broom.tres").read_text().replace("boss_broom/boss_mist.tres",f"{id_}/mist.tres").replace("boss_broom",id_)
    t=re.sub(r'display_name = .*','display_name = "Graveyard"',t).replace("ambient = 0.65","ambient = %s\ncover_fill = false"%light).replace("shade = Color(0.82, 0.88, 1, 1)","shade = Color(0.8, 0.93, 1, 1)").replace('biome = &"crypt"','biome = &"yard"')
    (d/f"{id_}.tres").write_text(t)
    r=subprocess.run([sys.executable,"tools/ground_shape.py",str(d/f"{id_}.shape.json")],capture_output=True,text=True); print(id_,r.returncode,(r.stdout+r.stderr)[-400:])
def shape(size,pins,bays,areas,seed): return {"about":"mock","size":size,"seed":seed,"edge":"crypt_edge","ground":"turf","void":"wall","keep_clear_round":28,
  "frame":{"inset":32,"corner":48,"wander":[10,14],"rough":[52,19,6],"seed":seed,"pins":pins,"bays":bays,"clear":{"round":28,"of":["PlayerSpawns","EnemySpawns","Props","Decor"]}},"areas":areas}
RG=[[80,0.10],[26,0.07],[9,0.04]]
def area(g,c,r,s): return {"ground":g,"centre":c,"radii":r,"rough":RG,"seed":s}
A=shape([768,448],[[728,192,768,256],[0,192,40,256],[512,0,576,40]],[[36,340,18],[732,110,18],[520,412,18],[240,36,18]],
 [area("earth",[384,246],[140,80],6),area("earth",[384,392],[62,48],9),area("earth",[138,152],[56,28],3),area("earth",[640,334],[58,30],4)],21)
tA=[(0,224,164),(1,316,112),(2,452,112),(0,548,164),(1,150,244),(2,236,304),(0,318,362),(1,452,362),(2,540,304),(0,616,232),(2,116,344),(1,664,140)]
dA=[("tree",104,86),("fence0",186,54),("fence0",218,54),("fence1",250,54),("fence0",580,54),("fence1",612,54),("fence0",644,54),("lantern",276,66),("lantern",500,66),("lantern",74,280),("lantern",694,290),
 ("grave",138,156),("grave",640,336),("stuck0",190,206),("stuck1",590,176),("stuck2",272,232),("stuck0",502,238),("stuck1",384,142),("stuck2",200,372),("stuck0",566,378),("lying0",304,176),("lying1",486,306),("lying0",668,208),("lying1",132,300),("stub",436,176),("stub",350,318),("stub",84,200),("stub",520,104)]
room("yard_boss",[768,448],"boss",A,tA,dA,[(288,394),(352,394),(416,394),(480,394)],[(384,262),(96,130),(690,100),(96,310),(690,250)],[("East",736,224,1),("West",32,224,3),("North",544,32,0)],0.62)
B=shape([704,416],[[664,160,704,224],[0,160,40,224]],[[200,384,18],[500,36,18]],[area("earth",[352,210],[340,30],5),area("earth",[190,120],[50,28],3),area("earth",[540,320],[52,28],4),area("earth",[350,300],[46,26],8)],14)
tB=[(0,120,120),(1,250,108),(2,330,108),(0,410,108),(1,560,116),(2,140,300),(0,230,310),(1,430,310),(2,620,290)]
dB=[("tree",600,86),("tree",86,330),("fence0",290,56),("fence0",322,56),("fence1",354,56),("fence0",386,56),("lantern",210,196),("lantern",486,196),("grave",190,124),("grave",540,324),("grave",350,302),("stuck0",290,150),("stuck1",470,130),("stuck2",280,330),("stuck0",600,230),("stuck1",90,220),("lying0",400,170),("lying1",160,250),("lying0",470,270),("stub",350,150),("stub",250,260),("stub",560,190)]
room("yard_room",[704,416],"fight",B,tB,dB,[(150,210),(190,240),(190,180),(230,210)],[(560,220),(520,150),(420,240),(620,180)],[("East",672,192,1),("West",32,192,3)],0.66)
