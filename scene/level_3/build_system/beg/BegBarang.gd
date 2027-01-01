class_name BegBarang
extends Node2D

const SusunRef := preload("res://scene/Inventory/InventoriSusun.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const ItemDibuangRef := preload("res://scene/Item/ItemDibuang.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const IkonInteraksiRef := preload("res://scene/ui/IkonInteraksi.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

## Beg barang yang jatuh bila pemain, perabot atau kapal musnah.
## Satu struktur simpanan yang sama dengan kapal/storage: setiap entri
## {id, nama, ikon, ikon_path, scene_path, kuantiti}. Part 13 boleh guna
## `spawn`, `tambah_simpanan`, `gabung_simpanan` dan `tarik_simpanan`.
## Beg SP diurus tempatan; beg MP ialah cermin state server (server authoritatif).

signal simpanan_dikemaskini

const TEKSTUR_BEG := preload("res://ikon/bag_kapsul/bag_kapsul_atas_v2_256.png")
const GLOW_SHADER := preload("res://scene/level_3/build_system/beg/glow_outline.gdshader")
const IKON_INVENTORI := preload("res://scene/ui/ship_inventory_icon.svg")
const LETAK_BEG := preload("res://scene/level_3/build_system/beg/LetakBeg.gd")
const PanelInventori := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")

## Semua beg despawn 10 minit selepas muncul. Barang yang belum diambil hilang.
const MASA_DESPAWN: float = 600.0
## Jarak selamat beg daripada badan objek (kapal/pemain) dan entiti lain.
const JARAK_DROP_MIN: float = 14.0
const JARAK_ELAK_PEMAIN: float = 18.0
const JARAK_ELAK_MOB: float = 20.0
const JARAK_ELAK_BEG: float = 18.0
const JARAK_ELAK_KAPAL: float = 10.0
const JEJARI_KAPAL_LALAI: float = 16.0
## Jarak pemain untuk butang inventori beg muncul (sama dengan jarak dekat kapal).
const JARAK_DEKAT: float = 56.0
## Bug 002-5: jarak ikon beg betul-betul dekat dengan pemain. JARAK_GABUNG
## (drop bergabung) tidak berubah.
const JARAK_IKON: float = 32.0
## Jarak maksimum untuk menggabungkan drop baharu ke beg sedia ada (Part 13).
const JARAK_GABUNG: float = 64.0
const SAIZ_BUTANG: float = 46.0
const SafeArea := preload("res://scene/ui/SafeArea.gd")
## Bug 002-1: ikon beg dikecilkan sedikit (46 - 2*11 = 24 px).
const JIDAR_IKON: float = 11.0
## Saiz visual beg di dunia ~10 px (256 px * 0.0390625).
const SKALA_SPRITE: float = 0.0390625
const WARNA_BEG := Color(0.37, 0.83, 1.0)

var simpanan: Array[Dictionary] = []
var _baki_despawn: float = MASA_DESPAWN
var _sprite: Sprite2D = null
var _glow: Sprite2D = null
var _lapis: CanvasLayer = null
var _lapis_panel: CanvasLayer = null
var _butang: Button = null
var _panel: Control = null
var _latar: ColorRect = null
var _ui_dekat: bool = false
var _ui_terdekat: bool = false
var _ui_dalam_kapal: bool = false
var _ui_terbuka: bool = false

func _ready() -> void:
	add_to_group("BegBarang")
	z_index = 4
	# Beg ikut resolver z lapisan TheAquaHusk: ID 0 di atas bumbung -> 51,
	# ID 1 dalam -> 4 (bawah bumbung z 50).
	LapisanRef.daftar_entiti_z(self)
	LapisanRef.z_asal_entiti(self)
	_sprite = Sprite2D.new()
	_sprite.name = "SpriteBeg"
	_sprite.texture = TEKSTUR_BEG
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.scale = Vector2(SKALA_SPRITE, SKALA_SPRITE)
	add_child(_sprite)

	_glow = Sprite2D.new()
	_glow.name = "GlowBeg"
	_glow.texture = TEKSTUR_BEG
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow.scale = Vector2(SKALA_SPRITE * 1.3, SKALA_SPRITE * 1.3)
	var mat := ShaderMaterial.new()
	mat.shader = GLOW_SHADER
	_glow.material = mat
	_glow.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_glow.z_index = -1
	add_child(_glow)
	move_child(_glow, 0)
	_bina_ui()
	_segarkan_butang()

func _bina_ui() -> void:
	_lapis = CanvasLayer.new()
	_lapis.name = "CanvasLayerBeg"
	_lapis.layer = 10
	add_child(_lapis)

	_butang = Button.new()
	_butang.name = "ButangInventori"
	_butang.icon = IKON_INVENTORI
	_butang.expand_icon = true
	_butang.flat = true
	_butang.focus_mode = Control.FOCUS_NONE
	_butang.custom_minimum_size = Vector2(SAIZ_BUTANG, SAIZ_BUTANG)
	_butang.tooltip_text = "Open Bag"
	_butang.anchor_left = 1.0
	_butang.anchor_right = 1.0
	_butang.anchor_top = 0.0
	_butang.anchor_bottom = 0.0
	_butang.offset_left = -58.0
	_butang.offset_right = -12.0
	# Sama kedudukan dengan ikon interaksi/Board, sejajar butang build;
	# ikut inset safe area atas.
	var inset: float = SafeArea.inset_atas()
	_butang.offset_top = 17.0 + inset
	_butang.offset_bottom = 17.0 + SAIZ_BUTANG + inset
	_butang.visible = false
	_butang.pressed.connect(_togol_panel)
	_lapis.add_child(_butang)
	_letak_gaya()

	_lapis_panel = CanvasLayer.new()
	_lapis_panel.name = "CanvasLayerBegPanel"
	LapisanPanelUI.guna_lapis(_lapis_panel)
	add_child(_lapis_panel)

	_latar = ColorRect.new()
	_latar.name = "LatarInventoriBeg"
	_latar.color = Color(0.0, 0.0, 0.0, 0.55)
	_latar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_latar.mouse_filter = Control.MOUSE_FILTER_STOP
	_latar.visible = false
	_lapis_panel.add_child(_latar)

	var panel = PanelInventori.new()
	panel.name = "PanelInventori"
	panel.add_to_group("UI_Dunia")
	panel.visible = false
	_lapis_panel.add_child(panel)
	panel.sediakan(self, "beg")
	panel.ditutup.connect(_tutup_panel)
	_panel = panel

func _letak_gaya() -> void:
	if _butang == null or not is_instance_valid(_butang):
		return
	var gaya := StyleBoxFlat.new()
	gaya.set_border_width_all(2)
	gaya.set_corner_radius_all(10)
	gaya.set_content_margin_all(JIDAR_IKON)
	gaya.bg_color = Color(0.06, 0.16, 0.24, 0.85)
	gaya.border_color = WARNA_BEG
	gaya.shadow_color = Color(WARNA_BEG.r, WARNA_BEG.g, WARNA_BEG.b, 0.45)
	gaya.shadow_size = 7
	_butang.add_theme_stylebox_override("normal", gaya)
	_butang.add_theme_stylebox_override("hover", gaya)
	var ditekan: StyleBoxFlat = gaya.duplicate()
	ditekan.bg_color = Color(WARNA_BEG.r * 0.2, WARNA_BEG.g * 0.2, WARNA_BEG.b * 0.2, 0.9)
	_butang.add_theme_stylebox_override("pressed", ditekan)
	_butang.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _process(delta: float) -> void:
	if not bool(_mp_klien()):
		_baki_despawn = maxf(0.0, _baki_despawn - delta)
		if _baki_despawn <= 0.0:
			queue_free()
			return
	else:
		# Klien MP: masa bila-bila masa rasmi dari server; server yang buang nod.
		_baki_despawn = maxf(0.0, _baki_despawn - delta)
	_kemas_kini_glow()
	_kemas_kini_butang()

func _ada_panel_inventori_terbuka() -> bool:
	var root = get_tree().current_scene
	if root != null:
		var inv = root.find_child("Inventory", true, false)
		if inv != null and inv is CanvasItem and inv.visible:
			return true
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if is_instance_valid(nod) and nod is CanvasItem and nod.visible:
			if str(nod.name) == "PanelInventori":
				return true
	return false

func _sembunyi_hud_kanan(sembunyi: bool) -> void:
	if not sembunyi and _ada_panel_inventori_terbuka():
		return
	if sembunyi:
		# Inventori dibuka: tutup menu bina yang sedang terbuka (state ikut tutup).
		for g in get_tree().get_nodes_in_group("BuildGrid"):
			if is_instance_valid(g) and g.has_method("tutup_mod"):
				g.tutup_mod()
		# Tutup menu pilihan dron dengan cara yang betul (bukan sorok visible).
		for d in get_tree().get_nodes_in_group("DroneDeployer"):
			if is_instance_valid(d) and d.has_method("tutup_menu"):
				d.tutup_menu()
	var root = get_tree().current_scene
	if root == null:
		return
	var canvas = root.get_node_or_null("CanvasLayer")
	if canvas != null:
		for nod in canvas.get_children():
			if nod is CanvasItem and nod.name != "Inventory":
				if nod.has_meta("hud_urus_visible"):
					continue
				nod.visible = not sembunyi
	for hud in get_tree().get_nodes_in_group("HudKanan"):
		if is_instance_valid(hud):
			hud.visible = not sembunyi
	for kapal in get_tree().get_nodes_in_group("ShipLapis"):
		if is_instance_valid(kapal):
			var lapis_kapal = kapal.get("_lapis")
			if lapis_kapal != null:
				lapis_kapal.visible = not sembunyi

func _mp_klien() -> bool:
	return has_meta("id_server") and NetworkManager.aktif and not NetworkManager.mod_server

func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and (bool(p.get_meta("local", false)) or not NetworkManager.aktif):
			return p as Node2D
	return get_tree().get_first_node_in_group("Player") as Node2D

func _kemas_kini_butang() -> void:
	var pemain := _pemain_tempatan()
	if not is_instance_valid(pemain):
		_set_butang(false, false, false)
		return
	var dalam_kapal: bool = pemain.is_in_group("DalamKapal")
	var jarak_beg: float = global_position.distance_to(pemain.global_position)
	var dekat: bool = not dalam_kapal and jarak_beg <= JARAK_IKON
	# Bug 002-5: bila ikon kapal dan ikon beg sama-sama dalam julat, hanya
	# yang paling dekat dengan pemain dipaparkan. Seri: ikon kapal menang.
	var terdekat: bool = dekat and _beg_terdekat(pemain) \
		and not _kapal_lebih_dekat(pemain, jarak_beg)
	var ui_terbuka: bool = KetukanDunia.ada_ui_terbuka(self)
	if ui_terbuka != _ui_terbuka:
		_ui_terbuka = ui_terbuka
		_segarkan_butang()
	_set_butang(dekat, terdekat, dalam_kapal)

func _kemas_kini_glow() -> void:
	if _glow == null or not is_instance_valid(_glow):
		return
	var pemain := _pemain_tempatan()
	var sasaran_alpha: float = 0.0
	if is_instance_valid(pemain):
		var dalam_kapal: bool = pemain.is_in_group("DalamKapal")
		var jarak_beg: float = global_position.distance_to(pemain.global_position)
		if not dalam_kapal and jarak_beg <= JARAK_IKON:
			sasaran_alpha = 0.65
	_glow.modulate.a = lerpf(_glow.modulate.a, sasaran_alpha, 0.25)

## True bila ada kapal yang ikonnya muncul dan lebih dekat daripada beg ini.
func _kapal_lebih_dekat(pemain: Node2D, jarak_beg: float) -> bool:
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		if bool(kapal.get_meta("dari_server", false)):
			continue
		if bool(kapal.get("_dipandu")):
			continue
		if kapal.has_method("_pemain_dalam_kapal_lain") and bool(kapal.call("_pemain_dalam_kapal_lain")):
			continue
		var rosak: bool = bool(kapal.get("_rosak"))
		var had: float = float(kapal.get("JARAK_SCRAP")) if rosak else float(kapal.get("JARAK_DEKAT"))
		if had <= 0.0:
			continue
		var jarak_kapal: float = (kapal as Node2D).global_position.distance_to(pemain.global_position)
		if jarak_kapal <= had + 0.001 and jarak_kapal <= jarak_beg + 0.001:
			return true
	return false

func _beg_terdekat(pemain: Node2D) -> bool:
	var jarak_ini: float = global_position.distance_to(pemain.global_position)
	for nod in get_tree().get_nodes_in_group("BegBarang"):
		if nod == self or not is_instance_valid(nod) or not (nod is Node2D):
			continue
		if (nod as Node2D).global_position.distance_to(pemain.global_position) < jarak_ini - 0.001:
			return false
	# Perabot yang lebih dekat memenangi satu slot ikon interaksi yang sama.
	return not IkonInteraksiRef.perabot_lebih_dekat(pemain, jarak_ini)

func _set_butang(dekat: bool, terdekat: bool, dalam_kapal: bool) -> void:
	if dekat == _ui_dekat and terdekat == _ui_terdekat and dalam_kapal == _ui_dalam_kapal:
		return
	_ui_dekat = dekat
	_ui_terdekat = terdekat
	_ui_dalam_kapal = dalam_kapal
	_segarkan_butang()

## Ada HUD kanan pemain bersatu? Bila ada, slot atas HUD itu yang memaparkan
## ikon beg supaya tiada dua ikon bertindih.
func _ada_hud_pemain() -> bool:
	if not is_inside_tree():
		return false
	return get_tree().get_first_node_in_group("IkonInteraksi") != null

func _segarkan_butang() -> void:
	if _butang == null or not is_instance_valid(_butang):
		return
	var boleh: bool = _ui_dekat and _ui_terdekat and not _ui_dalam_kapal
	var dikendali_hud: bool = _ada_hud_pemain()
	# Bug 002-7: UI lain terbuka -> butang beg disembunyikan, panel tidak ditutup.
	_butang.visible = boleh and not _ui_terbuka and not dikendali_hud
	_butang.disabled = _ui_terbuka or dikendali_hud
	if not boleh:
		_tutup_panel()

func _input(event: InputEvent) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	# Klik pada badan beg boleh buka panel jika pemain dekat (pilihan mudah alih).
	var boleh: bool = _ui_dekat and _ui_terdekat and not _ui_dalam_kapal and not _ui_terbuka
	if not boleh or _panel == null or _panel.visible:
		return
	var tekan: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
		or (event is InputEventScreenTouch and event.pressed)
	if not tekan:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	var pos_dunia := get_global_mouse_position()
	if event is InputEventScreenTouch:
		pos_dunia = get_canvas_transform().affine_inverse() * event.position
	if global_position.distance_to(pos_dunia) <= 18.0:
		_togol_panel()
		get_viewport().set_input_as_handled()

func _togol_panel() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if _panel == null or not is_instance_valid(_panel):
		return
	# Bug 002-7: jangan buka beg di belakang UI lain yang sedang terbuka.
	if not _panel.visible and KetukanDunia.ada_ui_terbuka(self, true):
		return
	var buka: bool = not _panel.visible
	_panel.visible = buka
	if _latar != null:
		_latar.visible = buka
	_sembunyi_hud_kanan(buka)
	if buka:
		_panel.move_to_front()
		if _panel.has_method("angkat_lapisan_seret"):
			_panel.call("angkat_lapisan_seret")
	if buka and _panel.has_method("segarkan"):
		_panel.call("segarkan")
	Sfx.mainkan("menu_fabrikasi" if buka else "menu_tutup", -7.0)

func _tutup_panel() -> void:
	var panel_terbuka: bool = _panel != null and is_instance_valid(_panel) and _panel.visible
	if _panel != null and is_instance_valid(_panel):
		_panel.visible = false
	if _latar != null:
		_latar.visible = false
	_sembunyi_hud_kanan(false)
	if _mp_klien():
		# Bug 002-6: dalam MP, server authoritatif tentukan beg kosong/berisi.
		# Hantar beg_tutup walaupun cermin tempatan masih nampak berisi (contoh
		# pemain lain baru ambil barang terakhir); server semak jarak dan isi.
		if panel_terbuka:
			NetworkManager.send({"type": "beg_tutup", "beg": int(get_meta("id_server", 0))})
		return
	# Bug 002-1 (SP kekal): beg kosong terus despawn bila pemain menutup
	# inventori. Beg berisi kekal sehingga timer 10 minit tamat.
	if not simpanan.is_empty():
		return
	queue_free()

# ==========================================================
# SIMPANAN (API sama dengan kapal/storage)
# ==========================================================
static func _laluan_ikon(ikon) -> String:
	if ikon is Texture2D and not (ikon as Texture2D).resource_path.is_empty():
		return (ikon as Texture2D).resource_path
	if typeof(ikon) == TYPE_STRING and not str(ikon).is_empty() and str(ikon) != "<null>":
		return str(ikon)
	return ""

static func _muat_ikon(ikon_path: String, scene_path: String) -> Texture2D:
	if not ikon_path.is_empty() and ResourceLoader.exists(ikon_path):
		var tex := load(ikon_path)
		if tex is Texture2D:
			return tex as Texture2D
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return null
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return null
	var item = packed.instantiate()
	if item == null:
		return null
	var ikon = null
	if "ikon_barang" in item:
		ikon = item.get("ikon_barang")
	item.free()
	return ikon as Texture2D

## Normalisasi senarai barang: buang entri tidak sah, cantum id sama (jika
## `cantum`) dan muat ikon. `cantum=false` mengekalkan stack split berasingan.
static func normalisasi_senarai(mentah, cantum: bool = true) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	if typeof(mentah) != TYPE_ARRAY:
		return hasil
	var SPR = load("res://scene/astro/StatusPemain.gd")
	for e in mentah:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var id := str(e.get("id", ""))
		if ItemDibuangRef.dibuang(id):
			continue
		var banyak := int(e.get("kuantiti", 0))
		if id.is_empty() or id == "<null>" or banyak <= 0:
			continue
		var ikon = e.get("ikon", null)
		var ikon_path := str(e.get("ikon_path", ""))
		if ikon_path.is_empty():
			ikon_path = _laluan_ikon(ikon)
		var scene_path := str(e.get("scene_path", ""))
		if not (ikon is Texture2D):
			ikon = _muat_ikon(ikon_path, scene_path)
		if ikon_path.is_empty() and ikon is Texture2D:
			ikon_path = (ikon as Texture2D).resource_path
		var nama_item := EquipAuroraRef.nama_kanonik(id, str(e.get("nama", "Item")))
		var boleh_stack: bool = SusunRef.boleh_stack(id)
		var jumpa := false
		if boleh_stack and cantum:
			for g in hasil:
				if str(g.get("id", "")) == id:
					g["kuantiti"] = int(g.get("kuantiti", 0)) + banyak
					SPR.tambah_tamat(g, banyak, e.get("masa_tamat", []))
					if str(g.get("ikon_path", "")).is_empty() and not ikon_path.is_empty():
						g["ikon_path"] = ikon_path
					if str(g.get("scene_path", "")).is_empty() and not scene_path.is_empty():
						g["scene_path"] = scene_path
					jumpa = true
					break
		if not jumpa:
			var ulang: int = 1 if boleh_stack else banyak
			for j in ulang:
				var jumlah: int = banyak if boleh_stack else 1
				var baru := {
					"id": id,
					"nama": nama_item,
					"ikon": ikon,
					"ikon_path": ikon_path,
					"scene_path": scene_path,
					"kuantiti": jumlah,
				}
				DurabilityRef.siapkan(baru, e)
				if DurabilityRef.ada(id):
					if j == 0 and DurabilityRef.uid(baru) != "":
						pass
					elif j == 0:
						DurabilityRef.pastikan_uid(baru)
					else:
						baru["uid"] = DurabilityRef.uid_baru()
				if SPR.adalah_makanan_bertimer(id):
					SPR.tambah_tamat(baru, jumlah, e.get("masa_tamat", []))
				hasil.append(baru)
	DurabilityRef.pastikan_uid_senarai(hasil)
	return hasil

## Senarai JSON-safe untuk fail simpanan/server.
static func senarai_untuk_data(senarai: Array) -> Array:
	var hasil: Array = []
	for e in normalisasi_senarai(senarai, false):
		var entri := {
			"id": str(e.get("id", "")),
			"nama": str(e.get("nama", "Item")),
			"ikon_path": str(e.get("ikon_path", "")),
			"scene_path": str(e.get("scene_path", "")),
			"kuantiti": int(e.get("kuantiti", 0)),
		}
		if e.has("masa_tamat"):
			entri["masa_tamat"] = e.get("masa_tamat")
		if e.has("durability"):
			entri["durability"] = DurabilityRef.nilai(e)
		var uid_e: String = DurabilityRef.uid(e)
		if uid_e != "":
			entri["uid"] = uid_e
		DurabilityRef.siapkan(entri, e)
		hasil.append(entri)
	return hasil

func bilangan_simpanan(id_barang: String) -> int:
	var jumlah := 0
	for e in simpanan:
		if str(e.get("id", "")) == id_barang:
			jumlah += int(e.get("kuantiti", 0))
	return jumlah

## Beg tiada had jenis: semua barang yang jatuh mesti muat.
func boleh_simpan(_id_barang: String) -> bool:
	return true

func tambah_simpanan(data: Dictionary, banyak: int = 1) -> int:
	if banyak <= 0:
		return 0
	var id: String = str(data.get("id", ""))
	if id.is_empty() or id == "<null>":
		return 0
	var nama_item := EquipAuroraRef.nama_kanonik(id, str(data.get("nama", "Item")))
	if not SusunRef.boleh_stack(id):
		# Barang non-stack (cth. drone/Gun): satu entri setiap unit, terus ke
		# senarai simpanan tanpa rekursi tak berkesudahan.
		var ikon_satu = data.get("ikon", null)
		var ikon_path_satu := str(data.get("ikon_path", ""))
		if ikon_path_satu.is_empty():
			ikon_path_satu = _laluan_ikon(ikon_satu)
		var scene_path_satu := str(data.get("scene_path", ""))
		if not (ikon_satu is Texture2D):
			ikon_satu = _muat_ikon(ikon_path_satu, scene_path_satu)
		if ikon_path_satu.is_empty() and ikon_satu is Texture2D:
			ikon_path_satu = (ikon_satu as Texture2D).resource_path
		for i in banyak:
			var satu := {
				"id": id,
				"nama": nama_item,
				"ikon": ikon_satu,
				"ikon_path": ikon_path_satu,
				"scene_path": scene_path_satu,
				"kuantiti": 1,
			}
			DurabilityRef.siapkan(satu, data)
			if DurabilityRef.ada(id):
				if i == 0:
					DurabilityRef.pastikan_uid(satu)
				else:
					satu["uid"] = DurabilityRef.uid_baru()
			var SPR_unit = load("res://scene/astro/StatusPemain.gd")
			SPR_unit.tambah_tamat(satu, 1, data.get("masa_tamat", []))
			simpanan.append(satu)
		DurabilityRef.pastikan_uid_senarai(simpanan)
		simpanan_dikemaskini.emit()
		_segarkan_panel_jika_buka()
		return banyak
	var entri = _cari_entri(id)
	if entri == null:
		var ikon = data.get("ikon", null)
		var ikon_path := str(data.get("ikon_path", ""))
		if ikon_path.is_empty():
			ikon_path = _laluan_ikon(ikon)
		var scene_path := str(data.get("scene_path", ""))
		if not (ikon is Texture2D):
			ikon = _muat_ikon(ikon_path, scene_path)
		if ikon_path.is_empty() and ikon is Texture2D:
			ikon_path = (ikon as Texture2D).resource_path
		entri = {
			"id": id,
			"nama": nama_item,
			"ikon": ikon,
			"ikon_path": ikon_path,
			"scene_path": scene_path,
			"kuantiti": 0,
		}
		simpanan.append(entri)
	entri["nama"] = nama_item
	entri["kuantiti"] = int(entri.get("kuantiti", 0)) + banyak
	var SPR = load("res://scene/astro/StatusPemain.gd")
	SPR.tambah_tamat(entri, banyak, data.get("masa_tamat", []))
	simpanan_dikemaskini.emit()
	_segarkan_panel_jika_buka()
	return banyak

func tolak_simpanan(id_barang: String, banyak: int) -> int:
	if banyak <= 0:
		return 0
	var SPR2 = load("res://scene/astro/StatusPemain.gd")
	var diambil_total := 0
	var baki := banyak
	for i in range(simpanan.size() - 1, -1, -1):
		if baki <= 0:
			break
		var entri: Dictionary = simpanan[i]
		if str(entri.get("id", "")) != id_barang:
			continue
		var ada: int = int(entri.get("kuantiti", 0))
		var ambil: int = mini(ada, baki)
		if ambil <= 0:
			continue
		entri["kuantiti"] = ada - ambil
		SPR2.potong_tamat(entri, ambil)
		baki -= ambil
		diambil_total += ambil
		if int(entri.get("kuantiti", 0)) <= 0:
			simpanan.remove_at(i)
	if diambil_total > 0:
		simpanan_dikemaskini.emit()
		_segarkan_panel_jika_buka()
	return diambil_total

## Gabungkan barang dari beg lain (disediakan untuk Part 13, belum dipakai UI).
func gabung_simpanan(lain: Array) -> void:
	for e in normalisasi_senarai(lain):
		tambah_simpanan(e, int(e.get("kuantiti", 1)))

## Ambil semua barang (untuk gabung/despawn terkawal).
func tarik_semua_simpanan() -> Array[Dictionary]:
	var semua: Array[Dictionary] = normalisasi_senarai(simpanan, false)
	simpanan.clear()
	simpanan_dikemaskini.emit()
	_segarkan_panel_jika_buka()
	return semua

func kosongkan() -> void:
	simpanan.clear()
	simpanan_dikemaskini.emit()
	_segarkan_panel_jika_buka()

func _cari_entri(id_barang: String):
	for e in simpanan:
		if str(e.get("id", "")) == id_barang:
			return e
	return null

func _segarkan_panel_jika_buka() -> void:
	if _panel != null and is_instance_valid(_panel) and _panel.visible and _panel.has_method("segarkan"):
		_panel.call("segarkan")

# ==========================================================
# STATE SERVER / SIMPANAN
# ==========================================================
func pakai_state_beg_server(d: Dictionary) -> void:
	var id_srv := int(d.get("id", 0))
	if id_srv > 0:
		set_meta("id_server", id_srv)
	if d.has("id_lapisan"):
		set_meta(LapisanRef.META_ID_LAPISAN, maxi(0, int(d.get("id_lapisan", 0))))
	if d.has("x") or d.has("y"):
		global_position = Vector2(float(d.get("x", global_position.x)), float(d.get("y", global_position.y)))
	simpanan = normalisasi_senarai(d.get("simpanan", []), false)
	if d.has("baki"):
		_baki_despawn = clampf(float(d.get("baki", MASA_DESPAWN)), 0.0, MASA_DESPAWN)
	if is_inside_tree():
		LapisanRef.atur_z_pada_posisi(self)
	simpanan_dikemaskini.emit()
	_segarkan_panel_jika_buka()

## Data untuk SaveManager SP (ikon_path disimpan, bukan tekstur).
func ke_data() -> Dictionary:
	return {
		"pos_x": global_position.x,
		"pos_y": global_position.y,
		"baki_despawn": _baki_despawn,
		"simpanan": senarai_untuk_data(simpanan),
		"id_lapisan": LapisanRef.id_entiti_dinamik(self),
	}

## Cipta beg dalam dunia. Pulangkan null bila tiada barang.
## `id_lapisan`: ID lapisan kawasan pencipta (0 luar/atas bumbung, 1 dalam
## TheAquaHusk). Lalai -1: tiada tag; resolver tentukan dari posisi.
static func spawn(ibu: Node, pos: Vector2, barang: Array, masa_baki: float = MASA_DESPAWN,
		id_lapisan: int = -1) -> BegBarang:
	# Kekalkan stack split berasingan (contoh simpan/muat beg Split Half).
	var bersih := normalisasi_senarai(barang, false)
	if bersih.is_empty() or ibu == null:
		return null
	var induk: Node = ibu
	var ysort := ibu.get_node_or_null("Y_Sort_Container")
	if ysort != null:
		induk = ysort
	var beg := BegBarang.new()
	beg.name = "BegBarang"
	beg.simpanan = bersih
	beg._baki_despawn = clampf(masa_baki, 0.0, MASA_DESPAWN)
	if id_lapisan >= 0:
		beg.set_meta(LapisanRef.META_ID_LAPISAN, maxi(0, id_lapisan))
	induk.add_child(beg)
	beg.global_position = pos
	LapisanRef.atur_z_pada_posisi(beg)
	return beg

## Cipta beg baharu atau gabungkan ke beg terdekat (Part 13: Drop/Drop All).
## Drop berulang di posisi yang sama masuk ke beg yang sama.
static func spawn_atau_gabung(ibu: Node, pos: Vector2, barang: Array,
		radius: float = JARAK_GABUNG, id_lapisan: int = -1) -> BegBarang:
	var bersih := normalisasi_senarai(barang, false)
	if bersih.is_empty() or ibu == null:
		return null
	var terdekat: BegBarang = null
	var jarak_terdekat: float = radius
	var pokok = ibu.get_tree() if ibu.is_inside_tree() else null
	if pokok != null:
		for nod in pokok.get_nodes_in_group("BegBarang"):
			if not is_instance_valid(nod) or not (nod is BegBarang) or nod.is_queued_for_deletion():
				continue
			if nod.has_meta("id_server"):
				continue
			var jarak: float = (nod as Node2D).global_position.distance_to(pos)
			if jarak <= jarak_terdekat:
				jarak_terdekat = jarak
				terdekat = nod as BegBarang
	if terdekat != null:
		if id_lapisan >= 0 and not terdekat.has_meta(LapisanRef.META_ID_LAPISAN):
			terdekat.set_meta(LapisanRef.META_ID_LAPISAN, maxi(0, id_lapisan))
		for e in bersih:
			terdekat.tambah_simpanan(e, int(e.get("kuantiti", 1)))
		return terdekat
	return spawn(ibu, pos, bersih, MASA_DESPAWN, id_lapisan)

## Jejari badan kapal daripada CollisionShape2D bulatan (lalai 16 px).
static func jejari_kapal(kapal: Node) -> float:
	if kapal == null or not is_instance_valid(kapal):
		return JEJARI_KAPAL_LALAI
	var bentuk := kapal.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk != null and bentuk.shape is CircleShape2D:
		var r: float = (bentuk.shape as CircleShape2D).radius
		if r > 0.0:
			return r
	return JEJARI_KAPAL_LALAI

## Posisi beg yang tidak bertindih dengan kapal, pemain, musuh, beg lain
## atau objek pejal (perabot, dinding, pintu, mesin, batu, pelan bina).
## `jejari_badan` = jejari objek asal (kapal/pemain/storage).
## Calon dicari pada radius terdekat dahulu, kemudian radius bertambah
## tingkat demi tingkat sehingga jumpa ruang kosong. Jika tiada langsung,
## `cadangan` (lalai: pos_asal) digunakan sebagai pilihan terakhir.
static func pos_drop_selamat(ibu: Node, pos_asal: Vector2, jejari_badan: float = 6.0,
		kecuali: Node = null, cadangan: Vector2 = Vector2.INF) -> Vector2:
	var pokok: SceneTree = null
	if ibu != null and is_instance_valid(ibu) and ibu.is_inside_tree():
		pokok = ibu.get_tree()
	var posisi_pemain: Array = []
	if pokok != null:
		for p in pokok.get_nodes_in_group("Player"):
			if p == null or p == kecuali or not is_instance_valid(p) or not (p is Node2D) or p.is_queued_for_deletion():
				continue
			posisi_pemain.append((p as Node2D).global_position)
	var arah: Vector2 = LETAK_BEG.arah_utamaan(pos_asal, posisi_pemain)
	var ruang: PhysicsDirectSpaceState2D = null
	var kecuali_rid: Array[RID] = []
	var dunia: World2D = null
	if ibu != null and is_instance_valid(ibu) and ibu is CanvasItem and (ibu as CanvasItem).is_inside_tree():
		dunia = (ibu as CanvasItem).get_world_2d()
	elif pokok != null and pokok.current_scene is CanvasItem:
		dunia = (pokok.current_scene as CanvasItem).get_world_2d()
	if dunia != null:
		ruang = dunia.direct_space_state
	if kecuali != null and is_instance_valid(kecuali) and kecuali is CollisionObject2D:
		kecuali_rid.append((kecuali as CollisionObject2D).get_rid())
	var q: PhysicsShapeQueryParameters2D = null
	if ruang != null:
		var bentuk := CircleShape2D.new()
		bentuk.radius = LETAK_BEG.JEJARI_BEG
		q = PhysicsShapeQueryParameters2D.new()
		q.shape = bentuk
		q.collision_mask = 1 | 2 | 8 | 16 | 128
		q.collide_with_bodies = true
		q.collide_with_areas = false
		q.exclude = kecuali_rid
	var titik_cadangan: Vector2 = pos_asal if cadangan == Vector2.INF else cadangan
	return LETAK_BEG.cari(pos_asal, jejari_badan, arah,
		func(calon: Vector2) -> bool:
			return _pos_drop_bebas(pokok, calon, kecuali, ruang, q),
		titik_cadangan)

static func _pos_drop_bebas(pokok: SceneTree, calon: Vector2, kecuali: Node,
		ruang: PhysicsDirectSpaceState2D, q: PhysicsShapeQueryParameters2D) -> bool:
	if pokok != null:
		for p in pokok.get_nodes_in_group("Player"):
			if p == null or p == kecuali or not is_instance_valid(p) or not (p is Node2D) or p.is_queued_for_deletion():
				continue
			if (p as Node2D).global_position.distance_to(calon) < JARAK_ELAK_PEMAIN:
				return false
		for s in pokok.get_nodes_in_group("Spaceship"):
			if s == null or s == kecuali or not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
				continue
			if (s as Node2D).global_position.distance_to(calon) < jejari_kapal(s) + JARAK_ELAK_KAPAL:
				return false
		for g in ["enemy", "enemy_mp", "Raider", "Lebah"]:
			for m in pokok.get_nodes_in_group(g):
				if m == null or m == kecuali or not is_instance_valid(m) or not (m is Node2D) or m.is_queued_for_deletion():
					continue
				if (m as Node2D).global_position.distance_to(calon) < JARAK_ELAK_MOB:
					return false
		for b in pokok.get_nodes_in_group("BegBarang"):
			if b == null or b == kecuali or not is_instance_valid(b) or not (b is Node2D) or b.is_queued_for_deletion():
				continue
			if (b as Node2D).global_position.distance_to(calon) < JARAK_ELAK_BEG:
				return false
	if ruang != null and q != null:
		q.transform = Transform2D(0.0, calon)
		if not ruang.intersect_shape(q, 1).is_empty():
			return false
	return true

## Cipta beg daripada kandungan nod yang musnah. Nod boleh sediakan
## `senarai_drop_beg()` atau properti `simpanan` / `inventori_perabot`.
static func spawn_dari_nod(nod: Node, pos: Vector2) -> BegBarang:
	if not is_instance_valid(nod):
		return null
	var barang: Array = []
	if nod.has_method("senarai_drop_beg"):
		var hasil = nod.call("senarai_drop_beg")
		if hasil is Array:
			barang = hasil
	elif nod.get("simpanan") != null and typeof(nod.get("simpanan")) == TYPE_ARRAY:
		barang = (nod.get("simpanan") as Array).duplicate(true)
	elif nod.get("inventori_perabot") != null and typeof(nod.get("inventori_perabot")) == TYPE_ARRAY:
		barang = (nod.get("inventori_perabot") as Array).duplicate(true)
	if normalisasi_senarai(barang).is_empty():
		return null
	var ibu: Node = nod.get_tree().current_scene if nod.is_inside_tree() and nod.get_tree().current_scene != null else nod.get_parent()
	return spawn(ibu, pos, barang, MASA_DESPAWN, LapisanRef.id_pencipta_entiti(nod))

## Cipta beg daripada data simpanan SP.
static func dari_data(ibu: Node, data: Dictionary) -> BegBarang:
	if typeof(data) != TYPE_DICTIONARY:
		return null
	return spawn(ibu, Vector2(float(data.get("pos_x", 0.0)), float(data.get("pos_y", 0.0))),
		data.get("simpanan", []), float(data.get("baki_despawn", MASA_DESPAWN)),
		int(data.get("id_lapisan", -1)))
