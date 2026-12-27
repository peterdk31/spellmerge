# SPDX-License-Identifier: GPL-3.0-or-later
"""The rooms' scenes hold no large picture (tools/near_pictures.py)."""
import unittest

from near_pictures import ROOT, held, off_the_pages, rewritten, scenes

NODE = '[gd_scene format=3]\n\n[ext_resource type="Texture2D" path="res://%s" id="big"]\n\n[node name="A" type="Sprite2D"]\ntexture = ExtResource("big")\n%s'
BIG = "content/rooms/castle/lying/dial@2x.png"


class NearPictures(unittest.TestCase):
    def test_no_room_holds_a_large_picture(self) -> None:
        off = off_the_pages(ROOT)
        self.assertGreater(len(off), 5)
        for scene in scenes(ROOT):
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


if __name__ == "__main__":
    unittest.main()
