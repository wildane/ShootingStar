class_name PlayerInventoryUI
extends Control

var _panel = null
var _latar = null

func _ready():
	add_to_group("UI_Dunia")
	LapisanPanelUI.daftar_panel(self, true)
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
	# Pastikan popup dunia kekal tersembunyi jika panel lain masih terbuka.
	if is_inside_tree():
		LapisanPanelUI.kemas_kini_popup(get_tree(), true)

	# Bina latar dan panel sekali sahaja; jangan cipta salinan setiap kali
	# keterlihatan berubah (boleh tinggalkan panel bertindih/overlay lama).
	if _latar == null:
		_latar = ColorRect.new()
		_latar.name = "LatarInventoriPlayer"
		_latar.color = Color(0.0, 0.0, 0.0, 0.55)
		_latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_latar.mouse_filter = Control.MOUSE_FILTER_STOP
		_latar.visible = false
		add_child(_latar)
	if _panel == null:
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

func _ada_panel_inventori_terbuka() -> bool:
	# Semak panel lain (kapal/beg) yang masih terbuka.
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if is_instance_valid(nod) and nod is CanvasItem and nod.visible:
			if str(nod.name) == "PanelInventori":
				return true
	return false

func _sembunyi_hud(sembunyi: bool) -> void:
	# Bila panel ditutup, jangan tunjuk HUD kalau panel lain masih terbuka.
	if not sembunyi and _ada_panel_inventori_terbuka():
		return
	if sembunyi:
		# Inventori dibuka: tutup menu bina yang sedang terbuka (state ikut tutup).
		for g in get_tree().get_nodes_in_group("BuildGrid"):
			if is_instance_valid(g) and g.has_method("tutup_mod"):
				g.tutup_mod()
	var canvas = null
	var adegan = get_tree().current_scene
	if adegan != null:
		canvas = adegan.get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = get_parent()
	if canvas != null:
		for nod in canvas.get_children():
			if nod == self:
				continue
			if nod is CanvasItem:
				# Menu yang urus keterlihatannya sendiri (cth PilihanBina BuildGrid)
				# tidak boleh dipaksa visible oleh HUD.
				if nod.has_meta("hud_urus_visible"):
					continue
				nod.visible = not sembunyi
	# HUD kanan yang berdaftar dalam kumpulan "HudKanan" (PlayerHpHud,
	# IkonTembak, dan lain-lain yang ditambah kemudian).
	for hud in get_tree().get_nodes_in_group("HudKanan"):
		if is_instance_valid(hud):
			hud.visible = not sembunyi
	var root = get_tree().current_scene
	if root != null and root.has_method("get"):
		var peta = root.get("peta")
		if peta != null and peta is CanvasItem:
			peta.visible = not sembunyi
	# Kapal angkasa juga ada HUD kanan sendiri (_lapis layer 10): butang sisi,
	# HP/tenaga kapal. Sorok/tunjuk semua kapal yang wujud.
	for kapal in get_tree().get_nodes_in_group("ShipLapis"):
		if is_instance_valid(kapal):
			var lapis_kapal = kapal.get("_lapis")
			if lapis_kapal != null:
				lapis_kapal.visible = not sembunyi

func _kosongkan_info():
	if _panel != null and _panel.has_method("_kosongkan_keterangan"):
		_panel._kosongkan_keterangan()
