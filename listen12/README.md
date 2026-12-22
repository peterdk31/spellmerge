# Listening round 12: sharper and lighter

`sharp_round12b.mp4` (2:42; it replaces `sharp_round12.mp4`, where six takes put their loud part late). Each sound twice (two of its variants): the game's now, then three new takes; then fights. Alone, every sound is equally loud, so only its character differs. In the fights each keeps the level its file has now.

## What each take is

| | 1 | 2 | 3 |
| --- | --- | --- | --- |
| Dash | one whip of air | a snap, then sliced air | a burst of air, its end zipping off |
| Coin | one coin, two small bounces | two coins chinking | a coin tumbling to rest |
| Basic cast | a tight snap of air | a quick flick | a small wooden click |
| Basic hit | a slap | a knock | a punch |
| Bolt cast | a crack and rushing air | a taut string let go | a crack and a brighter rush |
| Bolt hit | a crack with a body | a thwack on wood | a knock, the rest flying on |
| Enemy death | a hard snap, a puff of air | a snap, air rushing up | a snap, two pieces landing |

Fire: **A** a flame that catches (flame first, crackle as spice), **B** a few clean snaps (hardly any flame), **C** a sear like a struck match, then a flare.

## What is really heard of fire in the game (main ee9a3fc)

- **Cast:** `fire_hint` is baked at -30 and played 6 dB lower: 3 dB under the Bolt's cast (-33).
- **Hit:** nothing of fire. A fire Bolt plays `bolt_hit` alone.
- **Burn:** a burning enemy is silent (`feel_preset.gd`, kind `status`, sound `&""`). `fire_hum` plays under a held beam only.
- **Every placed sound** is heard 6 dB under its baked level: Godot's 2D player halves a sound at the picture's middle on each side (measured: -6.0 dB each; 300 px right -8.4 and -6.3). Music and flat voices play at full.
- So "A FIRE BOLT, now, not buried" uses the approved campfire files at the cast's and hit's level, with the burn heard. It needs game code as well as sounds, and so do A, B and C.

The fights follow the game's rules (falloff, pan, jitter, levels) in a script; they are not recorded from the game. The voice limit is left out.

## "Sharper and lighter" in numbers (a first proposal, until the owner has picked)

Measured by `lab/crisp.py` on the baked file.

| | Now | Aim |
| --- | --- | --- |
| Front (to within 3 dB of the top) | blows 1 to 3 ms, dash 84 ms | blows under 1 ms, casts under 5 ms, moving air under 6 ms |
| Energy above 2 kHz | 0.4 to 4% | blows and casts 15 to 40%, moving air 40 to 75%, small metal 70% and up |
| Energy above 5 kHz | under 1% | under 20%; more is hiss |
| Events in one sound | 1 to 21 | 1; 2 or 3 only when the thing itself bounces or lands |
| 95% of the energy is in by | 31 to 340 ms | hits 15 to 50 ms, casts 25 to 60 ms, dash under 80 ms, a death under 160 ms |
| Below 120 Hz | up to 56% | under 5% for small sounds |

Takes outside it: Bolt cast 2 and cast 3 are at or under 15% above 2 kHz, Bolt casts 1 and 3 and Bolt hit 3 over 40%; coin 1 and 3 have a little over 20% above 5 kHz.

**The attack carries the sound** (`lab/front.py`): weighted as the ear hears it, the level is within 6 dB of its top inside 10 ms, and nothing swells into the blow. Every new take gets there within 7 ms, and the same through SBC, the plain Bluetooth codec (328 and 200 kbit/s). The dash in the game now takes 22 ms (28 through SBC); the other sounds in this round already take under 4 ms, so their files' fronts are quiet or dark rather than late.

Grit stays for what crumbles: stone, a dying staff. A flame must flicker (its level moving 20 dB or more within a second or two), or it is heard as static.
