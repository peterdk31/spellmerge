extends SceneTree
## What each carrier costs when many are cast (carrier_cost_runner.gd, which has the scenarios and
## what it prints) as a script: adds the runner to the root; it quits with 0 or 1. It needs a window
## (a GPU, or `xvfb-run`, where llvmpipe draws), so the draw is in its frames.
##
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tests/benchmark/carrier_cost.gd
## ... -- --carriers=lob,saw   those carriers alone (the cards' ids; default: every carrier but wisps)
## ... -- --players=1          one wizard only (default: 1 and 4)
## ... -- --with=bolt          each wizard's second staff casts this card (two carriers in one fight)
## ... -- --bigger=4           that many Bigger cards before the carrier (a big hammer's impact look)
## ... -- --infuse=fire        an element card before the carrier (an infused look)
## ... -- --alive=100,200,500   about that many of the carrier's things held alive, one wizard (the
##                              owner, 2026-12-20, of the Thunderbolt: "Like 100, 200, 500?")
## ... -- --no-native           the GDScript kernels (the thunderbolts' look's too) in place of the module

const RunnerScript := preload("res://tests/benchmark/carrier_cost_runner.gd")


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	root.add_child(RunnerScript.new())
