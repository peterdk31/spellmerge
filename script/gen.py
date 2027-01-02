import json,subprocess,sys,os
P=sys.argv[1]; os.chdir(P)
PART='res://gameplay/actor/staff_part.gd'; MOM='res://gameplay/actor/moment_part.gd'
swing=dict(whip=5.0,flinch=240.0,stiffness=150.0,damping=7.0,flutter=1.2,fling=1.8)
E={
'root_stave':dict(name='Root Stave',hit=13.5,hp=16,speed=34,cost=3,depth=1,manner='winding',face=(-5,-29),glow='Color(0.706,0.91,0.165,1)',
  parts=[('roots_left',dict(swing,opens=-26.0,snap=300.0)),('roots_right',dict(swing,opens=26.0,snap=-300.0,phase=0.5)),('stem',dict(fling=0.9)),('knot',dict(fling=1.4))],
  staffs=[dict(cards=['slow','burrow'],wind=0.7,cd=0.0,mana=120.0)],
  plan=dict(staffs='0',seconds=1.1,pause=4.4,within=130.0,once=True,follows=True,sees=True),open=(2.2,1.5),off=90.0,
  stance_open=dict(lean=16.0,sinks=0.28,shakes=5.0,rate=2.4,shakes_from=0.1,mood=4),stance_wind=dict(sinks=0.14,shakes=2.0,rate=8.0,shakes_from=0.4)),
'glare_rod':dict(name='Glare Rod',hp=10,speed=32,cost=4,depth=1,manner='stray',face=(-5,-37),glow='Color(1,0.953,0.651,1)',
  parts=[('rod',dict(fling=0.9)),('stone',dict(swing,opens=-8.0,opens_from_aim=True))],
  staffs=[dict(cards=['pierce','pierce','bigger','beam'],wind=1.3,cd=0.0,mana=160.0,pours=True)],
  plan=dict(staffs='0',seconds=2.3,pause=1.0,within=215.0,follows=True,drags=16.0,sees=True),open=(1.8,1.5),off=150.0,lock=0.5,lanes=True,
  stance_open=dict(lean=14.0,sinks=0.18,mood=4)),
'rune_stave':dict(name='Rune Stave',hp=12,speed=36,cost=3,depth=1,manner='stray',face=(-5,-30),glow='Color(1,0.635,0.235,1)',
  parts=[('stem',dict(fling=0.9)),('head',dict(fling=1.4))]+[(n,dict(whip=8.0,hang=0.6,stiffness=70.0,damping=4.0,flutter=6.0,flutter_rate=0.5+0.1*i,phase=0.3*i,fling=2.4,at_cast=2,cast_in=0.05,cast_for=2.2,cast_out=0.7,grows_back=True)) for i,n in enumerate(['stone_left','stone_top','stone_right'])],
  staffs=[dict(cards=['on_expire','plus_two','lob','rune'],wind=0.8,cd=1.0,spread=50.0)],
  plan=dict(staffs='0',seconds=1.2,pause=1.6,within=190.0,once=True,follows=True,sees=True),open=(2.4,1.5),off=120.0,
  stance_open=dict(sinks=0.1,lean=-8.0,mood=4)),
'hush_staff':dict(name='Hush Staff',hp=13,speed=32,cost=4,depth=2,manner='stray',face=(-5,-26),glow='Color(0.435,0.863,0.753,1)',
  parts=[('stem',dict(fling=0.9)),('hoop',dict(swing,opens=-10.0,opens_from_aim=True)),('collar',dict(fling=1.4))],
  staffs=[dict(cards=['field'],wind=0.7,cd=3.6),dict(cards=['bolt'],wind=0.25,cd=0.1,mana=60.0)],
  plan=dict(staffs='0, 1',gap=0.9,seconds=3.3,pause=1.0,within=190.0,sees=True),open=(1.8,1.5),off=130.0,
  stance_open=dict(sinks=0.16,lean=12.0,mood=4)),
'whirl_rod':dict(name='Whirl Rod',hp=14,speed=38,cost=3,depth=0,manner='heavy',face=(-5,-37),glow='Color(0.957,0.945,0.918,1)',
  parts=[('pole',dict(fling=0.9)),('wheel',dict(fling=1.8,opens=-150.0,snap=-900.0,stiffness=60.0,damping=4.0,at_cast=2,cast_in=0.03,cast_for=2.5,cast_out=0.6,grows_back=True)),('hub',dict(fling=1.4))],
  staffs=[dict(cards=['reach','bigger','saw'],wind=0.8,cd=1.0)],
  plan=dict(staffs='0',seconds=1.1,pause=0.8,within=230.0,once=True,follows=True,sees=True),open=(2.3,1.5),off=130.0,lanes=True,
  stance_open=dict(sinks=0.16,lean=10.0,mood=4)),
'twain_staff':dict(name='Twain Staff',hit=14.0,hp=12,speed=42,cost=3,depth=1,manner='springing',face=(-5,-36),glow='Color(1,0.635,0.235,1)',
  parts=[('stem',dict(fling=0.9)),('hook_down',dict(swing,opens=-24.0)),('hook_up',dict(swing,opens=-24.0,phase=0.5)),('block',dict(fling=1.4))],
  staffs=[dict(cards=['swap'],wind=0.9,cd=1.0,mana=40.0)],
  plan=dict(staffs='0',seconds=1.3,pause=1.0,within=140.0,once=True,follows=True,sees=True),open=(1.9,1.5),off=90.0,lock=0.25,lanes=True,
  stance_open=dict(whirls=1.4,sinks=0.08,mood=4)),
'brand_stave':dict(name='Brand Stave',hit=14.5,hp=14,speed=32,cost=4,depth=1,manner='stray',face=(-5,-32),glow='Color(1,0.635,0.235,1)',
  parts=[('stem',dict(fling=0.9)),('fire',dict(swing)),('bar',dict(fling=1.4))],
  staffs=[dict(cards=['fence','broadside','broadside','broadside','plus_two','slow','fire','bolt'],wind=1.0,cd=1.0,mana=160.0)],
  plan=dict(staffs='0',seconds=1.3,pause=1.6,within=200.0,once=True,follows=True,sees=True),open=(2.2,1.5),off=140.0,
  stance_open=dict(sinks=0.16,lean=12.0,mood=4)),
'tide_rod':dict(name='Tide Rod',hp=13,speed=36,cost=4,depth=1,manner='stray',face=(-5,-31),glow='Color(0.769,0.965,0.949,1)',
  parts=[('spark',dict(swing)),('stem',dict(fling=0.9)),('orb',dict(fling=1.4))],
  staffs=[dict(cards=['on_expire','spill','water','lob','skyfall','spill','lightning','bolt'],wind=0.8,cd=5.0,mana=160.0)],
  plan=dict(staffs='0',seconds=2.4,pause=2.4,within=170.0,once=True,sees=True),open=(2.6,1.5),off=110.0,
  stance_open=dict(sinks=0.16,lean=-10.0,mood=4)),
'hoar_stave':dict(name='Hoar Stave',hit=13.0,reach=28.0,hp=14,speed=34,cost=3,depth=0,manner='heavy',face=(-5,-28),glow='Color(0.769,0.965,0.949,1)',
  parts=[('shard',dict(fling=1.8,at_cast=2,cast_in=0.05,cast_for=4.4,cast_out=0.6,grows_back=True)),('fan',dict(swing)),('stem',dict(fling=0.9)),('knot',dict(fling=1.4))],
  staffs=[dict(cards=['totem','slow','frost','bolt'],dmg=0.9,wind=0.8,cd=3.5,mana=120.0)],
  plan=dict(staffs='0',seconds=1.1,pause=2.2,within=150.0,once=True,follows=True,sees=True),open=(4.2,1.5),off=130.0,
  stance_open=dict(sinks=0.2,lean=8.0,mood=4)),
}
def v(x):
    if isinstance(x,bool): return 'true' if x else 'false'
    return repr(x)
def sub(id,ext,d): return f'[sub_resource type="Resource" id="{id}"]\nscript = ExtResource("{ext}")\n'+''.join(f'{k} = {x if isinstance(x,str) else v(x)}\n' for k,x in d.items())+'\n'
only=sys.argv[2:] or list(E)
for i in only: os.makedirs(f'content/enemies/{i}',exist_ok=True)
subprocess.run(['python3','tools/enemy_art.py',*only],check=True,stdout=subprocess.DEVNULL)
for i in only:
    e=E[i]; D=f'content/enemies/{i}'; places=json.load(open(f'{D}/places.json'))
    cue=i+'_open'
    st=[('so',dict(when=2,cue=f'&"{cue}"',**e['stance_open']))]+([('sw',dict(when=0,**e['stance_wind']))] if 'stance_wind' in e else [])
    t='[gd_scene format=3]\n\n'+''.join(f'[ext_resource type="Script" path="res://gameplay/{p}.gd" id="{k}"]\n' for k,p in dict(actor='actor/actor',health='actor/health',hurtbox='actor/hurtbox',contact='actor/contact',mover='actor/mover',caster='actor/caster',ai='ai/ai',look='ai/creature_look',stance='actor/staff_stance',face='actor/face',part='actor/staff_part',moment='actor/moment_part').items())
    t+=f'[ext_resource type="Resource" path="res://content/enemies/manners/{e["manner"]}.tres" id="manner"]\n'
    t+=''.join(f'[ext_resource type="Texture2D" path="res://{D}/{n}@2x.png" id="art_{n}"]\n' for n,_ in e['parts'])+'\n'
    t+=''.join(sub(k,'stance',d) for k,d in st)
    t+=f'[node name="Body" type="Node2D"]\nscript = ExtResource("actor")\n'+(f'staff_reach = {e["reach"]}\n' if 'reach' in e else '')+'\n'
    for n,s,x in [('Health','health',''),('Hurtbox','hurtbox',f'radius = {e.get("hit",11.0)}\n'),('Contact','contact',''),('Mover','mover',''),('Caster','caster',''),('AIController','ai','')]:
        t+=f'[node name="{n}" type="Node" parent="."]\nscript = ExtResource("{s}")\n{x}\n'
    t+='[node name="CreatureLook" type="Node2D" parent="." node_paths=PackedStringArray("sprite")]\nscript = ExtResource("look")\nsprite = NodePath("../Sprite")\nmanner = ExtResource("manner")\nstances = Array[ExtResource("stance")](['+', '.join(f'SubResource("{k}")' for k,_ in st)+'])\n\n'
    t+='[node name="Sprite" type="Sprite2D" parent="."]\ntexture_filter = 1\nposition = Vector2(0, -14)\n\n'
    for n,d in e['parts']:
        p=places[n]
        t+=f'[node name="{n.title().replace("_","")}" type="Sprite2D" parent="Sprite"]\nuse_parent_material = true\nposition = Vector2({p["position"][0]}, {p["position"][1]})\ntexture = ExtResource("art_{n}")\noffset = Vector2({p["offset"][0]}, {p["offset"][1]})\nscript = ExtResource("{"moment" if "at_cast" in d else "part"}")\n'+''.join(f'{k} = {v(x)}\n' for k,x in d.items())+'\n'
    t+=f'[node name="Face" type="Node2D" parent="."]\nscript = ExtResource("face")\nstyle = 4\nresting_mood = 2\nanchor = Vector2({e["face"][0]}, {e["face"][1]})\nglow = {e["glow"]}\n'
    open(f'{D}/{i}.tscn','w').write(t)
    r='[gd_resource type="Resource" script_class="EnemyBase" format=3]\n\n'+''.join(f'[ext_resource type="Script" path="res://core/base/{p}.gd" id="{k}"]\n' for k,p in dict(base='enemy_base',staff='staff_base',entry='staff_cards',profile='ai_profile',plan='attack_plan',opening='attack_opening').items())+f'[ext_resource type="PackedScene" path="res://{D}/{i}.tscn" id="scene"]\n\n'
    for n,s in enumerate(e['staffs']):
        d=dict(id=f'&"{i}"',display_name=f'"{e["name"]}\'s staff {n+1}"',slots=len(s['cards']),draw=1,wind_up=s['wind'],cooldown=s['cd'],spread=s.get('spread',0.0),max_mana=s.get('mana',80.0),mana_regen=s.get('mana',80.0)/2)
        if s.get('pours'): d['pours']=True
        if 'dmg' in s: d['damage_mult']=s['dmg']
        r+=sub(f's{n}','staff',d)+sub(f'e{n}','entry',dict(staff=f'SubResource("s{n}")',cards='Array[StringName](['+', '.join(f'&"{c}"' for c in s['cards'])+'])'))
    r+=sub('op','opening',dict(cue=f'&"{cue}"',seconds=e['open'][0],takes=e['open'][1]))
    pl=dict(e['plan']); pl['staffs']=f'PackedInt32Array({pl["staffs"]})'; pl['opening']='SubResource("op")'
    r+=sub('pl','plan',pl)
    r+=sub('pr','profile',dict(name=f'"{i}"',aggression=0.6,caution=0.3,lead=0.0,dodge=0.2,stands_off=e['off'],aim_lock=e.get('lock',0.0),attack_first=0.6,attack_plans='Array[ExtResource("plan")]([SubResource("pl")])'))
    r+=f'[resource]\nscript = ExtResource("base")\nid = &"{i}"\ndisplay_name = "{e["name"]}"\nmax_health = {float(e["hp"])}\nmove_speed = {float(e["speed"])}\ncontact_damage = 0\nshows_lanes = {v(e.get("lanes",False))}\nscene = ExtResource("scene")\nstaffs = Array[ExtResource("entry")](['+', '.join(f'SubResource("e{n}")' for n in range(len(e['staffs'])))+f'])\nprofile = SubResource("pr")\nbiomes = Array[StringName]([&"crypt"])\ncost = {e["cost"]}\nmin_depth = {e["depth"]}\ncoins = 2\ncoins_most = 3\n'
    open(f'{D}/{i}.tres','w').write(r)
    al=json.load(open('content/enemies/ember_imp/assets.json'))
    json.dump(dict(assets=[dict(al['assets'][0],path=f'{D}/{n}@2x.png') for n,_ in e['parts']]),open(f'{D}/assets.json','w'),indent=1)
