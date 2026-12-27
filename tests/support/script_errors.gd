extends Logger
## The script errors logged while one suite file runs (tests/support/run.gd). A script error ends the
## function it is in and the run goes on, so a test that broke off would count as passed with its checks
## never made; the host fails such a file. Other errors are the runner's to judge (ci/build/unit_tests.sh:
## a suite may count the engine's own on purpose).
##
## It is called on the thread that logs, so what it keeps is behind a lock.

var _lock: Mutex = Mutex.new()
var _said: PackedStringArray = PackedStringArray()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type != ERROR_TYPE_SCRIPT:
		return
	_lock.lock()
	_said.append("%s:%d in %s: %s" % [file, line, function, rationale if not rationale.is_empty() else code])
	_lock.unlock()


## What was logged since the last call, each a line.
func take() -> PackedStringArray:
	_lock.lock()
	var said: PackedStringArray = _said
	_said = PackedStringArray()
	_lock.unlock()
	return said
