# Actor ids for a five-place world: far props without one

**Status: D is built (2026-12-24, `FarProps`, gameplay/flow/README.md, "Far props without an actor id"), and the world run holds three places since. The rest below is the proposal as it was written.**

**The problem.** The game has 1,024 actor ids (`Actors.ACTORS`), and every body holds one from the start of the run, far away or not. The world run with three places needs up to 1,046, so bodies go without and a player who leaves cannot come back. Five places would need about 1,500 to 1,700 (scaled up from two and three; the gardens' and the castle's rooms are not built).

**The proposal, in short: D, in its small form.** A far prop that a room's layout placed and that is exactly as it was made holds no id. It is saved as its room and its number in that room's layout, nothing more. Every other far prop (hurt, in another state, wet, or not from the layout) keeps its id and rests as today. It is a good deal more work than raising the number of ids (A), and worth it: A makes every tick and snapshot dearer for good.

## What was measured

The crypt run with one wizard on a cloud machine without a screen, native code on unless noted, seeds 0 to 3, at the start of the run. "Far" is a body of a piece not laid: it rests today (`Actors.set_dormant`), but keeps its id.

| | Two places | Three places |
| --- | --- | --- |
| Ids open | 574 to 641 | 909 to 1,024 (full) |
| of them in play | 21 to 97 | 46 to 157 |
| Far props | 553 to 603 | 868 to 947 |
| of them exactly as made | all | all but 16 (a thicket, each time) |
| Pure decor among the far bodies | 175 to 196 | 283 to 298 |
| A snapshot | 43 to 48 MB, about 0.5 s | 64 to 73 MB, about 0.8 s |

**Raising the ids to 4,096 (A),** native code off in both, since the native module has its own limit (`SPARE_ACTORS`):

| | 1,024 | 4,096 |
| --- | --- | --- |
| A tick, two places | 0.89 to 1.50 ms | 1.04 to 2.34 ms |
| A tick, three places | 1.26 to 1.81 ms | 1.60 to 2.19 ms |
| Hashing the actor table | 0.07 ms | 0.15 ms |
| A snapshot | as above | 7 MB more, 25 to 40% slower |
| Memory | 634 MB | 646 MB |

Most seeds' ticks were 16 to 35% slower with A, one 88%. Not measured: the web, more players.

## What D saves

| Ids at the start | Today | B alone (decor without ids) | D |
| --- | --- | --- | --- |
| Two places | 574 to 641 | about 380 to 465 | 21 to 97 |
| Three places | 909 to 1,024 | about 620 to 750 | about 60 to 175 |
| Five places | 1,500 to 1,700 (estimate) | over 1,024 (estimate) | as three places: it follows what is near, not the world |

- **It grows with what the players touch.** A prop hurt but not broken keeps its id for the rest of the run. That is what to watch in a long run; the second step below is there if it is needed.
- **Snapshots:** each body costs about 64 KB of one. With the untouched ones left out, three places should come to 10 to 20 MB instead of 64 to 73 (worked out, not measured).
- **Ticks:** little. Far bodies already rest. The gain is not paying for A.

## How it works

1. **As a piece is freed,** each of its untouched props gives its id back, lowest id first.
2. **As a piece is laid,** its props without an id take the lowest free one, by room, then by number in the layout. Both happen only at a laying, at the start of a tick, so every machine gives the same ids.
3. **At the start of a run** far props are made without an id. Today each opens one before anything rests, so three places would fill the table all the same.
4. **The node stays,** out of the tree, as today. Making the fullest room's 39 props anew takes 5 to 11 ms, and entering them 24 to 47 ms more: some frames lost each time such a room is laid. So ids and snapshot size are saved, not the nodes' memory.
5. **B comes with it:** far decor is always untouched, so it needs no rule of its own.

**Untouched** is: placed by the layout; at rest (`Actor.rest_leaf`); in the state it was placed in (a thicket can be placed flat, and `rest_leaf` counts only the first state today); no status, push or stagger in Combat's rows (`rest_leaf` does not ask); and named by none of the lists below.

## What it means for the rest

| | |
| --- | --- |
| **Snapshots** | They name a body by its id, so one without an id would be lost today. It needs the short form above. Restoring one that has been touched since means making it again, with its place (mirrored or not), start state, room and parent. The hardest part |
| **Rejoining** | Works again: the new wizard finds a free id |
| **AI, homing** | No change: both see only bodies in play |
| **Births** (`Actors.key_of`) | A prop's drops are rolled by its birth and id. With a new id at each waking they would change with how often you came by. So a prop keeps its birth, and drops are rolled by that alone |
| **Events that name an id** | A resting prop still hears the bus today. Without an id it must let go of it, or it answers as nobody |
| **Lists that keep an id** | A prop's callers (`PropCalls`), what a boss dug (`Digs`), regrowth, the scarf's knots. What they name keeps its id |
| **The ground it stands on** | The room grid keeps footprints by id. It must be taken off and laid again, and whoever asks "is this spot free" in a far room (regrowth, graves) must still be told of the prop |
| **Walks over all props** (`RoomContents`) | Must pass over those without an id, or a tick walks every far prop again |
| **Native code** | No change: the limit stays 1,024 |

## The work

1. **One large PR, simulation and snapshots together:** without the short form a snapshot loses far props, so it cannot wait. It touches `Actors`, `Actor`'s rest and waking, `Flow`'s laying, `RoomContents`, the footprints, the drops' rolls and `Snapshot`. Tests: the same ids on two runs; a room left and come back to; a touched, a wet and a flat prop as they were; a rejoin in a three-place run; the snapshot and determinism suites.
2. **Then measure:** four players in four rooms, a whole run played by bots with the most ids it held, and the web. If touched props pile up, a second step saves those as data too. That is much more work: every system's rows by id need a way out and back.
3. **Then the world run gets its third place,** a change of data.

## D against A

| | A: 4,096 ids | D, untouched props |
| --- | --- | --- |
| Five places fit | Yes | Yes, unless players touch very many props without breaking them |
| A tick | 16 to 35% slower on most seeds | As today |
| A snapshot at three places | 71 to 81 MB | 10 to 20 MB (worked out) |
| Work | Small in GDScript; the native module's limit and its compiled files too | One large PR in the heart of the simulation |
| Risk to the game's rules | Low | An id kept somewhere for a prop that rested: found by the determinism and content tests, or by a player |

**Recommended: D.** If the performance session finds the PR too risky now, A is the quick way to three places, and D can still follow it.
