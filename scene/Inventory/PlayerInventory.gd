class_name PlayerInventoryUI
extends Control

## HUD Player Inventory: satu nod Control yang memegang panel Player Inventory
## semasa (Inventory / Equipment / Tools & Weapon). Semua paparan guna panel
## ShipInventoryPanel yang sama; hanya ruang stat ditukar dengan slot.
## Butang Equipment dan Tools / Weapon dibina di dalam panel dan memanggil
## buka_paparan() di sini untuk menukar mod paparan.

const MOD_PEMAIN: String = "pemain"
const MOD_EQUIPMENT: String = "pemain_equipment"
const MOD_TOOLS_WEAPON: String = "pemain_tools_weapon"
const MOD_STATUS: String = "pemain_status"
const NAMA_PAPARAN: Dictionary = {
	MOD_PEMAIN: "Inventory",
	MOD_EQUIPMENT: "Equipment",
	MOD_TOOLS_WEAPON: "Tools / Weapon",
	MOD_STATUS: "Status",
}

## Isyarat: panel semasa bertukar (panel, mod). DroneDeployer mendengar isyarat
## ini untuk bina child button Tool / Weapon yang dipilih dalam UI Tools / Weapon.
signal panel_ditukar(panel, mod: String)

var _panel = null
var _latar = null
var _mod: String = MOD_PEMAIN

func _ready() -> void:
	add_to_group("UI_Dunia")
	add_to_group("PlayerInventoryHUD")
	LapisanPanelUI.daftar_panel(self, true)
	self.visible = false
	self.mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_on_visibility_changed)

func _on_visibility_changed() -> void:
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
	# Bile HUD disembunyikan dari luar (cth butang Inventory HUD), tutup panel
	# semasa dan lupakan mod supaya show_inventory() membuka paparan Inventory.
	if not self.visible:
		if _panel != null and is_instance_valid(_panel):
			_panel.visible = false
		_mod = MOD_PEMAIN
	# Bina latar dan panel (mod Inventory) sekali sahaja; jangan cipta salinan
	# setiap kali keterlihatan berubah.
	if _latar == null:
		_latar = ColorRect.new()
		_latar.name = "LatarInventoriPlayer"
		_latar.color = Color(0.0, 0.0, 0.0, 0.55)
		_latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_latar.mouse_filter = Control.MOUSE_FILTER_STOP
		_latar.visible = self.visible
		add_child(_latar)
	if self.visible and _panel != null and is_instance_valid(_panel):
		_panel.visible = true
	if _panel == null and self.visible:
		_bina_panel(_mod)

## Tutup panel semasa tanpa isyarat ditutup (pertukaran paparan / tutup HUD).
func _tutup_panel_semasa() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.visible = false
		_panel.queue_free()
	_panel = null

func _bina_panel(mod: String) -> void:
	_tutup_panel_semasa()
	_mod = mod
	var skrip_panel = load("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
	_panel = skrip_panel.new()
	_panel.name = "PanelInventori"
	add_child(_panel)
	_panel.sediakan(null, _mod)
	if _panel.has_signal("ditutup"):
		_panel.ditutup.connect(_on_panel_ditutup)
	if self.visible:
		_panel.visible = true
		if _panel.has_method("show_inventory"):
			_panel.show_inventory()

func _on_panel_ditutup() -> void:
	self.visible = false

func _lapor_panel_ditukar() -> void:
	panel_ditukar.emit(_panel, _mod)

func show_inventory() -> void:
	buka_paparan(MOD_PEMAIN)

## Togol HUD Player Inventory dari pintasan papan kekunci. Bila butang HUD
## Inventory wujud, guna laluan yang sama seperti tekan butang itu.
func toggol_inventori() -> bool:
	if LapisanPanelUI.ui_dikunci(self):
		return false
	if is_inside_tree():
		var akar := get_tree().current_scene
		if akar != null:
			var btn := akar.find_child("InventoryButton", true, false)
			if btn != null and btn.has_method("_on_self_pressed"):
				btn.call("_on_self_pressed")
				return true
	if self.visible:
		self.visible = false
		_kosongkan_info()
		return true
	show_inventory()
	return true

## Tab: tukar paparan Stat -> Equipment -> Tools / Weapon -> Stat.
func tukar_tab_pintasan() -> bool:
	if not visible:
		return false
	var semasa: String = _mod
	if _panel != null and is_instance_valid(_panel):
		var mod_panel := str(_panel.get("mod_sumber"))
		if mod_panel != "":
			semasa = mod_panel
	var urutan: Array[String] = [MOD_PEMAIN, MOD_EQUIPMENT, MOD_TOOLS_WEAPON]
	var indeks: int = urutan.find(semasa)
	var seterusnya: String = urutan[(indeks + 1) % urutan.size()] if indeks >= 0 else MOD_PEMAIN
	buka_paparan(seterusnya)
	return true

## Tukar paparan HUD Player: Inventory (stat), Equipment (4 slot) atau
## Tools / Weapon (slot Tool + Weapon). Semua guna panel yang sama.
func buka_paparan(mod: String) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if mod != MOD_PEMAIN and mod != MOD_EQUIPMENT and mod != MOD_TOOLS_WEAPON and mod != MOD_STATUS:
		mod = MOD_PEMAIN
	_sembunyi_hud(true)
	self.visible = true
	# Semak juga mod_sumber panel sebenar: _mod boleh direset ke "pemain" bila
	# panel disembunyikan, jadi jangan guna semula panel mod lain (cth kembali
	# dari Equipment / Tools / Weapon ke Stat).
	var panel_sepadan: bool = _panel != null and is_instance_valid(_panel) \
		and _mod == mod and str(_panel.get("mod_sumber")) == mod
	if not panel_sepadan:
		_bina_panel(mod)
	else:
		_panel.visible = true
		if _panel.has_method("show_inventory"):
			_panel.show_inventory()
	_lapor_panel_ditukar()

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
	if _panel != null and is_instance_valid(_panel) and _panel.has_method("_kosongkan_keterangan"):
		_panel._kosongkan_keterangan()
