# Sound, made again: the physical engine

**Status (2026-12-22): done.** Every sound and every piece of music in the game is made by the physical engine; the first engine is gone. What is left is the owner's listening, in the game (below).

**The owner (2026-12-21):** "The music and audio effects is sounding too analog and too high pitched. I think we just need to go in a completely new direction with much much higher quality music and audio effects." And: "Can't you just do them better using out current approach?" So still made from code, with no recording and no outside service: dark orchestral music, and effects that are heavy and real. All of it is replaced.

The engine is `tools/acoustic/`; how to use it and how to make a good sound: [tools/README.md](../../tools/README.md), "Sound". What a sound must be: [docs/STYLE.md](../STYLE.md), "Sound". The batches, who heard what and when: [docs/history/sound-remake.md](../history/sound-remake.md).

## For the owner to hear in the game

Everything else was heard and approved on 2026-12-22. These are in, and are heard as the game is played:

- the elements' voices and card effects (`*_hint` and `*_hum` of storm, void, water and mend, `blast_boom`, `siphon_pull`, `zap_crack`);
- the reactions (`reaction_*`, `hit_reaction`);
- the carriers that stay or stream (beam, black hole, pool, portal, rune, spray, swap, teleport, wall);
- rooms, spawns and the hub's events (`amb_*`, `awaken_pulse_*`, and what rises, wakes and breaks there);
- menus, pickups and loot ("None. I'll listen ingame").

## What new sounds start from

- **Fire** is grown from the one the owner knew as fire, a campfire: crackle with silence between, and little flame (`acoustic/fire.py`). The spell catching is `fire_hint`, the held burn `fire_hum` and `broom_burning`, the fireball `broom_ignite`. The approved **fire hit** has no id of its own yet: a crackle whose `rate` falls from 80 to 10 within 0.3 s, with `snaps` `[[0, 1], [0.009, 0.8], [0.03, 0.6], [0.075, 0.5]]` and `deep` 1.6, over a flame at -22 dB. Every reaction with fire in it starts from it.
- **Wind** is two sources the owner picked (2026-12-22; the first wind "doesn't sound good", the engine's other new voices do): `wind_gaps`, past posts and gaps, for rooms with walls and for ruins (heard in an `open` room of 1.6 s at -12), and `wind_open`, over open ground, for wide, open places (1.2 s at -20: more room blurs it into static). A third, a storm's gust howling through a gap, was not chosen: a spell that needs wind is built on these two.
- **The elements' voices** (a sound with an element in it starts from these, so it stays in the family):
  - **Fire:** `crackle`, dense where it takes and thinning to silence, with a `flame` well under it (16 to 22 dB; 10 where it burns on).
  - **Frost:** `breaks` running out from about 600 Hz up to 3.6 kHz over an `ice` body's low knock (about 310 Hz) and a low `push`; held, ice in `chatter`, sticking and slipping, with a crack now and then.
  - **Lightning:** the `lightning` blow, dry and small (`size` 2.2 to 2.8), which has its own low blow in it; a zap adds a sharp `shot` for its snap and a `push` under it. Held, bare `chatter` in bouts.
  - **Storm:** one `shove` of air, `wind_gaps` (`pitch` 66 to 74) going by after it, and what it knocks about: `flaps` of cloth, wood in `chatter`.
  - **Water:** `splash` (`size` about 0.7, little `spray`) over a low `push`, and big slow bubbles after it (`water` from 150 to 950 Hz, `wash` 0); held, bubbles first and short `surge` waves 4 dB under them.
  - **Void:** `hollow` (`pitch` 84 to 150, sinking) swelling out of nothing and stopping dead, a low `push` and a `stone` body shutting where it stops, then silence; held, a stone drawn in now and then.
  - **Mend:** low `harp` strings (A2 to A3) over a soft heartbeat (`skin` or `hide` at about 60 Hz), a `wood` body under the first of them.
- **A reaction** is its two elements' voices with one doing something to the other, told apart by what happens when: `reaction_shatter` ends in pieces, `reaction_thaw` in drops, `reaction_stillness` in nothing. They sit 5 dB under their family (`reaction_discharge` 6), as several go off at once.
- **The carriers that stay:** a beam held is `thrum`, thunder that does not leave off, 6.5 dB under its family: the game plays one hum a caster, and up to four at once must leave a fight's blows over them. A black hole is boulders (`rolling`) in all it does: they start to roll as it opens, go round while it is held, a meal rattles down the funnel, and it shuts when all of it goes in. A portal is a stone door hauled aside, a swap a rope and two landings, a teleport one dry clap of air.
- **Master ends in a limiter** (`default_bus_layout.tres`) that holds only the peaks of many blows at once. On the desktop only: the web build plays sounds as samples (Godot's default there), which pass no bus effect, so the levels must be right without it.
- **`staff_graveyard`** was written for the hub: "I really like the music now! It might just be a bit too dramatic for just the hub (the choir and all). But keep this as piece for a graveyard of the fallen staffs. A new boss location." Nothing plays it until that place is built (`WAITING_MUSIC`, tests/sound_room/sound_names.gd).
