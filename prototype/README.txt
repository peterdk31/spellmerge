Throwaway prototype for docs/milestones/hub-awakening.md's mockups (never merged). The shots are the
real game (Godot 4.7.2, Compatibility renderer, the real hub, wizards, void, rim and Feel's light),
with the plan's new pieces drawn by these files: proto_art.py writes the rune field (ground and
mask), the Runekeeper and the great rune circle to proto/hub_awakening/; proto_hub_awakening.gd
(put in tests/screenshots/) stages and takes the shots; field.gdshader lights the field's runes from
the rings and the wizards' trails; ring.gd draws a ring.
  python3 proto_art.py . proto/hub_awakening
  xvfb-run godot --path . --rendering-method gl_compatibility --fixed-fps 60 --script res://tests/screenshots/proto_hub_awakening.gd
  (and proto_spell_runes.gd, extending it, for the spells shot h)
