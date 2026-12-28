extends RefCounted
## What a benchmark's process runs on, in one line for the build's log: the processor, its cores and
## the memory, so a slow run's log says what machine it was (2026-12-28). Only the hardware: nothing
## of the user, the host's name or a path. A web build is not told: no processor's name, no memory, and
## Godot says at most 2 cores there; the build's Linux run, on the same machine, names it.


## This machine's line.
static func line() -> String:
	return describe(OS.get_processor_name(), OS.get_processor_count(), int(OS.get_memory_info().get("physical", -1)))


## The line of a processor's name (empty: not known), its cores and the memory in bytes (0 or less: not known).
static func describe(processor: String, cores: int, memory: int) -> String:
	var model: String = processor.strip_edges()
	var size: String = "%.1f GB" % (memory / 1073741824.0) if memory > 0 else "unknown"
	return "ran on: processor %s, %d cores, memory %s" % [model if not model.is_empty() else "unknown", cores, size]
