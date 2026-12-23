Throwaway mockup scripts for docs/milestones/third-place.md, not for merging. Run in a copy of the repository. After mock_build3.py some numbers (the lit room's light, the candles' reach, the boss's min_depth) were set by hand, and the AI's think was switched off.

## Second round (pictures 06 to 10, 2026-12-23)

After the owner chose the beach and jungle, the castle gardens and the castle. `mock_art4.py` and `mock_art5.py` draw the sprites, `mock_build4.py <beach|jungle|boss|garden|castle>` makes one room each (it writes the grounds, props and enemies of all five every time), and `shot_third.gd` takes the pictures (`-- beach`, `jungle`, `castaway`, `garden`, `castle`). `mock_art4.py` and `mock_art5.py` need `mock_art3.py` beside them.
