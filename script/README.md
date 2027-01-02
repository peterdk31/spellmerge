Throwaway mockups for docs/milestones/crypt-enemies.md. Not for merging.

`<id>.py` are the bodies (tools/enemy_parts), `gen.py` writes the throwaway enemies, `mock_foes.gd` films them, `apng.py` and `mksheet.py` make the pictures.

Two patches in the throwaway copy, for Root Stave only:
- gameplay/ai/ai.gd, `_thinks_every_tick`: also true while `actor.fade.is_tunnelling()`.
- gameplay/feel/sink_look.gd, `has_parts`: a `BodyPart` counts only with `buried` above 0.
