class_name PlayerInventoryUI
extends Control

var _panel = null
var _latar = null

func _ready():
	add_to_group("UI_Dunia")
	self.visible = false
	self.mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_on_visibility_changed)

func _on_visibility_changed():
	# Pastikan panel inventori di depan butang HUD semasa terbuka.
	z_index = 10 if self.visible else 0
	if self.visible:
		move_to_front()
	_sembunyi_hud(self.visible)
	if _latar != null:
		_latar.visible = self.visible

	_latar = ColorRect.new()
	_latar.name = "LatarInventoriPlayer"
	_latar.color = Color(0.0, 0.0, 0.0, 0.55)
	_latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_latar.mouse_filter = Control.MOUSE_FILTER_STOP
	_latar.visible = false
	add_child(_latar)

	var skrip_panel = load("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
	_panel = skrip_panel.new()
	add_child(_panel)
	_panel.sediakan(null, "pemain")
	if _panel.has_signal("ditutup"):
		_panel.ditutup.connect(func(): self.visible = false)

func show_inventory():
	_sembunyi_hud(true)
	self.visible = true
	if _panel != null:
		_panel.visible = true
		if _panel.has_method("show_inventory"):
			_panel.show_inventory()

func _sembunyi_hud(sembunyi: bool) -> void:
	var canvas = get_parent()
	if canvas != null:
		for nod in canvas.get_children():
			if nod == self:
				continue
			if nod is CanvasItem:
				nod.visible = not sembunyi
	var root = get_tree().current_scene
	if root != null:
		var ikon = root.get_node_or_null("IkonTembak")
		if ikon != null and ikon is CanvasItem:
			ikon.visible = not sembunyi
		var hp_hud = root.get_node_or_null("CanvasLayer/PlayerHpHud")
		if hp_hud != null and hp_hud is CanvasItem:
			hp_hud.visible = not sembunyi
		if root.has_method("get"):
			var peta = root.get("peta")
			if peta != null and peta is CanvasItem:
				peta.visible = not sembunyi
	# Kapal angkasa juga ada HUD kanan sendiri (_lapis layer 10): butang sisi,
	# HP/tenaga kapal. Sorok/tunjuk semua kapal yang wujud.
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if is_instance_valid(kapal):
			var lapis_kapal = kapal.get("_lapis")
			if lapis_kapal != null and lapis_kapal is CanvasItem:
				lapis_kapal.visible = not sembunyi

func _kosongkan_info():
	if _panel != null and _panel.has_method("_kosongkan_keterangan"):
		_panel._kosongkan_keterangan()
