class_name InterruptGate
extends RefCounted
## Breaks on the first signal that fires.

signal _broken

var winner := Signal()
var args: Array = []
var is_broken := false
var _connections: Dictionary = {} # Signal -> Callable


func _init(signals: Array[Signal]) -> void:
	for sig in signals:
		if sig.is_null() or _connections.has(sig):
			continue
		var on_fire := func(...fired_args) -> void: _break(sig, fired_args)
		_connections[sig] = on_fire
		sig.connect(on_fire)
	is_broken = _connections.is_empty()


## Returns the signal that fired. Its arguments are in `args`.
## Returns a null Signal if cancelled or given nothing to watch.
func wait() -> Signal:
	if not is_broken:
		await _broken
	return winner


func cancel() -> void:
	_break(Signal(), [])


func _break(sig: Signal, fired_args: Array) -> void:
	if is_broken:
		return
	is_broken = true
	winner = sig
	args = fired_args
	for s: Signal in _connections:
		if not s.is_null() and s.is_connected(_connections[s]):
			s.disconnect(_connections[s])
	_connections.clear()
	_broken.emit()
