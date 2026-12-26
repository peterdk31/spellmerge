import base64, io
from PIL import Image
def uri(im):
    b=io.BytesIO(); im.save(b,"PNG"); return "data:image/png;base64,"+base64.b64encode(b.getvalue()).decode()
def scene(who, step, box):
    im=Image.open(f"cup_{who}_{step}.png").convert("RGBA"); im.alpha_composite(Image.open(f"{who}_{step}_eyes.png"),(444,88)); return im.crop(box)
def pic(im,k): return f'<img src="{uri(im)}" style="width:{im.width*k}px;height:{im.height*k}px">'
D=[("A","The Stirrer","stirrer","A tiny silver wand that stirred the wizard's tea. Its lump of sugar is still on its head, and the tea bag's label hangs round its neck. It is brown up to where the tea stood. <b>Thrown out</b> the week the wizard gave up sugar.","Fusses about the time. Has kept every four o'clock since.",
 ["Is it four yet? I have a cup to stir at four.","The wizard gave up sugar. I came with the sugar.","There is some tea left. It has a skin on it."],"The new one stands by the desk. It has never had tea.",
 "<b>Cold tea or the lump of sugar.</b> The tea is a Healing potion (heals 30). The sugar is a Vigor potion (5 more max health, heals 25).",True),
("B","The Honey Dipper","dipper","A grooved stick for the honey pot, with the honey still on it. Whatever it touched has stuck: a button, a coin, the corner of a letter. <b>Thrown out</b> because the wizard could not get it off his hand.","Cannot let go of anything, and is sorry about it.",
 ["Don't shake hands. I still have the last one's button.","The wizard went off honey. I went off the table.","Pull hard. One of these must be yours."],"Nothing sticks to the new one upstairs. I have tried.",
 "<b>Something that stuck.</b> Each player pulls off one of two small things, dealt by the run's seed: a card, a reroll or a few coins.",False),
("C","The Match","match","A match as long as you are, burnt halfway down, with one red ember left. <b>Thrown out</b> after one pipe. The wizard has a whole box of them.","Short-tempered. Did one thing in its life and tells you about it.",
 ["One pipe. I lit one pipe, and it was a bad pipe.","Mind my head. It may still be hot.","I had a whole box of brothers. Ask him where they are."],"The lamp down the hall put me out. I was talking.",
 "<b>Its last spark.</b> A Fire card, or a few coins if you have no use for fire.",False)]
for d in D:
    for l in d[5]+[d[6]]: assert len(l)<=60,(len(l),l)
cols=""
for L,name,who,what,how,lines,hint,gift,rec in D:
    big=scene(who,2,(478,100,738,436))
    steps="".join(f'<figure>{pic(scene(who,i,(530,160,700,336)),1)}<figcaption>{c}</figcaption></figure>' for i,c in enumerate(["1. Eyes in the cup","2. Peeks out","3. Comes up"]))
    cols+=f'''<section class="{'rec' if rec else ''}"><h2>{L}. {name}{'<i>I would take this one</i>' if rec else ''}</h2>
<div class="big">{pic(big,2)}<div class="say">{lines[0]}</div></div><div class="steps">{steps}</div>
<p>{what}</p><p><u>How it talks</u> {how}</p><ul>{"".join(f"<li>{l}</li>" for l in lines[1:])}<li>{hint} <em>(the hint)</em></li></ul><p><u>Its gift</u> {gift}</p></section>'''
html=f'''<meta charset=utf-8><style>body{{margin:0;background:#17101a;color:#eadfce;font:19px/1.42 "DejaVu Sans",sans-serif;padding:34px;width:1652px}}
h1{{font-size:34px;margin:0 0 6px}}.top{{margin:0 0 22px;color:#c6b7a6}}main{{display:flex;gap:26px}}section{{width:520px;background:#221824;padding:0 0 14px;border:3px solid #3a2a38}}section.rec{{border-color:#d8a848}}
h2{{font-size:25px;margin:12px 16px}}h2 i{{font:15px "DejaVu Sans";color:#17101a;background:#d8a848;padding:3px 9px;margin-left:12px;vertical-align:3px}}img{{image-rendering:pixelated;display:block}}
.big{{position:relative;height:672px;overflow:hidden}}.say{{position:absolute;left:22px;top:18px;max-width:330px;background:#1b1420ee;border:2px solid #b8923a;border-top:4px solid #f2c230;padding:7px 12px;font-size:18px}}
.steps{{display:flex;gap:4px;margin-top:4px}}figure{{margin:0}}figcaption{{font-size:15px;text-align:center;color:#c6b7a6;padding:4px}}p{{margin:10px 16px}}ul{{margin:8px 16px 8px 36px;padding:0}}li{{margin:3px 0}}u{{text-decoration:none;color:#e2a94a;font-weight:bold}}em{{color:#c6b7a6}}
.foot{{display:flex;gap:26px;margin-top:26px}}.foot div{{flex:1;background:#221824;padding:12px 18px}}</style>
<h1>Who lives in the wizard's cup?</h1><p class="top">Drawn in the Corridor, after the fight, with its candles lit. The words in the box are its first line.</p><main>{cols}</main>
<div class="foot"><div><u>Where and when (I would do this)</u><br>It lives in one cup in each castle: in the Corridor or the Kitchen, picked by the run's seed. During the fight it stays down and nothing shows. When the room is won and the candles light, two eyes open in the cup. Walk up and it climbs out.</div>
<div><u>The other way</u><br>A cup in the Broom Cupboard, the rest room before the last fight. No fight there at all, and nobody can miss it. But that room is already full of things to look at, and finding somebody in a cup you just hid behind is the better surprise.</div>
<div><u>The same for all three</u><br>Every player gets their own gift and nobody waits for anybody. It ducks when a shot comes near or somebody runs at it, and looks out again. It adds no collision, and its words close as you walk off.</div></div>'''
open("sheet.html","w").write(html)
