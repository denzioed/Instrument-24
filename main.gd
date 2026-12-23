extends Node2D

@export var websocket_url = "wss://24data.ptfs.app/wss"
@export var plane_sprite:PackedScene
@export var nav_displays_packed: Array[PackedScene]
@export var target_callsign:String
@export var radio_n = 2
var socket = WebSocketPeer.new()
var plane_sprites = {}
var deflection:Vector2
var InstWindow = preload("res://InstrumentWindow.tscn")
var HSI = preload("res://HSI.tscn")
var CDI = preload("res://CDI.tscn")
var radio = preload("res://RADIO.tscn")
var wins
var radio_wins
var cdis
var navaid_dictionary = {}
@onready var cam = $Camera2D
var done = false
func init_option_list():
	for i in range(nav_displays_packed.size()):
		$CanvasLayer/O1.add_item(nav_displays_packed[i].get_state().get_node_name(0),i)
		$CanvasLayer/O2.add_item(nav_displays_packed[i].get_state().get_node_name(0),i)
func init_nav(no,CDI):
	var name = "Nav"+str(no+1)
	var win = InstWindow.instantiate()
	win.title = name
	var cdi_used = CDI.instantiate()
	cdi_used.idx = no
	win.add_child(cdi_used)
	$WindowsNode.add_child(win)
	win.init_win()
	var radio_win = InstWindow.instantiate()
	radio_win.title = name
	var r = radio.instantiate()
	radio_win.add_child(r)
	$WindowsNode.add_child(radio_win)
	radio_win.init_win()
	cdi_used.connect("obs_change",_on_cdi_obs_change)
	return [win,radio_win]
func init_n_navs(n):
	wins = []
	radio_wins = []
	for i in range(n):
		var i_nav = init_nav(i,nav_displays_packed[0])
		wins.append(i_nav[0])
		radio_wins.append(i_nav[1])
		OBS_OUTS.append(0)
func set_nth_nav(n,idx):
	var i_nav = init_nav(n,nav_displays_packed[idx])
	var old_win = wins[n]
	var old_radio_win = radio_wins[n]
	old_win.queue_free()
	old_radio_win.queue_free()
	wins[n] = i_nav[0]
	radio_wins[n] = i_nav[1]
	OBS_OUTS[n] = 0
func _ready():
	# Initiate connection to the given URL.
	var err = socket.connect_to_url(websocket_url)
	if err == OK:
		print("Connecting to %s..." % websocket_url)
	for fix in $NAVAIDS.get_children():
		var freq = fix.get("FREQ")
		if freq and len(freq)>0:
			navaid_dictionary[fix.FREQ] = fix
	init_n_navs(radio_n)
	init_option_list()
var OBS_OUTS = []
var assigned_callsign = ""
func _process(_delta):
	for keys in plane_sprites:
		plane_sprites[keys].scale = Vector2(0.8/cam.zoom.x,0.8/cam.zoom.y)
	# Call this in `_process()` or `_physics_process()`.
	# Data transfer and state updates will only happen when calling this function.
	socket.poll()

	# get_ready_state() tells you what state the socket is in.
	var state = socket.get_ready_state()
	
	# `WebSocketPeer.STATE_OPEN` means the socket is connected and ready
	# to send and receive data.
	if state == WebSocketPeer.STATE_OPEN:
		while socket.get_available_packet_count():
			var packet = socket.get_packet()
			if socket.was_string_packet():
				var packet_text = packet.get_string_from_utf8()
				var data = JSON.parse_string(packet_text)
				if data['t'] == "ACFT_DATA":
					var target_plane = data['d'].get(target_callsign)
					print(target_plane)
					for idx in range(radio_n):
						var win = wins[idx]
						var radio_win = radio_wins[idx]
						if target_plane:
							var pos = Vector2(target_plane["position"]["x"],target_plane["position"]["y"])
							var fix:Node2D = navaid_dictionary.get(radio_win.get_child(0).get_freq())
							if fix:
								if fix.get_type() == "LOC":
									deflection = fix.get_deflection(pos/100,target_plane["altitude"])
									print(deflection)
								elif fix.get_type() == "VOR":
									deflection = fix.get_deflection(pos/100,OBS_OUTS[idx])
								for i in fix.get_children():
									if i.has_method('get_type'):
										if i.get_type() == "DME":
											win.get_child(0).dme(i.get_dme(pos/100))
								var node = win.get_child(0)
								if node.has_method("other"):
									node.other(target_plane)
								node.deflect(deflection,fix.get_type())
							#cam.deflect(deflection)
					for callsign in data['d']:
						var pos = data['d'][callsign]['position']
						var hdg = data['d'][callsign]['heading']
						var sprite:Node2D = plane_sprites.get(callsign)
						if not sprite:
							sprite = plane_sprite.instantiate()
							plane_sprites[callsign] = sprite
							self.add_child(sprite)
						if target_callsign == callsign and not done:
							print("Add: ",callsign)
							remove_child(cam)
							sprite.add_child(cam)
							done = true
							assigned_callsign = callsign
						if target_callsign != assigned_callsign and done and assigned_callsign==callsign:
							print("Remove: ",assigned_callsign)
							assigned_callsign = ""
							sprite.remove_child(cam)
							add_child(cam)
							done = false
						sprite.position = Vector2(pos['x'],pos['y'])/100
						sprite.rotation_degrees = hdg
				


func _on_cdi_obs_change(obs,idx) -> void:
	OBS_OUTS[idx] = obs

func _on_text_edit_text_changed() -> void:
	target_callsign = $CanvasLayer/TextEdit.text


func _on_o_1_item_selected(index: int) -> void:
	set_nth_nav(0,index)

func _on_o_2_item_selected(index: int) -> void:
	set_nth_nav(1,index)
