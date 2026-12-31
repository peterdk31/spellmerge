# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Recipes and scores into samples: every layer played, placed in its room and mixed. Needs numpy.

An effect is mono, a layer of music stereo; both float64 at 44.1 kHz, unplaced in level (the bake,
tools/sound.py, places them). A loop is made round: a score's rooms and dynamics run round its end.
"""

from __future__ import annotations

import concurrent.futures
import math
import os
from dataclasses import replace

import numpy as np

from acoustic import blows, bounces, burning, creature, dragged, dsp, elements, fire, flying, forces, lines, meter, nature, paint, places, players, recipe as recipes, score as scores, sharp, space, staged, stereo, struck, swings, trinkets, void, weather, wind
from acoustic.dsp import RATE, Buffer
from acoustic.rooms import ROOMS

SOURCES = {"body": struck.body, "skin": struck.skin, "debris": struck.debris, "air": weather.air, "water": weather.water,
           "painted": paint.painted_source, "shock": paint.shock_source, "breaks": paint.breaks_source, "push": paint.push_source,
           "chatter": paint.chatter, "crackle": fire.crackle, "flame": fire.flame,
           "wind_gaps": wind.gaps, "wind_open": wind.open_ground, "splash": nature.splash, "surge": nature.surge, "hollow": void.hollow, "throat": creature.throat,
           "drip": places.drip, "stirring": places.stirring,
           "impact": blows.impact, "shove": blows.shove, "shot": blows.shot, "lightning": blows.lightning,
           "bounces": bounces.bounces, "dragged": dragged.dragged, "swing": swings.swing, "flaps": swings.flaps,
           "thrum": forces.thrum,
           "sharp_crack": sharp.crack, "sharp_tap": sharp.tap, "sharp_rush": sharp.rush, "sharp_disc": sharp.disc,
           "sharp_flame": sharp.flame, "sharp_spark": sharp.spark,
           "burn_catch": burning.catch, "burn_breath": burning.breath, "burn_pops": burning.pops,
           "element_arc": elements.arc, "element_gusts": elements.gusts, "element_drops": elements.drops, "element_chime": elements.chime,
           "fly_beats": flying.beats, "fly_snaps": flying.snaps, "fly_hoop": flying.hoop, "fly_drops": flying.drops,
           "chime": trinkets.chime, "plop": trinkets.plop, "passes": trinkets.passes,
           "knocks": staged.knocks, "creaks": staged.creaks, "sweeps": staged.sweeps}
HELD_TAIL = 0.25  # a held sound's tail, folded over its start, as a share of its seconds
HELD_TAIL_MAX = 1.0
EVEN = -20.0  # LUFS: every variant of a one-shot before the bake places it
SOFT = 0.0001  # seconds a sound takes from silence: no click, and a crack still cracks
FADE = 0.35  # the share of a one-shot's end it fades out over


def _envelope(env: dict, n: int, time: float) -> Buffer:
    t = np.arange(n) / RATE
    if "points" in env:
        points = env["points"]
        level = np.interp(t, [p[0] * time for p in points], [p[1] for p in points])
        return level * level  # squared: a straight line of points is heard as an even change
    attack, hold = env.get("attack", 0.0) * time, env.get("hold", 0.0) * time
    out = dsp.rise(n, attack) if attack > 0.0 else np.ones(n)
    if "decay" in env:
        out = out * np.exp(-6.907755 * np.maximum(t - attack - hold, 0.0) / (env["decay"] * time))
    return out


def _line(layer: dict, n: int, pitch: float, time: float, name: str) -> Buffer:
    """An instrument's layer: its line played, mono."""
    written, beats = lines.parse(layer["line"], 1.0, "line")
    clock = lines.Clock([(max(1.0, math.ceil(beats)), 60.0 / time)], 0.0, 4.0)
    # Room for what rings on, so it never comes round to the start (recipe.py has its last note inside the sound).
    long = n + dsp.size_of(12.0)
    x = np.zeros((long, 2))
    for v, voice in enumerate(lines.voices(written)):
        notes = [note.moved(0.03) for note in lines.timed(voice, clock, layer["pitch"])]
        notes = [replace(note, hz=note.hz * pitch) for note in notes]
        x += players.play(notes, long, layer, f"{name}/{v}")
    return np.mean(x, axis=1)[:n]


# What is done to a layer or a mix, in order, by the key that asks for it. These three and SOURCES are
# tables (pieces.py): a new row makes no sound stale but those that name it.
LINED = {"line": _line}  # a layer with a line is played, not made by its source
LAYER_CHAIN = {"env": lambda x, env, time: x * _envelope(env, len(x), time),
               "eq": lambda x, filters, time: dsp.equalise(x, filters),
               "drive": lambda x, drive, time: dsp.saturate(x, drive)}
MASTER_CHAIN = {"eq": lambda x, filters, circular: dsp.equalise(x, filters, circular),
                "glue": lambda x, glue, circular: dsp.compress(x, glue["threshold"], glue["ratio"], glue.get("attack", 0.02),
                                                               glue.get("release", 0.25), circular),
                "drive": lambda x, drive, circular: dsp.saturate(x, drive, circular),
                # The most a peak may stand over the buffer's loudest tenth of a second.
                "limit": lambda x, limit, circular: dsp.limit(x, _loudest(x, 0.1) * dsp.db(limit), circular)}


def _layer(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState, name: str) -> Buffer:
    played = [play for key, play in LINED.items() if key in layer]
    x = played[0](layer, n, pitch, time, name) if played else SOURCES[layer["source"]](layer, n, pitch, time, r)
    for key, change in LAYER_CHAIN.items():
        if key in layer:
            x = change(x, layer[key], time)
    loudest = _loudest(x, 0.05)
    level = dsp.db(layer.get("gain", 0.0)) * (0.25 / loudest if loudest > 0.0 else 0.0)
    return dsp.ends(x, SOFT) * level


def _loudest(x: Buffer, seconds: float) -> float:
    """The level (RMS) of its loudest stretch of that length."""
    size = min(len(x), dsp.size_of(seconds))
    power = np.sum(x * x, axis=1) / x.shape[1] if x.ndim == 2 else x * x
    total = np.concatenate([[0.0], np.cumsum(power)])
    return math.sqrt(max(0.0, float(np.max(total[size:] - total[:-size]))) / size)


def _master(x: Buffer, master: dict, circular: bool) -> Buffer:
    for key, change in MASTER_CHAIN.items():
        if key in master:
            x = change(x, master[key], circular)
    return x


def variant_scales(recipe: dict, variant: int) -> tuple[float, float]:
    vary = recipe.get("vary", {})
    r = dsp.dice("vary", vary.get("seed", 0), variant)
    return 1.0 + vary.get("pitch", 0.0) * float(r.uniform(-1, 1)), 1.0 + vary.get("time", 0.0) * float(r.uniform(-1, 1))


def sound(recipe: dict, variant: int = 1) -> Buffer:
    """One variant (from 1) of a checked recipe, mono."""
    recipe = recipes.variant(recipe, variant)
    pitch, time = variant_scales(recipe, variant)
    seed = recipe.get("vary", {}).get("seed", 0)
    held = recipe["kind"] == "held"
    n = dsp.size_of(recipe["seconds"] * time)
    tail = dsp.size_of(min(HELD_TAIL * recipe["seconds"], HELD_TAIL_MAX)) if held else 0
    # A loop starts well before its first sample, so its room is already full there.
    lead = dsp.size_of(0.5) if held else 0
    total = lead + n + tail
    dry, sent = np.zeros(total), np.zeros(total)
    for k, layer in enumerate(recipe["layers"]):
        start = min(total - 1, dsp.size_of(layer["start"] * time) if layer.get("start") else 0)
        size = min(total - start, dsp.size_of(layer["length"] * time) if "length" in layer else total)
        key = (seed, variant, layer.get("name", ""), k)
        x = _layer(layer, size, pitch, time, dsp.dice(*key), "/".join(map(str, key)))
        dry[start:start + size] += x
        sent[start:start + size] += x * dsp.db(layer.get("send", 0.0))
    room = recipe.get("room")
    if room:
        dry = dry + space.wet(sent, room["kind"], room.get("seconds", ROOMS[room["kind"]].seconds)) * dsp.db(room["mix"])
    x = _master(dry, recipe.get("master", {}), False)
    if held:
        return _fold(x[lead:], n, tail)
    x = x * dsp.rise(n, SOFT)
    fade = int(n * FADE)
    x[n - fade:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(1, fade + 1) / fade)
    # Chance makes some variants louder than others; each is brought to one loudness, and the
    # game's own jitter (docs/STYLE.md, "Sound") is the only difference in level.
    level = meter.momentary_max(x)
    return x * dsp.db(EVEN - level) if level > meter.SILENCE else x


def _fold(x: Buffer, n: int, tail: int) -> Buffer:
    """A loop of `n` samples: what follows its end crossfaded over its start, the power kept."""
    out = x[:n].copy()
    a, b = x[:tail], x[n:n + tail]
    norm = math.sqrt(float(np.sum(a * a)) * float(np.sum(b * b)))
    alike = max(-0.5, float(np.sum(a * b)) / norm) if norm > 0.0 else 0.0
    angle = 0.5 * np.pi * np.arange(tail) / tail
    up, down = np.sin(angle), np.cos(angle)
    out[:tail] = (a * up + b * down) / np.sqrt(1.0 + 2.0 * alike * up * down)
    return out


# --- Music -------------------------------------------------------------------------------------

def _stem(score: dict, name: str) -> Buffer:
    """One instrument through the whole piece, dry, panned and shaped, a loop."""
    n = scores.loop_samples(score)
    spec = score["instruments"][name]
    out = np.zeros((n, 2))
    for v, voice in enumerate(scores.played(score, name)):
        out += players.play(voice, n, spec, f"{name}/{v}")
    out = dsp.equalise(out, spec.get("eq", []), circular=True)
    out = dsp.saturate(out, spec.get("drive", 0.0), circular=True)
    side = spec.get("pan", 0.0)
    if side:
        middle = stereo.pan(np.mean(out, axis=1), side)
        out = middle * abs(side) ** 0.5 + out * (1.0 - abs(side) ** 0.5)
    loudest = _loudest(out, 0.5)  # each instrument is as loud as any other before its gain, so gains are a balance
    return out * (dsp.db(spec.get("gain", 0.0)) / loudest) if loudest > 0.0 else out


def _ride(score: dict) -> Buffer:
    """The hand on the level through the piece, in dB a sample: straight between the score's points, and
    round the loop's end."""
    clock, n = scores.clock(score), scores.loop_samples(score)
    seconds = np.array([clock.at(bar * score["beats"]) for bar, _ in score["ride"]])
    level = [value for _, value in score["ride"]]
    # The points of the round before and the round after, so the ends join; a point on the last bar stays there.
    around = np.concatenate([seconds - clock.seconds, seconds, seconds + clock.seconds])
    return np.interp(np.arange(n) / RATE, around, level * 3)


def _job(job: tuple[dict, str]) -> Buffer:
    return _stem(*job)


def stems(score: dict, workers: int | None = None) -> dict[str, Buffer]:
    """Every instrument the layers name, played on its own; on several processors when there are."""
    names = list(dict.fromkeys(name for layer in score["layers"] for name in layer["instruments"]))
    jobs = [(score, name) for name in names]
    workers = workers or min(len(names), os.cpu_count() or 1)
    if workers <= 1:
        return dict(zip(names, map(_job, jobs)))
    with concurrent.futures.ProcessPoolExecutor(workers) as pool:
        return dict(zip(names, pool.map(_job, jobs)))


def music(score: dict, workers: int | None = None) -> dict[str, Buffer]:
    """Every layer of a checked score by its id, stereo, each exactly one loop long."""
    parts = stems(score, workers)
    out: dict[str, Buffer] = {}
    room = score.get("room")
    for layer in score["layers"]:
        dry = sum(parts[name] for name in layer["instruments"])
        if room:
            sent = sum(parts[name] * dsp.db(score["instruments"][name].get("send", 0.0)) for name in layer["instruments"])
            dry = dry + space.wet(sent, room["kind"], room.get("seconds", ROOMS[room["kind"]].seconds), True) * dsp.db(room["mix"])
        if "ride" in score:
            dry = dry * dsp.db(_ride(score))[:, None]
        out[layer["id"]] = _master(dry, score.get("master", {}), True) * dsp.db(layer.get("gain", 0.0))
    return out
