# SPDX-License-Identifier: GPL-3.0-or-later
"""The rooms' scenes hold no large picture (tools/near_pictures.py)."""
import re
import unittest

from near_pictures import COLOURS, NEAR, REGION, ROOT, coloured, held, off_the_pages, rewritten, lacks_colours, resized, scenes

NODE = '[gd_scene format=3]\n\n[ext_resource type="Texture2D" path="res://%s" id="big"]\n\n[node name="A" type="Sprite2D"]\ntexture = ExtResource("big")\n%s'
BIG = "content/rooms/castle/lying/dial@2x.png"


class NearPictures(unittest.TestCase):
    def test_no_room_holds_a_large_picture(self) -> None:
        off = off_the_pages(ROOT)
        self.assertGreater(len(off), 5)
        for scene in scenes(ROOT):
            self.assertFalse(lacks_colours(scene.read_text()), f"{scene.relative_to(ROOT)}: its floor's colours: python3 tools/near_pictures.py")
            large = [path for _, path, _, _ in held(scene.read_text(), ROOT, off)]
            self.assertEqual(large, [], f"{scene.relative_to(ROOT)}: python3 tools/near_pictures.py")

    def test_one_that_does_is_rewritten_once(self) -> None:
        off = off_the_pages(ROOT)
        new = rewritten(NODE % (BIG, ""), ROOT, off)
        self.assertNotIn("Texture2D", new)
        self.assertIn(f'path = "res://{BIG}"', new)
        self.assertIn('texture = SubResource("near_big")', new)
        self.assertEqual(rewritten(new, ROOT, off), new)

    def test_a_repeated_one_is_left(self) -> None:
        text = NODE % (BIG, "region_enabled = true\nregion_rect = Rect2(0, 0, 9000, 40)\n")
        self.assertEqual(rewritten(text, ROOT, off_the_pages(ROOT)), text)

    def test_every_near_picture_is_its_files_size(self) -> None:
        for scene in scenes(ROOT):
            text = scene.read_text()
            near = [found[0] for found in NEAR.finditer(text)]
            self.assertEqual(text.count('ExtResource("near_picture")'), len(near), f"{scene.relative_to(ROOT)}: a near picture without its path")
            self.assertTrue(all(REGION.search(block) for block in near), f"{scene.relative_to(ROOT)}: a near picture without its region")
            self.assertEqual(resized(text, ROOT), text, f"{scene.relative_to(ROOT)}: python3 tools/near_pictures.py")

    def test_one_drawn_again_at_another_size_is_mended(self) -> None:
        off = off_the_pages(ROOT)
        new = rewritten(NODE % (BIG, ""), ROOT, off)
        old = re.sub(r"region = Rect2\([^)]*\)", "region = Rect2(0, 0, 8, 8)", new)
        self.assertNotEqual(old, new)
        self.assertEqual(rewritten(old, ROOT, off), new)
        # As the editor saves it: the region first.
        saved = re.sub(r"(script = [^\n]*\npath = [^\n]*\n)(region = [^\n]*\n)", r"\2\1", new)
        self.assertNotEqual(saved, new)
        self.assertEqual(rewritten(saved.replace("Rect2(0, 0, ", "Rect2(0, 0, 1"), ROOT, off), saved)

    def test_one_anything_but_a_sprite_shows_is_left(self) -> None:
        off = off_the_pages(ROOT)
        other = (NODE % (BIG, "")).replace('type="Sprite2D"', 'type="Polygon2D"')
        self.assertEqual(rewritten(other, ROOT, off), other)
        frames = '[sub_resource type="SpriteFrames" id="f"]\nanimations = [{\n"frames": [{\n"texture": ExtResource("big")\n}]\n}]\n\n[node '
        both = (NODE % (BIG, "")).replace("[node ", frames)
        self.assertEqual(rewritten(both, ROOT, off), both)

    def test_a_floor_says_its_colours_and_says_them_again(self) -> None:
        off = off_the_pages(ROOT)
        floor = (NODE % (BIG, "centered = false\n")).replace('name="A"', 'name="Floor"')
        near = rewritten(floor, ROOT, off)
        self.assertTrue(lacks_colours(near))
        new = coloured(near, ROOT)
        self.assertFalse(lacks_colours(new))
        self.assertEqual(coloured(new, ROOT), new)
        stale = re.sub(COLOURS + r" = [^\n]*", COLOURS + " = [1]", new)
        self.assertEqual(coloured(stale, ROOT), new)
        self.assertEqual(coloured(near.replace('name="Floor"', 'name="A"'), ROOT).count(COLOURS), 0)


if __name__ == "__main__":
    unittest.main()
