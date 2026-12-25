# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The three directions of the shore's look round, as data (tools/shore_look.py draws them). Colours are the art's own:
the room's `ambient` and `shade` darken them, and its lights bring them back."""

STAFFS = [(96, 0, 0), (214, 1, 1), (352, 2, 0), (476, 0, 1), (706, 1, 0), (806, 2, 1)]
OLD_STAFFS = [(150, 2, 1), (392, 1, 0), (742, 0, 0)]
RING_STAFFS = [(330, 300, 0, 0), (472, 232, 2, 1), (356, 226, 1, 0), (452, 316, 1, 1), (180, 382, 2, 0), (628, 372, 0, 1), (222, 96, 1, 1), (590, 78, 2, 0), (98, 330, 0, 0)]
FUNGI = [(316, 262, 9), (476, 288, 8), (376, 330, 6), (148, 186, 12), (662, 190, 12), (210, 420, 9), (606, 430, 9), (96, 236, 6), (706, 356, 8), (480, 100, 7), (300, 100, 6)]


def dust(colours: str, rate: float, way: str = "Vector2(1, 0.2)") -> tuple:
    return ("mote_source.gd", "MoteSource"), {
        "kind": '&"air_dust"', "rate": rate, "way": way, "spread": 360.0 if way == "Vector2(1, 0.2)" else 12.0, "reach": 0.0, "height": 12.0, "colours": f"Array[StringName]([{colours}])"}


def mist(colour: str, thickness: float, middle: float, drift: str = "Vector2(6, 1.5)", patchy: float = 0.8, lit: float = 0.9, in_dark: float = 0.75) -> tuple:
    return ("room_mist.gd", "RoomMist"), {
        "colour": f"Color({colour}, 1)", "thickness": thickness, "middle": middle, "edge_reach": 96.0, "pit_reach": 64.0, "pit_share": 0.0, "spill": 30.0, "patchy": patchy, "scale": 170.0, "drift": drift, "in_dark": in_dark, "lit": lit}


LOOKS: dict[str, dict] = {
    "afterglow": {
        "wave": ["#141c50", "#2c56a8", "#7ff0e8"],
        "about": "Afterglow: the sun has just gone, and what the sea gives back glows.",
        "outline": "#140f22", "cast": "#5a4a86", "light_from": (0.92, 0.38), "shadow": (1.25, 0.34),
        "front": [("#23203f", "#3a2f56"), ("#171630", "#272345"), ("#0c0b1b", "#17152c")],
        "thicket": ["#120f24", "#1c2440", "#253a5a", "#2f5a6c", "#55857e", "#b8a88a"],
        "props": {"Leaf": ("#1f2c4a", "#33586a", "#86988a"), "Wood": ("#2c2038", "#5c4250", "#a87c68"), "Stone": ("#28223f", "#463c60", "#8a7494")},
        "beach": {
            "bright_at": (330, 250, 250), "bright": 0.34, "relief": 1.0,
            "sand": ["#4a3a5e", "#6c5070", "#946a74", "#be8876", "#e4ac80", "#ffd49c"],
            "damp": ["#2f2650", "#443466", "#5f4478", "#7d5684", "#a0708c"],
            "mirror": ["#5c4a8a", "#8a62a0", "#c27c9e", "#f0a090", "#ffd0a0"],
            "sea": ["#7a6aa8", "#4f5ea6", "#33488e", "#243472", "#192256", "#12173f"],
            "net": "#7fe8e4", "net_share": 0.45, "foam": "#c8fbf2", "edge_dark": "#54407c",
            "path": (250, "#ffb48c", 74.0),
            "pools": [(166, 356, 19), (236, 378, 9), (818, 352, 15)], "pool": ["#3f4a8c", "#2b3270", "#1c1f4e"], "pool_sky": "#f0a090",
            "grass_to": 104, "soil": ["#1d1a38", "#2a2546", "#3a3054", "#54405e"], "grass": ["#1a2036", "#263450", "#34505e", "#53706c", "#8c8c74"],
            "wood": ["#33253f", "#6b4a58", "#c08a78"], "sail": ["#6a5684", "#9a7c9c", "#d2a8ac", "#f4d2bc"], "shell": "#ffe6d2",
            "weed": ["#1c1c3a", "#2c2c4c", "#3f4458", "#5c5a60"],
            "great_staff": {"shaft": [(838, 420), (770, 388), (690, 352), (622, 318), (590, 306)], "crook": (556, 340), "round": 48}, "stone": ["#0f6f84", "#2cc8cc", "#a4fff0", "#ffffff"],
            "great_wood": ["#241a34", "#4a3448", "#7c5454", "#b88064", "#f0b888"], "gold": ["#6b4430", "#c8843c", "#ffe08c"], "staffs": [q for q in STAFFS if q[0] != 476], "old_staffs": OLD_STAFFS, "canopy": 92, "canopy_share": 0.75,
            "gone": ("Sandcastle1",), "moved": {"Shells2": (486, 380)},
            "surf": {"foam": "#d8fff6", "glow": "#38d8d0", "face": "#16245c", "glow_share": 0.8, "strength": 1.0},
            "fringe": {"n": (40, 9), "w": (30, 15), "e": (30, 15)}, "palmy": 0.75,
            "lights": [
                (330, 250, "#ffc090", 260, 0.60, 0.0),
                *[(x, 424, "#5ff0e6", 92, 0.55, 0.12) for x in (70, 190, 310, 430, 550, 670, 790)],
                (214, 316, "#ffd070", 46, 0.6, 0.15), (806, 316, "#70e8ff", 52, 0.6, 0.15), (352, 318, "#70e8ff", 46, 0.5, 0.15),
                (556, 340, "#5ff0e6", 150, 0.75, 0.1), (556, 340, "#c8fff6", 70, 0.4, 0.1),
            ],
            "room": {"ambient": 0.62, "shade": "Color(0.86, 0.76, 1, 1)", "body_lift": 1.45, "soft_light": 1.0},
            "air_file": "shore_air.tres", "mist_file": "shore_mist.tres",
        },
        "jungle": {
            "bright_at": (400, 264, 170), "bright": 0.34, "heart": (400, 264),
            "moss": ["#1a1c38", "#212a48", "#2a3c58", "#365466", "#4f7070", "#7c8e7c"],
            "earth": ["#2a2140", "#40304e", "#5a435c", "#7a5c68", "#a07c74"],
            "bark": ["#1f1830", "#3a2a40", "#5c4250", "#866058", "#bc8c70"], "heartwood": ["#5a3c4c", "#8e6058", "#c88c68", "#f0c08c"], "stone": ["#1f8f9c", "#58e0dc", "#d8fff6"],
            "leaves": ["#7a4450", "#a0605a", "#4a3a5c", "#c08a64", "#3a5060"], "grass": ["#1a2440", "#263c54", "#355a64", "#568074", "#94a284"],
            "puddles": 0.72, "pool": ["#38407c", "#262c60", "#191c44"], "pool_sky": "#c888b0", "fungus": ("#1a5470", "#4cd8d8", "#d0fff4"), "fungi": FUNGI, "staffs": RING_STAFFS,
            "gloom": 0.42, "fringe": {"n": (46, 9), "s": (36, 9), "w": (40, 10), "e": (40, 10)}, "palmy": 0.4,
            "shafts": {"tint": "#ff9c78", "strength": 0.30, "slant": 0.52, "wide": 34.0, "reach": 250.0},
            "lights": [
                (400, 264, "#7af0e8", 118, 0.62, 0.08), (400, 250, "#ffb48c", 210, 0.36, 0.0),
                *[(x, y, "#58e8e4", 58, 0.55, 0.12) for x, y, _ in FUNGI if y > 80],
                (180, 382, "#70e8ff", 50, 0.5, 0.15), (628, 372, "#ff9a60", 50, 0.5, 0.15),
            ],
            "room": {"ambient": 0.52, "shade": "Color(0.84, 0.82, 1, 1)", "body_lift": 1.7, "soft_light": 1.0},
            "air_file": "shore_air.tres", "mist_file": "shore_mist.tres",
        },
        "files": {"shore_air.tres": dust('&"ice", &"spark"', 9.0), "shore_mist.tres": mist("0.72, 0.62, 0.92", 0.42, 0.10)},
    },
    "storm": {
        "wave": ["#0c2329", "#3c6c68", "#c4dccc"],
        "about": "The wreck coast: a storm comes in over a drowned ship, and one torn strip of light still lies on the sand.",
        "outline": "#0f1518", "cast": "#5c6c74", "light_from": (0.80, 0.60), "shadow": (0.42, 0.16),
        "front": [("#22332f", "#34483f"), ("#16241f", "#24362f"), ("#0a1311", "#16231f")],
        "thicket": ["#0d1614", "#18291f", "#264230", "#3d6140", "#66875a", "#a8b487"],
        "props": {"Leaf": ("#1b2f25", "#3d5e42", "#93a678"), "Wood": ("#231f1f", "#4d4440", "#8c7c6c"), "Stone": ("#1c262b", "#3b4a50", "#7c9092")},
        "beach": {
            "bright_at": (400, 214, 190), "bright": 0.42, "relief": 1.15, "ripples": 1.5,
            "sand": ["#39444a", "#515b5c", "#6e726a", "#908c78", "#b9ac86", "#ecd79c"],
            "damp": ["#1f2a31", "#2d3a41", "#3f4c50", "#566360", "#757e74"],
            "mirror": ["#3a4b52", "#5a6f74", "#83989a", "#b4c0b8", "#e4e2c4"],
            "sea": ["#7d9688", "#557a74", "#355c5e", "#214347", "#142f35", "#0b2027"],
            "net": "#a9c8b6", "net_share": 0.16, "foam": "#eef4ea", "edge_dark": "#46565c",
            "pools": [(166, 356, 17), (818, 352, 15), (262, 340, 9)], "pool": ["#3d5658", "#2a4146", "#1a2d33"], "pool_sky": "#aebcb4",
            "grass_to": 96, "soil": ["#141c1a", "#202a25", "#303a30", "#4a5242"], "grass": ["#18281f", "#2a4030", "#465c3c", "#72805a", "#b0ac7c"],
            "wood": ["#1e2022", "#4a4543", "#948a7c"], "sail": ["#4f5b5c", "#7e8a86", "#b6bcb0", "#ece8d2"], "shell": "#f2efe0",
            "weed": ["#10201c", "#1f352c", "#3a4a34", "#5e5c40"],
            "wreck_at": (578, 330), "wreck_turn": -0.30, "mast_to": (478, 176), "staffs": STAFFS, "old_staffs": OLD_STAFFS, "canopy": 74, "canopy_share": 0.5,
            "gone": ("Sandcastle1",), "moved": {"Shells2": (486, 380)},
            "surf": {"foam": "#f4f8ee", "glow": "#7fa69c", "face": "#0a1d22", "glow_share": 0.7, "strength": 1.0, "pace": 1.9},
            "fringe": {"n": (42, 9), "w": (30, 15), "e": (30, 15)}, "palmy": 0.85,
            "lights": [
                (400, 214, "#ffe6a0", 190, 0.75, 0.0), (270, 190, "#ffe6a0", 130, 0.5, 0.0), (530, 236, "#ffe6a0", 130, 0.5, 0.0), (650, 250, "#ffe6a0", 90, 0.35, 0.0),
                (584, 330, "#ffb45a", 84, 0.5, 0.35), (214, 316, "#ffc070", 44, 0.45, 0.3),
            ],
            "room": {"ambient": 0.58, "shade": "Color(0.86, 0.97, 1, 1)", "body_lift": 1.4, "soft_light": 1.0},
            "air_file": "shore_air.tres", "mist_file": "shore_mist.tres", "storm_file": "shore_storm.tres",
        },
        "jungle": {
            "bright_at": (400, 264, 150), "bright": 0.32, "heart": (400, 264),
            "moss": ["#121d1b", "#1b2b25", "#28402f", "#3b5a3b", "#5c7a4c", "#94a068"],
            "earth": ["#1a1d1c", "#2a2c27", "#453a2a", "#75562e", "#b8803c"],
            "bark": ["#151617", "#2a2a28", "#46423b", "#6e6656", "#a89a7c"], "heartwood": ["#5a3820", "#9a5c28", "#e09038", "#ffd070"], "stone": ["#e06818", "#ffc048", "#fffbd8"],
            "leaves": ["#4d4a2c", "#6e6236", "#30402c", "#8c7a40", "#28352e"], "grass": ["#1a2c22", "#2c4a34", "#4a6a42", "#7c9458", "#b8bc80"],
            "puddles": 0.56, "pool": ["#2c4448", "#1d3136", "#122024"], "pool_sky": "#90aaa6", "fungus": ("#5a4a28", "#c8a45c", "#fff0bc"), "fungi": FUNGI[:4], "staffs": RING_STAFFS,
            "gloom": 0.45, "fringe": {"n": (46, 9), "s": (36, 9), "w": (40, 10), "e": (40, 10)}, "palmy": 0.55,
            "lights": [
                (400, 264, "#ffb860", 170, 1.2, 0.25), (400, 264, "#ffd890", 230, 0.28, 0.0),
                (148, 190, "#9cc8c4", 130, 0.34, 0.0), (650, 200, "#9cc8c4", 130, 0.34, 0.0), (400, 440, "#9cc8c4", 170, 0.36, 0.0), (180, 382, "#ffb45a", 46, 0.5, 0.35),
            ],
            "room": {"ambient": 0.52, "shade": "Color(0.82, 1, 0.98, 1)", "body_lift": 1.7, "soft_light": 1.0},
            "air_file": "shore_air.tres", "mist_file": "shore_mist.tres", "storm_file": "jungle_storm.tres",
        },
        "files": {
            "shore_air.tres": dust('&"bone", &"leaf"', 9.0, "Vector2(1, 0.35)"), "shore_mist.tres": mist("0.70, 0.80, 0.82", 0.46, 0.14, "Vector2(20, 5)"),
            "shore_storm.tres": (("room_weather.gd", "RoomWeather"), {"drops": 620, "floor_box": "Rect2(32, 32, 832, 448)", "walls_box": "Rect2(32, 32, 832, 448)"}),
            "jungle_storm.tres": (("room_weather.gd", "RoomWeather"), {"drops": 340, "floor_box": "Rect2(32, 32, 736, 448)", "walls_box": "Rect2(32, 32, 736, 448)"}),
        },
    },
    "noon": {
        "wave": ["#0f6478", "#28b8b4", "#d0fff0"],
        "about": "White noon, green cave: a beach so bright the shade is a relief, and a jungle so dark one hole in it is the sun.",
        "outline": "#14121f", "cast": "#6c84c8", "light_from": (0.72, 0.70), "shadow": (0.52, 0.30),
        "front": [("#1f4a34", "#38684a"), ("#143224", "#275038"), ("#0a1c16", "#183426")],
        "thicket": ["#0b1c18", "#143428", "#20543a", "#3a7c44", "#74aa4c", "#d6e07c"],
        "props": {"Leaf": ("#1b4a34", "#46823e", "#b6cc58"), "Wood": ("#3d2a2e", "#7a4a35", "#c08a58"), "Stone": ("#39405c", "#69708c", "#b0b2ba")},
        "beach": {
            "bright_at": (440, 250, 330), "bright": 0.12, "relief": 0.75,
            "sand": ["#b08f74", "#cfae84", "#e2c593", "#eed7a6", "#f7e6bc", "#fff5d8"],
            "damp": ["#8a6c5c", "#a4866c", "#bca07e", "#d0b890", "#e4d0a6"],
            "mirror": ["#a8b8b4", "#bcd6cc", "#d4ece0", "#ecfaf0", "#ffffff"],
            "sea": ["#c4f0d4", "#7fe0cc", "#3fc4c0", "#1c9cb0", "#16749c", "#155084"],
            "net": "#f4fff4", "net_share": 0.75, "foam": "#ffffff", "edge_dark": "#a88c84",
            "pools": [(166, 356, 21), (240, 374, 10), (818, 352, 17), (330, 352, 8)], "pool": ["#8ce0cc", "#3cb4b4", "#1b7c94"], "pool_sky": "#eafff6",
            "grass_to": 104, "soil": ["#23402c", "#3a5636", "#5c6a40", "#8c8452"], "grass": ["#1f5034", "#34703a", "#5c9440", "#98b84c", "#dce07c"],
            "wood": ["#54403c", "#94704e", "#dcbc8c"], "sail": ["#b4b0b8", "#d8d2cc", "#f2ecdc", "#ffffff"], "shell": "#fffaf0",
            "weed": ["#3c4a30", "#5c6838", "#80803e", "#a49458"],
            "reef": (610, 336, 44), "coral": [["#8a3c4c", "#d8705c", "#ffb48c"], ["#8c6c3c", "#d0a45c", "#fff0b0"], ["#3c5a6c", "#7c98a0", "#dcf0e4"]], "staffs": [q for q in STAFFS if q[0] != 706], "old_staffs": OLD_STAFFS, "canopy": 160, "canopy_share": 0.95,
            "gone": ("Sandcastle1",), "moved": {"Shells2": (486, 380)},
            "surf": {"foam": "#ffffff", "glow": "#b8fff0", "face": "#0f7c9c", "glow_share": 0.75, "strength": 1.0},
            "fringe": {"n": (44, 9), "w": (30, 15), "e": (30, 15)}, "palmy": 0.75,
            "lights": [],
            "room": {"ambient": 1.0, "soft_light": 1.0},
            "air_file": None, "mist_file": None,
        },
        "jungle": {
            "bright_at": (400, 264, 150), "bright": 0.42, "heart": (400, 264),
            "moss": ["#0f2a26", "#17402f", "#245a38", "#3e7c40", "#74a24c", "#c0cc6c"],
            "earth": ["#2a2a28", "#46402f", "#6c583a", "#96784c", "#ccac6c"],
            "bark": ["#1f1f22", "#40342e", "#6c4e38", "#a07648", "#dcb070"], "heartwood": ["#6c4a34", "#a47444", "#dca85c", "#ffe09c"], "stone": ["#c88a1c", "#ffd84c", "#fffbd0"],
            "leaves": ["#a06c34", "#c89440", "#4c6c34", "#dcc050", "#305c3c"], "grass": ["#174432", "#2a6a3a", "#50923e", "#94bc4c", "#dce878"],
            "puddles": 0.72, "pool": ["#2c7c74", "#1a5458", "#123a44"], "pool_sky": "#b4f0c8", "fungus": ("#6c3c2c", "#d8784c", "#ffd8a0"), "fungi": FUNGI[:6], "staffs": RING_STAFFS,
            "gloom": 0.5, "flecks": 0.80, "sun": "#fff8c0", "fringe": {"n": (46, 9), "s": (36, 9), "w": (40, 10), "e": (40, 10)}, "palmy": 0.45,
            "shafts": {"tint": "#fff0a0", "strength": 0.24, "slant": -0.42, "wide": 40.0, "reach": 230.0},
            "lights": [
                (400, 264, "#fff6cc", 200, 0.85, 0.0),
                (170, 330, "#e8f0a0", 80, 0.5, 0.0), (640, 390, "#e8f0a0", 70, 0.45, 0.0), (520, 430, "#d0f0b0", 60, 0.35, 0.0), (120, 180, "#d0f0b0", 60, 0.35, 0.0),
            ],
            "room": {"ambient": 0.44, "shade": "Color(0.78, 1, 0.92, 1)", "body_lift": 1.9, "soft_light": 1.0},
            "air_file": "shore_air.tres", "mist_file": "shore_mist.tres",
        },
        "files": {"shore_air.tres": dust('&"leaf", &"spark"', 9.0), "shore_mist.tres": mist("0.74, 0.94, 0.72", 0.34, 0.08)},
    },
}
