# The mockups' source (throwaway, not for merging)

A starting point for GY9, not finished code.

- `spirit.gdshader`: the Mourner as light, `look` 0 (D, the Shroud), 1 (E, the Grave Flame), 2 (F, the Willow); `ghost` 0 to 1 is ghost form, `echo` an afterimage, `lag` how its lower part trails. The 0.82 in it is the size chosen for today's camera.
- `spirit.gd`: what is round it: the staff's pieces (`sp_*@2x.png`), soft glows, wisps, afterimages, and a light spot remade each frame (a mock's shortcut; the game has carried lights).
- `mock_*.py`, `shot_yard.gd`: the art, the rooms and the camera script. `camera_cover.py`, `safe_floor.py`: the plan's two calculations.

Run only on the OpenGL renderer so far, not on Mobile. Its cost is not measured, and it allocates every frame.
