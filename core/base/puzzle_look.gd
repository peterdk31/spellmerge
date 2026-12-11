class_name PuzzleLook
extends RefCounted
## What a puzzle room's board is made of, as Flow lays it and the view draws it (open-world OW6,
## docs/milestones/open-world.md; `puzzle_shown`): its types, its cell, its pieces' codes and the bits
## of a cell's look. Shared words of the bus, so the view reads a board without knowing the rules that
## made it (Flow's `PuzzleRooms`, `BeamPuzzle`, `RunePuzzle`).

## The puzzle types (their template's zone names them: `PuzzleRooms.ZONES`).
const BEAM: StringName = &"beam"
const RUNES: StringName = &"runes"
## A board's cell, in world pixels: a rune, a mirror's place.
const CELL: float = 32.0
## A beam board's solid piece (crystal, pillar, target, mirror): a square this wide in its cell's
## middle, which stops a walk and a shot (a bolt ends against it).
const PIECE: float = 16.0
## A rune's slab in its cell's middle: stood on while a body's feet are on it (the gaps between runes
## are walked freely).
const RUNE: float = 22.0
## A beam board's pieces (a cell's look, its low bits).
const EMPTY: int = 0
const CRYSTAL: int = 1
const PILLAR: int = 2
const TARGET: int = 3
const MIRROR: int = 4
const FIXED: int = 5
const PIECE_BITS: int = 7
## A mirror's way: set, it leans like `\` (top-left to bottom-right); clear, like `/`. A quarter turn
## changes one into the other.
const LEANS_BACK: int = 8
## A target lit by the beam; a rune lit.
const LIT: int = 16
## What changed a board (`puzzle_shown`'s cause), past a cell's number: nothing (laid, restored), a
## reset stone.
const CAUSE_NONE: int = -1
const CAUSE_RESET: int = -2


## The piece of a cell's look.
static func piece_of(look: int) -> int:
	return look & PIECE_BITS
