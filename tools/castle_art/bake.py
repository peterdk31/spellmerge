# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Which file holds which piece, and the writing and checking of them."""
from __future__ import annotations

import argparse
import json
import sys
from functools import partial
from pathlib import Path
from typing import Callable

from menu_art import png

from . import (
    cupboard, dial, doorstep, ending, floors, front_hall, hand, library, lights, lodgers, lying, post, snuffer, stairs, table, things,
    walker, walls, wax, wizard,
)
from .kit import BRASS, RED, SILVER, Sheet, ramp

ROOT = Path(__file__).resolve().parents[2]
LYING, WALL, DOOR, PASSER, PROPS = "content/rooms/castle/lying", "content/rooms/castle/wall", "content/rooms/castle/door", "art/castle", "content/props"
ENDING = "art/ending"
SNUFFER = "content/bosses/snuffer"
Piece = tuple[Callable[[], Sheet], str]

STICKS = {"low": (28, 12, 4), "mid": (58, 11, 1), "tall": (90, 10, 9)}
FLOUR = ramp("#5a4c4c", "#6b5c5a", "#7d6e6a")
BOARD = ramp("#1f141b", "#36262c", "#523c40", "#75594f")
PLATE = ramp("#1f1418", "#3a2526", "#573a34", "#7a5646")


SNUFFER_PARTS = {
    **{f"post_{k}": "a length of a bent iron lamp post with brass rings" for k in range(1, 7)},
    "dark": "eight frames of a round black flame that licks downward, looping",
    "crown": "eight frames of the same black flame standing up, bare of its hood, looping",
    "cage": "a street lamp's two brass arms and its cup",
    "hood": "a candle snuffer's hood of six beaten brass plates, soot over its rim and old wax run down it",
    "hood_cracked": "the same hood, split, a pink light in the cracks",
    "hood_fallen": "the same split hood, beaten in on one side",
    "hood_edge": "the same hood's outline alone, white hot",
}


def pieces() -> dict[str, Piece]:
    """Every file by its path under the repository: how it is drawn, and what it is."""
    out: dict[str, Piece] = {}
    for k in range(3):
        out[f"{LYING}/marble_row_{k + 1}@2x.png"] = (partial(floors.marble_row, 171 + k * 40), "one row of four squares of worn marble, red-brown and near black")
        out[f"{LYING}/marble_{k + 1}@2x.png"] = (partial(floors.marble, 11 + k * 40), "four by four squares of worn marble, red-brown and near black")
    out |= {
        f"{LYING}/tiles@2x.png": (floors.tiles, "a kitchen's dark red floor tiles in a bond"),
        f"{LYING}/runner@2x.png": (floors.runner, "a length of deep red carpet with gold bands and diamonds, threadbare down its middle"),
        f"{LYING}/runner_end@2x.png": (floors.runner_end, "the carpet's end, its fringe chewed"),
        f"{LYING}/dust_north@2x.png": (partial(floors.dust, 100, 31, False), "dust lying thick along a wall's foot, swept to a ridge by a hem"),
        f"{LYING}/dust_south@2x.png": (partial(floors.dust, 84, 51, True), "dust lying thick along a floor's south edge"),
        f"{LYING}/dust_heap@2x.png": (partial(floors.heap, 210, 120, 61, floors.DUST), "a drift of dust"),
        f"{LYING}/flour@2x.png": (partial(floors.heap, 300, 150, 9, FLOUR), "flour spilt long ago"),
        f"{LYING}/key@2x.png": (lying.key, "a brass key as long as three players"),
        f"{LYING}/glasses@2x.png": (lying.glasses, "a pair of spectacles, one lens cracked"),
        f"{LYING}/watch@2x.png": (lying.watch, "a pocket watch on its chain, its glass cracked"),
        f"{LYING}/letter_a@2x.png": (partial(lying.letter, -0.3, 1), "a sealed letter"),
        f"{LYING}/letter_b@2x.png": (partial(lying.letter, 0.24, 2), "a sealed letter, lying the other way"),
        f"{LYING}/spoon@2x.png": (lying.spoon, "a silver spoon"),
        f"{LYING}/fork@2x.png": (lying.fork, "a silver fork"),
        f"{LYING}/sock@2x.png": (lying.sock, "a striped sock with a hole in its toe"),
        f"{LYING}/button_red@2x.png": (partial(lying.button, RED), "a red button"),
        f"{LYING}/button_brass@2x.png": (partial(lying.button, BRASS * 0.8), "a brass button"),
        f"{LYING}/print_left@2x.png": (partial(lying.footprint, 0.12, 1), "a curled slipper's print in dust"),
        f"{LYING}/print_right@2x.png": (partial(lying.footprint, -0.08, -1), "the other slipper's print in dust"),
        f"{LYING}/crumbs_a@2x.png": (partial(lying.crumbs, 2), "bread crumbs"),
        f"{LYING}/crumbs_b@2x.png": (partial(lying.crumbs, 5), "more bread crumbs"),
        f"{LYING}/pea@2x.png": (lying.pea, "a pea as big as a head"),
        f"{LYING}/egg@2x.png": (lying.egg, "a fried egg on the floor"),
        f"{LYING}/broken_plate@2x.png": (lying.broken_plate, "a plate broken in two"),
        f"{LYING}/spill@2x.png": (lying.spill, "thick pale pea soup that boiled over on a floor, bubbles, peas and carrots in it"),
        f"{LYING}/dial@2x.png": (dial.dial, "an old clock's face let into a marble floor, brass hours, a star, no hands, cracked"),
        f"{LYING}/rug@2x.png": (lying.rug, "a braided rag rug"),
        f"{WALL}/papered@2x.png": (walls.papered, "a length of wall in peeling red damask over a tall wooden skirting"),
        f"{WALL}/arch_way@2x.png": (walls.arch_way, "the dark passage behind an arch"),
        f"{WALL}/arch_frame@2x.png": (walls.arch_frame, "a stone arch's frame"),
        f"{WALL}/slit@2x.png": (walls.slit, "a narrow window with cold moonlight in it"),
        f"{WALL}/glazed@2x.png": (walls.glazed, "a kitchen's wall of small smoked glazed tiles"),
        f"{WALL}/hearth@2x.png": (walls.hearth, "a big brick hearth in a stone frame"),
        f"{WALL}/sink@2x.png": (walls.sink, "a stone sink full of dirty plates"),
        f"{WALL}/lip_hall@2x.png": (partial(walls.lip, BOARD), "a hall floor's south edge with cobwebs hanging off it"),
        f"{WALL}/lip_corridor_west@2x.png": (partial(walls.near_side, partial(walls.lip, BOARD), 1600), "a long hall floor's south edge, up to its doorway, with cobwebs hanging off it"),
        f"{WALL}/lip_corridor_east@2x.png": (partial(walls.near_side, partial(walls.lip, BOARD), 768), "a long hall floor's south edge, on from its doorway, with cobwebs hanging off it"),
        f"{WALL}/lip_kitchen_west@2x.png": (partial(walls.near_side, partial(walls.lip, PLATE), 960), "a kitchen floor's south edge, up to its doorway, with cobwebs hanging off it"),
        f"{WALL}/lip_kitchen_east@2x.png": (partial(walls.near_side, partial(walls.lip, PLATE), 576), "a kitchen floor's south edge, on from its doorway, with cobwebs hanging off it"),
        f"{WALL}/lip_stairs@2x.png": (partial(walls.near_side, partial(walls.lip, BOARD), 448), "a stairwell floor's south edge, up to its doorway, with cobwebs hanging off it"),
        f"{WALL}/lip_cupboard@2x.png": (partial(walls.near_side, partial(walls.lip, PLATE), 448), "a cupboard floor's south edge, up to its doorway, with cobwebs hanging off it"),
        f"{WALL}/eyes_portrait@2x.png": (partial(things.eyes, "#f2c230", 14), "two small gold eyes"),
        f"{WALL}/pupils_small@2x.png": (partial(things.pupils, 14), "two small pupils"),
        f"{WALL}/soup_pupils@2x.png": (things.soup_pupils, "two tall pupils with a glint"),
        f"{WALL}/soup_lids@2x.png": (things.soup_lids, "two green eyelids, shut"),
        f"{PASSER}/walker@2x.png": (walker.sheet, "an old wizard seen from the hat's brim down, a candle held out before him, and one of his curled slippers"),
        f"{PASSER}/flames@2x.png": (things.flames, "eight frames of a candle flame that loop"),
        f"{PASSER}/shadow@2x.png": (walker.shadow, "a wizard's long flat black shadow with a bent hat"),
        f"{ENDING}/hand@2x.png": (hand.sheet, f"{hand.FRAMES} frames of an old wizard's huge bony hand from above, ink on two fingers: it feels its way over a carpet (a loop of {hand.FEELING}), lays itself flat, and closes finger and thumb"),
        f"{ENDING}/sleeve@2x.png": (hand.sleeve, "a night-violet sleeve with a gold thread half pulled out of its hem and a grey patch, hanging down out of the dark"),
        f"{ENDING}/hand_up@2x.png": (partial(hand.held_up, 0), f"{hand.ROLLS} frames of the same old hand held up in its night-violet sleeve, the stem of something small to go between its fingertip and its thumb: it rolls it a little"),
        f"{ENDING}/hand_up_thumb@2x.png": (partial(hand.held_up, 1), "the thumb of that hand, that goes behind the stem"),
        f"{ENDING}/wizard@2x.png": (wizard.near, "a very old wizard from his hat to his knees, near, lit by one candle from below: a night-violet robe, a gold cord, a white beard to his belt, no eyes drawn"),
        f"{ENDING}/eyes@2x.png": (wizard.looks, f"{len(wizard.LOOKS)} frames of his tired blue eyes: they look at what he holds, narrow, shut, go wide and look away"),
        f"{ENDING}/brows@2x.png": (wizard.brows, "his two bushy white eyebrows"),
        f"{ENDING}/moustache@2x.png": (wizard.moustache, "his long white moustache"),
        f"{ENDING}/study@2x.png": (ending.study, "tall wooden shelves crammed with old books and jars"),
        f"{ENDING}/shaft_wall@2x.png": (ending.shaft_wall, "one ragged side of a deep brick shaft that goes on for ever"),
        f"{ENDING}/shaft_back@2x.png": (ending.shaft_back, "a nearly black brick wall that tiles"),
        f"{ENDING}/bottom@2x.png": (ending.bottom, "a crypt's floor of worn flags at the foot of a shaft"),
    }
    out |= {
        f"{DOOR}/front@2x.png": (doorstep.front, "the foot of a castle's front: blue stone, ivy, and a purple plank door so big that its top is out of the picture, a cat flap's hole in it"),
        f"{DOOR}/front_strip@2x.png": (doorstep.front_strip, "the middle of that door, the cat flap's hole in it"),
        f"{DOOR}/flap@2x.png": (doorstep.flap, "a cat flap's door with a paw print on it"),
        f"{DOOR}/inside@2x.png": (doorstep.inside, "what is seen through a cat flap: a lit hall"),
        f"{DOOR}/crutch@2x.png": (doorstep.crutch, "a crutch, black against the light"),
        f"{DOOR}/cane@2x.png": (doorstep.cane, "a walking cane, black against the light"),
        f"{DOOR}/eyes_big@2x.png": (doorstep.eyes_big, "two big yellow cat's eyes"),
        f"{DOOR}/eyes_small@2x.png": (doorstep.eyes_small, "two small eyes that glow"),
        f"{DOOR}/light_fall@2x.png": (doorstep.light_fall, "the light an opening throws over a floor, white, in three steps"),
        f"{DOOR}/shade_crutch@2x.png": (partial(doorstep.long_shade, "crutch"), "a crutch's long flat shadow"),
        f"{DOOR}/shade_cane@2x.png": (partial(doorstep.long_shade, "cane"), "a walking cane's long flat shadow"),
        f"{DOOR}/steps@2x.png": (doorstep.steps, "three worn stone steps"),
        f"{DOOR}/mat@2x.png": (doorstep.mat, "a doormat that says GO AWAY"),
        f"{DOOR}/lantern@2x.png": (doorstep.lantern, "a huge iron lantern on a wall, lit"),
        f"{PROPS}/castle_boots/boots@2x.png": (doorstep.boots, "a pair of huge muddy boots, one of them slumped"),
        f"{LYING}/runner_up@2x.png": (front_hall.runner_up, "the red carpet, lying from north to south"),
        f"{WALL}/coat_robe@2x.png": (front_hall.coat_robe, "a purple robe with a fur hem on its peg, as wide as a hill"),
        f"{WALL}/coat_red@2x.png": (front_hall.coat_red, "a red coat on its peg, as wide as a hill"),
        f"{WALL}/coat_wool@2x.png": (front_hall.coat_wool, "a brown wool coat on its peg, as wide as a hill"),
        f"{WALL}/coat_green@2x.png": (front_hall.coat_green, "a green coat on its peg, as wide as a hill"),
        f"{WALL}/umbrellas@2x.png": (front_hall.umbrella_stand, "an umbrella stand as high as a tree, a blue and white jar with umbrellas and sticks in it"),
        f"{WALL}/clock@2x.png": (front_hall.clock, "the lower half of a tall clock, its glass door dark"),
        f"{WALL}/pendulum@2x.png": (front_hall.pendulum, "a clock's brass pendulum"),
        f"{WALL}/clock_glass@2x.png": (front_hall.clock_glass, "the shine on a clock's glass"),
    }
    for name, draw in (("rook", front_hall.rook), ("bishop", front_hall.bishop), ("queen", front_hall.queen), ("knight", front_hall.knight)):
        out[f"{PROPS}/castle_man_{name}/{name}@2x.png"] = (draw, f"a chess {name} as high as a pillar")
    for seed in (3, 8, 5):
        out[f"{WALL}/portrait_{seed}@2x.png"] = (partial(walls.portrait, seed), "a gold-framed portrait of a sleeping old wizard, the staff he held painted over")
    for name, (high, half, seed) in STICKS.items():
        folder = f"{PROPS}/castle_stick_{name}"
        out[f"{folder}/lit@2x.png"] = (partial(things.candlestick, high, half, seed, True), "a huge candle in a brass dish, the wax at its top aglow")
        out[f"{folder}/unlit@2x.png"] = (partial(things.candlestick, high, half, seed, False), "a huge candle in a brass dish, out")
    for name, draw, what in (("castle_books", things.books, "five huge old books in a pile"), ("castle_cup", things.cup, "a huge cracked china cup on its side"), ("castle_slipper", things.slipper, "a huge red slipper with a curled toe and a bell")):
        out[f"{PROPS}/{name}/{name.removeprefix('castle_')}@2x.png"] = (draw, what)
    for k, (seed, count, lean, crowned) in enumerate(((1, 13, 0.6, True), (2, 14, -0.7, False), (6, 14, 0.2, False))):
        out[f"{PROPS}/castle_plates/plates_{k + 1}@2x.png"] = (partial(things.plates, seed, count, lean, crowned), "a tower of dirty plates and bowls")
    pot = f"{PROPS}/castle_pot"
    out |= {
        f"{pot}/pot@2x.png": (things.pot, "a huge black iron pot, green soup run down it"),
        f"{pot}/soup@2x.png": (things.soup, "a lumpy green soup looking out of its pot with two big eyes"),
        f"{pot}/lid@2x.png": (things.lid, "the pot's iron lid"),
        f"{pot}/fire@2x.png": (things.fire, "eight frames of a hearth fire that loop"),
        f"{PROPS}/castle_tap/tap@2x.png": (things.tap, "a brass tap with a rag tied round it"),
        f"{SNUFFER}/eyes@2x.png": (snuffer.face_eyes, "a mini boss's two pink eyes in nine looks and a blink: tired, bold, dazed, wide awake"),
        "art/smoke/ball@2x.png": (snuffer.smoke_balls, "eight frames of a ball of black smoke rolling over itself, a violet rim round it and an ember in it, looping"),
        f"{SNUFFER}/brows@2x.png": (snuffer.face_brows, "its brows in five moods, two licks of black flame"),
        f"{PROPS}/castle_tap/drip@2x.png": (things.drip, "sixteen frames of a drop that swells, falls and breaks, looping"),
    }
    # Each later room's own module names its own.
    out |= wax.pieces() | post.pieces() | lodgers.pieces() | lights.pieces(WALL, LYING, post.FOLDER)
    for name, what in SNUFFER_PARTS.items():
        out[f"{SNUFFER}/{name}@2x.png"] = (partial(_part, name), what)
    for room in (table, library, cupboard, stairs):
        out |= room.pieces(LYING, WALL, PROPS, PASSER)
    return out


def _part(name: str) -> Sheet:
    return snuffer.parts()[name].picture


def _asset(path: str, what: str) -> dict[str, str]:
    return {
        "path": path,
        "origin": "ai",
        "author": "Claude",
        "license": "CC-BY-SA-4.0",
        "tier": "good",
        "tool": "Claude (tools/castle_art, drawn from its own shapes)",
        "prompt": f"{what[0].upper()}{what[1:]}. Drawn at 2x detail for a dark top-down pixel game: candle gold and deep red on near black, flat shades, hard edges, no transparency.",
    }


def _lists(all_pieces: dict[str, Piece]) -> dict[str, str]:
    """An assets.json for each folder with a piece in it."""
    folders: dict[str, list[dict[str, str]]] = {}
    for path in sorted(all_pieces):
        folders.setdefault(path.rpartition("/")[0], []).append(_asset(path, all_pieces[path][1]))
    return {f"{folder}/assets.json": json.dumps({"assets": listed}, indent="\t", ensure_ascii=False) + "\n" for folder, listed in folders.items()}


def files(named: str = "") -> dict[str, bytes]:
    """The bytes of every file whose path has `named` in it."""
    all_pieces = pieces()
    out = {path: png.encode(draw().rgba()) for path, (draw, _) in all_pieces.items() if named in path}
    if named in SNUFFER:
        out[f"{SNUFFER}/places.json"] = (json.dumps(snuffer.places(), indent="\t") + "\n").encode()
    out |= {path: text.encode() for path, text in _lists(all_pieces).items() if named in path or not named}
    return out


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(prog="python3 tools/castle_art", description=__doc__)
    parser.add_argument("named", nargs="?", default="", help="only the files whose path has this in it")
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for name, data in files(args.named).items():
        path = ROOT / name
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        elif not path.exists() or path.read_bytes() != data:
            print(f"{name} differs from what tools/castle_art draws", file=sys.stderr)
            status = 1
    return status
