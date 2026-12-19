# ==========================================================
# FAIL: inventory.gd - pembalut bagi panel inventory pemain (ShipInventoryPanel)
# ==========================================================
class_name InventoryUI
extends Control

var _panel = null

func _ready():
	add_to_group("UI_Dunia")
	self.visible = false
	self.mouse_filter = Control.MOUSE_FILTER_STOP

	var skrip_panel = load("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
	_panel = skrip_panel.new()
	add_child(_panel)
	_panel.sediakan(null, "pemain")
	if _panel.has_signal("ditutup"):
		_panel.ditutup.connect(func(): self.visible = false)

func show_inventory():
	self.visible = true
	if _panel != null:
		_panel.visible = true
		if _panel.has_method("show_inventory"):
			_panel.show_inventory()

func _kosongkan_info():
	if _panel != null and _panel.has_method("_kosongkan_keterangan"):
		_panel._kosongkan_keterangan()
