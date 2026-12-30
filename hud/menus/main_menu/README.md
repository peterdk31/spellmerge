# The main menu

## Purpose

The game's first screen: its name, its buttons, and a picture of what it is about, "The drop" (the owner's choice of 2026-12-24 out of three sketches): the shaft seen from below, the wizard at the hole who has just let go, four living staffs falling round the spell their elements merge into, and those who fell before them watching from holes in the wall.

## Contract

- **The menu** (`main_menu.gd`, `.tscn`): the buttons, the online box, the save picker's place, the version. It sends intents only (`hub_requested`, `online_host_requested`...; hud/README.md). `tools/web_budget.py` reaches Benchmark with three presses down: keep the buttons' order.
- **Licences** (the small button over the version): opens the page of `hud/menus/licences/` in the lines' place, made the first time it is asked for: the game's own licences, Godot Engine's in full, the libraries in it with their owners, and every licence's text, all read from the engine that runs (`licence_texts.gd`), so no licence's text ships with the game or goes stale; only the lines on the game itself and on what its native module links in are written there by hand. Up and down scroll, left and right go to the next section, B closes. Tests `tests/hud/test_licences.gd`; screenshots `tests/screenshots/shot_licences.gd`.
- **What it stands on** (`picture/menu_backdrop.gd`): the picture over the whole window. The menu tells it which control has the focus (`look_at_control`), to let go (`drop`, then its `dropped`) and to hurry (`hurry`), and knows nothing else of it.
- **The living picture** (`picture/menu_picture.gd`) composes the parts: the sprites (`menu_parts.gd`, one atlas, one material), the faces (`menu_face.gd`), the lightning (`menu_bolts.gd`), and four shaders: the wall, the parts' light, the spell, the dust. Placed in the picture's own pixels: `FRAME` is a 16:9 window, `WHOLE` what is placed round it.

## Rules

- **The first picture waits for nothing.** The scene names only `art/menu/still.png` (the living picture's first moment at half its size) and the logo; the living picture is loaded on a thread after the first frame, and the still fades into it. Never `preload` anything of `picture/` but the backdrop from the menu.
- **No bars.** While the menu is in the tree `Display.fill_window` gives the picture the window's own shape at the same whole factor (4K: exactly 3); the wall is drawn as far as the window goes, the menu stands at its left edge. A benchmark started here gets the game's 1280 x 720 again first.
- **Never a wait.** Between the start screen's start and `hub_requested` the staffs fall for `DROP_TIME`; any press runs the rest `HURRY` times as fast. Presses are the game's again once it is dark, and a menu nobody took away has its lines back a second later. With no living picture (headless, or still loading) the hub is asked for at once.
- **"Flashes" off** (the setting for photosensitivity): the spell's light burns steadily and its lightning writhes slowly.
- **The players' four staffs come first:** clear air round each, through all their drifting, and a step brighter than those in the wall (`WATCHER_SHADE`), who come up along the lines between them.
- **The menu's strip stays clear** in every window: nothing of the menu is wider than 216 layout pixels, no staff and no watcher comes into the picture's first `MENU_STRIP` pixels.
- **Smooth, and the same every time:** no dice and no clock but its own `_time`; `step(delta)` is all that moves it, so a test or a shot steps it by hand.
- **Cheap:** one atlas and one material for every sprite, the wall one rectangle, the dust moved by its shader. The shaders look alike on both renderers.
- Buttons over the picture take `hud/theme/picture_theme.tres` (darker, their words at the left, the gold edge of the one in focus), here and in the save picker.

## Changing the picture

The art is drawn by `tools/menu_art/` (`python3 tools/menu_art`, needs numpy; `--check` compares). After any change of it or of the composition, take the still again: run `tests/screenshots/shot_main_menu_still.gd` and copy its picture over `art/menu/still.png`.

`stones.png` is imported with mipmaps, which the wall's shader picks by itself.

## Tests

`tests/hud/test_main_menu.gd`, `test_main_menu_picture.gd`, `test_main_menu_pad.gd`, `test_main_menu_online.gd`, `test_main_menu_fullscreen.gd`, `test_save_picker.gd`; `tests/core/test_display.gd` (the filled window); screenshots `tests/screenshots/shot_main_menu.gd`.
