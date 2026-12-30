class_name Kazooist extends Node

static func unit_parabola(x:float, period:float):
		var scaled_x = (x-period) / period
		var y = -(pow(scaled_x, 2)) + 1
		return clampf(y, 0.0, 1.0)
	
	
	
	
	
