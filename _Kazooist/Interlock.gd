class_name InterlockGate
extends RefCounted
## Opens once every signal has fired at least once.

signal _finished

var results: Dictionary = {} # Signal -> Array of args
var is_done := false
var _connections: Dictionary = {} # Signal -> Callable


func _init(signals: Array[Signal]) -> void:
	for sig in signals:
		if sig.is_null() or _connections.has(sig):
			continue
		var on_fire := func(...fired_args) -> void: _collect(sig, fired_args)
		_connections[sig] = on_fire
		sig.connect(on_fire)
	is_done = _connections.is_empty()


## Returns {Signal: args}. The result is partial if cancelled.
func wait() -> Dictionary:
	if not is_done:
		await _finished
	return results


func cancel() -> void:
	if is_done:
		return
	is_done = true
	for s: Signal in _connections:
		if not s.is_null() and s.is_connected(_connections[s]):
			s.disconnect(_connections[s])
	_connections.clear()
	_finished.emit()


func _collect(sig: Signal, fired_args: Array) -> void:
	if is_done:
		return
	results[sig] = fired_args
	sig.disconnect(_connections[sig])
	_connections.erase(sig)
	if _connections.is_empty():
		is_done = true
		_finished.emit()
