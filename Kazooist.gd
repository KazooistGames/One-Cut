class_name Kazooist extends Node

static func unit_parabola(x:float, period:float):
		var scaled_x = (x-period) / period
		var y = -(pow(scaled_x, 2)) + 1
		return clampf(y, 0.0, 1.0)
	
	
static func interrupt(signals : Array[Signal]) -> Signal:	
	if signals.is_empty():
		return Signal()
	
	# use refcounted as lightweight memory-safe container for our signal
	var _internal_gate := RefCounted.new() 
	# signals must be attached to an object, so we make one and add to that
	_internal_gate.add_user_signal("flag")
	# we need a ref to an ad-hoc signal for this specific array of interrupts
	var flag := Signal(_internal_gate, "flag")
	#var trigger := (func(winner: Signal) -> void: flag.emit(winner))
	
	# connect our internal _internal_gate to all signals
	var connections : Array[Array] = []
	for sig : Signal in signals:
		#creates closure over each signal, then strips the external signal args
		var closure := func(..._args) -> void: flag.emit(sig)
		if not sig.is_connected(closure):
			sig.connect(closure)
			connections.append([sig, closure])
	
	# wait for one to pop
	var results = await flag
	
	# cleanup closures over the interrupt signals
	for pair: Array in connections:
		var sig = pair[0]
		var closure = pair[1]
		if sig.is_connected(closure):
			sig.disconnect(closure)
	
	#return the gate that triggered
	return results
	
	
	
	
