Throwaway prototype for docs/milestones/hub-awakening.md's mockups (never merged). The shots are the
real game (Godot 4.7.2, Compatibility renderer, the real hub, wizards, void, rim and Feel's light).
v10: the island is a throwaway shape (shapes/small.shape.json: smaller, no cracks) baked by the real
tools/ground_shape.py; shapes/subs.shape.json (four islets) and grown.shape.json the growth overviews.
proto_art.py writes the rune field (ground and mask, from the baked floor), the Runekeeper, the
great rune circle, the Armory and campfire stand-ins, the void's depth layers and the bridges to
proto/hub_awakening/; proto_hub_awakening.gd has the shared staging, proto_hub_v10.gd (-- small,
-- subs, -- grown) takes the shots, proto_spell_runes.gd the spells shot.
  cp shapes/small.shape.json content/rooms/hub/hub.shape.json && python3 tools/ground_shape.py content/rooms/hub/hub.shape.json
  python3 proto_art.py . proto/hub_awakening small
  xvfb-run godot --path . --rendering-method gl_compatibility --fixed-fps 60 --script res://tests/screenshots/proto_hub_v10.gd -- small

The comparison (2026-12-03): `-- small runes` or `-- small motes` (proto_hub_v10.gd, proto_spell_runes.gd)
draws the rune field or the mote field (ground_black.png, mote_mask.png; field.gdshader mode 1).
The hybrid (the owner's pick, 2026-12-03): `-- small hybrid` (hybrid_mask.png: the motes and the places' rune rings; field.gdshader mode 2). The awakening_* shots are the hybrid.
