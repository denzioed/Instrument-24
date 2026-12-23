extends Node2D
class_name DME
func get_dme(acft_pos:Vector2):
	var disp:Vector2 = self.global_position-acft_pos
	return disp.length()*0.029968
func get_type():
	return "DME"
