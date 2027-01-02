extends StaticBody2D

# 🔴 Rujukan Nod Utama
@onready var sprite = get_node_or_null("Sprite2D")
@onready var area_penderia = get_node_or_null("Area2D")
const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PANEL_REPAIR := preload("res://scene/level_3/build_system/PanelRepair.gd")
const ResearchDataRef := preload("res://scene/level_3/build_system/research_table/ResearchData.gd")
const ResearchStorageRef := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")
const WARNA_CUKUP := Color(0.5, 0.95, 0.62, 1.0)
const WARNA_KURANG := Color(1.0, 0.44, 0.44, 1.0)
const WARNA_MAKLUMAT := Color(0.72, 0.86, 0.95, 1.0)

@onready var menu_ui = get_node_or_null("CanvasLayer/Pusat/MenuUI")
@onready var butang_tutup = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
@onready var butang_demolish = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")
@onready var label_status = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/Header/LabelStatus")
@onready var _kad_research = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess")
@onready var _btn_research = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess/Baris/ButangCraftBaris")
@onready var _baris_craft = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess/Baris/BarisCraft")
@onready var _bar_progres = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess/Baris/BarisCraft/BarKemajuan")
@onready var _label_unit = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess/Baris/BarisCraft/LabelUnit")
@onready var _btn_cancel = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess/Baris/BarisCraft/ButangCancel")
@onready var _label_masa = get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadStorageAccess/Baris/Kuantiti/LabelMasa")

# 🔴 Tetapan Konfigurasi Dinamik
var player_dekat: bool = false
var masa_ketikan_terakhir: float = 0.0
const SELA_MASA_MINIMUM: float = 0.2  

@export var power_required: float = 20.0  
var has_power: bool = false               
var inverter_pembekal: Node2D = null

## Panel baiki di atas butang menu (kelihatan hanya bila meja rosak).
var _panel_repair = null

# Multiplayer: UI penyelidikan dan state daripada server. Single player kekal
# dengan menu asal (Close/Demolish) tanpa perubahan logik.
var _mp_klien: bool = false
var _research_state: Dictionary = {}
var _research_ui_dibina: bool = false
var _research_ui: VBoxContainer = null
var _research_status_label: Label = null
var _research_bar: ProgressBar = null
var _research_progres_label: Label = null
var _research_list_box: VBoxContainer = null
var _research_error_label: Label = null
var _research_sig: String = "<belum>"
# Single player: logik Storage Access (Fasa 1). MP/MP-host tidak guna state ini.
var _sp_aktif: bool = false
var _research_sp: Dictionary = {}
var _ui_tick_sp: float = 0.0
var _stok_mp: Dictionary = {}
var _kad_pekerja: Dictionary = {}
var _kad_pekerja_dibina: bool = false

func _ready():
	# 1. Masuk group perabot
	add_to_group("Furniture") 
	add_to_group("ResearchTable")
	_mp_klien = NetworkManager.aktif and not NetworkManager.mod_server
	_sp_aktif = not NetworkManager.aktif and not NetworkManager.mod_server
	_research_sp = ResearchStorageRef.state_baru()

	# 2. Sediakan sambungan isyarat (signals)
	if area_penderia:
		area_penderia.input_pickable = true
		area_penderia.body_entered.connect(_on_body_entered)
		area_penderia.body_exited.connect(_on_body_exited)
		# Laluan input_event Area2D tidak disambung: _input sahaja (satu laluan).
		
	if menu_ui:
		menu_ui.hide()
		TemaPerabot.pasang(menu_ui)
		
	if butang_tutup: butang_tutup.pressed.connect(_on_butang_tutup_pressed)
	if butang_demolish: butang_demolish.pressed.connect(_on_butang_demolish_pressed)

	_bina_panel_repair()
	if _mp_klien:
		_sedia_ui_research_mp()
	elif _sp_aktif:
		_sedia_ui_research_sp()
	else:
		_sembunyi_ui_research_sp()
	_kemas_kini_warna_visual()
	PowerGridRef.daftar_perabot(self)

# Panel baiki: bahan repair + butang Repair di atas butang tutup/demolish.
func _bina_panel_repair() -> void:
	if menu_ui == null:
		return
	var vbox := menu_ui.get_node_or_null("VBoxContainer")
	if vbox == null:
		return
	_panel_repair = PANEL_REPAIR.new()
	vbox.add_child(_panel_repair)
	vbox.move_child(_panel_repair, 1)
	_panel_repair.sediakan(self)
	_panel_repair.selesai_baiki.connect(_segarkan_repair)

func _segarkan_repair() -> void:
	if is_instance_valid(_panel_repair):
		_panel_repair.segarkan()

# 🔴 Sistem Pengurusan Kuasa Elektrik
func set_power_status(status_elektrik: bool, pembekal: Node2D = null) -> void:
	var pembekal_baru: Node2D = inverter_pembekal
	if status_elektrik:
		pembekal_baru = pembekal
	else:
		if inverter_pembekal == pembekal or pembekal == null:
			pembekal_baru = null
	if has_power == status_elektrik and inverter_pembekal == pembekal_baru:
		return
	has_power = status_elektrik
	inverter_pembekal = pembekal_baru
	_kemas_kini_warna_visual()
	_kemas_kini_ui_sp()

# 🔴 Sistem Visual Feedback
func _kemas_kini_warna_visual() -> void:
	if not sprite: return
	# Sorotan hijau hanya untuk pemain berjalan kaki, bukan dari dalam kapal.
	if player_dekat and KetukanDunia.pemain_berjalan_kaki(self):
		sprite.modulate = Color(0.3, 1.0, 0.3, 1.0)
	else:
		if has_power:
			sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			sprite.modulate = Color(0.4, 0.4, 0.4, 1.0)


## Semasa pemain dekat, warna sentiasa diselaraskan: hijau bila berjalan kaki,
## padam serta-merta bila pemain menaiki kapal.
func _process(delta: float) -> void:
	if player_dekat:
		_kemas_kini_warna_visual()
	if _sp_aktif:
		_proses_research_sp(delta)

# 🔴 Penderia Jarak Player
func _on_body_entered(body: Node2D):
	if body is CharacterBody2D:
		player_dekat = true
		_kemas_kini_warna_visual() 

func _on_body_exited(body: Node2D):
	if body is CharacterBody2D:
		player_dekat = false
		_kemas_kini_warna_visual() 
		if menu_ui: menu_ui.hide() 

# 🔴 Input Klik / Sentuhan Objek
# =========================
# Klik mouse pada PC
# =========================
# AstroStateMachine menandakan setiap klik kiri mouse sebagai "handled" dalam
# _unhandled_input, jadi physics picking Area2D dibatalkan dan input_event
# perabot tidak pernah dicetus pada PC. _input berjalan lebih awal, jadi klik
# dihantar ke pengendali sedia ada sebagai sentuhan maya.
func _input(event: InputEvent) -> void:
	# Satu laluan input sahaja: sentuhan sebenar atau tetikus sebenar. Tetikus
	# tiruan daripada sentuhan ditolak, jadi satu ketukan tidak menjadi dua.
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
		return
	# Konsol hanya boleh diakses bila pemain berjalan kaki, bukan dari dalam kapal.
	if not KetukanDunia.pemain_berjalan_kaki(self):
		return
	if not player_dekat or area_penderia == null:
		return
	# Jangan rampas ketukan yang sepatutnya milik butang/panel UI.
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	if KunciMenuSentuh.dalam_menu(menu_ui, pos):
		return
	if not _klik_dalam_kawasan(pos):
		return
	var sentuhan := InputEventScreenTouch.new()
	sentuhan.index = 0
	sentuhan.position = pos
	sentuhan.pressed = true
	_on_area_input_event(get_viewport(), sentuhan, 0)
	get_viewport().set_input_as_handled()


# Zon klik perabot ikut CollisionShape2D pada Area2D, dengan sedikit toleransi.
func _klik_dalam_kawasan(pos_skrin: Vector2) -> bool:
	var titik: Vector2 = area_penderia.to_local(get_canvas_transform().affine_inverse() * pos_skrin)
	var ada_bentuk := false
	for anak in area_penderia.get_children():
		if anak is CollisionShape2D and anak.shape is RectangleShape2D:
			ada_bentuk = true
			var jejari: Vector2 = anak.shape.size * 0.5 + Vector2(2.0, 2.0)
			if Rect2(anak.position - jejari, jejari * 2.0).has_point(titik):
				return true
	if ada_bentuk:
		return false
	return titik.length() < 24.0


# =========================
func _on_area_input_event(_viewport: Node, event: InputEvent, _shape_idx: int):
	var ada_sentuhan = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	if ada_sentuhan and player_dekat and KetukanDunia.pemain_berjalan_kaki(self):
		# Satu tindakan bagi setiap bingkai: event kedua bagi ketukan sama ditelan.
		if not KetukanDunia.mula_tindakan():
			return
		
		if menu_ui:
			# Menu yang sedang terbuka akan ditutup: mainkan bunyi tutup generik.
			if menu_ui.visible:
				Sfx.mainkan("menu_tutup", -7.0)
			menu_ui.visible = !menu_ui.visible
			if menu_ui.visible:
				KunciMenuSentuh.kunci(menu_ui)
				Sfx.mainkan("menu_kajian", -7.0)
				_segarkan_repair()
				_kemas_kini_ui_sp()
				if _mp_klien:
					_research_hantar_mesej({"type": "research_buka"})
		get_viewport().set_input_as_handled()

# 🔴 Pengurusan Butang UI
func _on_butang_tutup_pressed(): 
	Sfx.mainkan("menu_tutup", -7.0)
	if menu_ui: menu_ui.hide()

# Kos bina ikut ResearchTable_Preview.tscn: 3 Basic Iron Ore.
# Sumber tunggal: server multiplayer juga guna fungsi statik ini.
static func kos_bina_data() -> Array:
	return ResearchDataRef.kos_bina_data()

func kos_bina() -> Array:
	var hasil: Array = []
	for d in ResearchDataRef.kos_bina_data():
		hasil.append({
			"id": str(d["id"]),
			"nama": str(d["nama"]),
			"ikon": load(str(d["ikon_path"])),
			"scene_path": str(d["scene_path"]),
			"diperlukan": int(d["jumlah"]),
		})
	return hasil

func _on_butang_demolish_pressed() -> void:
	# Tanya pengesahan dahulu; bahan baru dipulangkan selepas pemain sahkan.
	DialogSahkan.tanya(self, "DEMOLISH", "Demolish Research Table?", "Demolish", _roboh_sekarang)

func _roboh_sekarang() -> void:
	# Multiplayer: hantar permintaan ke server; server yang sahkan dan siar perubahan.
	if NetworkManager.aktif and not NetworkManager.mod_server and bool(get_meta("server_spawned", false)):
		NetworkManager.send({"type": "research_demolish", "x": global_position.x, "y": global_position.y})
		return
	print("Sistem Khas: Objek perabot telah dimusnahkan!")
	# Perabot yang rosak dirobohkan tanpa pulangan bahan langsung.
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
	player_dekat = false
	if sprite: sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	PowerGridRef.nyahdaftar_perabot(self)
	# Bunyi roboh siap yang sama macam nyahbina tile: perabot runtuh berkecai.
	Sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()

# ==========================================================
# MULTIPLAYER: UI & STATE PENYELIDIKAN (server-authoritative)
# ==========================================================
# Single player tidak membina UI ini dan tidak menghantar sebarang mesej.
# Klien MP hanya hantar input buka/mula/bayar; server sahkan bahan, potong
# inventori, jalankan masa dan tentukan hasil, kemudian siar state kepada
# semua klien melalui research_state / snapshot.
func _research_hantar_mesej(mesej: Dictionary) -> void:
	if not NetworkManager.aktif or NetworkManager.mod_server:
		return
	var data: Dictionary = mesej.duplicate(true)
	if not data.has("x"):
		data["x"] = global_position.x
	if not data.has("y"):
		data["y"] = global_position.y
	NetworkManager.send(data)

func _research_sediakan_ui() -> void:
	if _research_ui_dibina or menu_ui == null:
		return
	var akar_v := menu_ui.get_node_or_null("VBoxContainer") as VBoxContainer
	if akar_v == null:
		return
	_research_ui_dibina = true
	menu_ui.custom_minimum_size = Vector2(264.0, 420.0)
	menu_ui.offset_left = -132.0
	menu_ui.offset_right = 132.0
	menu_ui.offset_top = -220.0
	menu_ui.offset_bottom = 220.0
	_research_ui = VBoxContainer.new()
	_research_ui.name = "ResearchUI"
	_research_ui.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_research_ui.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_research_ui.add_theme_constant_override("separation", 4)
	akar_v.add_child(_research_ui)
	akar_v.move_child(_research_ui, 1)

	_research_status_label = Label.new()
	_research_status_label.name = "StatusPenyelidikan"
	_research_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_research_status_label.add_theme_font_size_override("font_size", 8)
	_research_status_label.add_theme_color_override("font_color", WARNA_MAKLUMAT)
	_research_status_label.text = "Waiting for server..."
	_research_ui.add_child(_research_status_label)

	var baris := HBoxContainer.new()
	baris.add_theme_constant_override("separation", 4)
	_research_ui.add_child(baris)
	_research_bar = ProgressBar.new()
	_research_bar.name = "BarPenyelidikan"
	_research_bar.min_value = 0.0
	_research_bar.max_value = 1.0
	_research_bar.step = 0.001
	_research_bar.show_percentage = false
	_research_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_research_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baris.add_child(_research_bar)
	_research_progres_label = Label.new()
	_research_progres_label.custom_minimum_size = Vector2(34.0, 0.0)
	_research_progres_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_research_progres_label.add_theme_font_size_override("font_size", 8)
	_research_progres_label.text = "0%"
	baris.add_child(_research_progres_label)

	var skrol := ScrollContainer.new()
	skrol.name = "SkrolPenyelidikan"
	skrol.custom_minimum_size = Vector2(0.0, 238.0)
	skrol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skrol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skrol.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_research_ui.add_child(skrol)

	_research_list_box = VBoxContainer.new()
	_research_list_box.name = "SenaraiPenyelidikan"
	_research_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_research_list_box.add_theme_constant_override("separation", 4)
	skrol.add_child(_research_list_box)

	_research_error_label = Label.new()
	_research_error_label.name = "RalatPenyelidikan"
	_research_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_research_error_label.add_theme_font_size_override("font_size", 7)
	_research_error_label.add_theme_color_override("font_color", WARNA_KURANG)
	_research_error_label.text = ""
	_research_ui.add_child(_research_error_label)
	_research_kemas_ui()

func _research_gaya_kad(aktif: bool) -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.04, 0.11, 0.16, 0.82) if aktif else Color(0.03, 0.07, 0.10, 0.62)
	gaya.border_color = Color(0.37, 0.83, 1.0, 0.75) if aktif else Color(0.3, 0.5, 0.62, 0.45)
	gaya.set_border_width_all(1)
	gaya.set_corner_radius_all(3)
	gaya.set_content_margin_all(4.0)
	return gaya

func _research_bina_kad(def: Dictionary) -> PanelContainer:
	var kad := PanelContainer.new()
	var status := str(def.get("status", "dikunci"))
	kad.add_theme_stylebox_override("panel", _research_gaya_kad(status == "aktif"))
	kad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var susun := VBoxContainer.new()
	susun.add_theme_constant_override("separation", 2)
	kad.add_child(susun)

	var kepala := HBoxContainer.new()
	kepala.add_theme_constant_override("separation", 4)
	susun.add_child(kepala)
	var nama := Label.new()
	nama.text = str(def.get("nama", "Research"))
	nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nama.add_theme_font_size_override("font_size", 9)
	kepala.add_child(nama)
	var lencana := Label.new()
	lencana.add_theme_font_size_override("font_size", 7)
	match status:
		"selesai":
			lencana.text = "COMPLETED"
			lencana.add_theme_color_override("font_color", WARNA_CUKUP)
		"aktif":
			lencana.text = "RESEARCHING"
			lencana.add_theme_color_override("font_color", WARNA_MAKLUMAT)
		"tersedia":
			lencana.text = "AVAILABLE"
			lencana.add_theme_color_override("font_color", WARNA_CUKUP)
		_:
			lencana.text = "LOCKED"
			lencana.add_theme_color_override("font_color", WARNA_KURANG)
	kepala.add_child(lencana)

	var penerangan := Label.new()
	penerangan.text = str(def.get("penerangan", ""))
	penerangan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	penerangan.add_theme_font_size_override("font_size", 7)
	penerangan.add_theme_color_override("font_color", WARNA_MAKLUMAT)
	susun.add_child(penerangan)

	for b in def.get("kos", []):
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var baris_b := HBoxContainer.new()
		baris_b.add_theme_constant_override("separation", 3)
		susun.add_child(baris_b)
		var ipath := str(b.get("ikon_path", ""))
		if ipath != "" and ResourceLoader.exists(ipath):
			var ikon := TextureRect.new()
			ikon.custom_minimum_size = Vector2(10.0, 10.0)
			ekspand_ikon(ikon)
			ikon.texture = load(ipath)
			baris_b.add_child(ikon)
		var label_b := Label.new()
		label_b.text = "%s x %d" % [str(b.get("nama", b.get("id", ""))), int(b.get("jumlah", 0))]
		label_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label_b.add_theme_font_size_override("font_size", 7)
		baris_b.add_child(label_b)

	var prasyarat: Array = def.get("prasyarat", [])
	if not prasyarat.is_empty():
		var lbl_p := Label.new()
		var nama_p: Array = []
		for pid in prasyarat:
			var pd := ResearchDataRef.cari(str(pid))
			nama_p.append(str(pd.get("nama", pid)))
		lbl_p.text = "Requires: " + ", ".join(nama_p)
		lbl_p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_p.add_theme_font_size_override("font_size", 7)
		lbl_p.add_theme_color_override("font_color", Color(1.0, 0.75, 0.45, 1.0))
		susun.add_child(lbl_p)

	var bayaran = def.get("bayaran", {})
	if typeof(bayaran) == TYPE_DICTIONARY and not bayaran.is_empty():
		var lbl_bayar := Label.new()
		var oleh := str(bayaran.get("oleh", ""))
		lbl_bayar.text = "Paid" + (" by " + oleh if oleh != "" else "")
		lbl_bayar.add_theme_font_size_override("font_size", 6)
		lbl_bayar.add_theme_color_override("font_color", WARNA_CUKUP)
		susun.add_child(lbl_bayar)

	var butang := Button.new()
	butang.name = "ButangResearch_%s" % str(def.get("id", ""))
	butang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang.add_theme_font_size_override("font_size", 8)
	match status:
		"tersedia":
			butang.text = "Start Research (Pay)"
			butang.disabled = false
			butang.pressed.connect(_research_minta_bayar.bind(str(def.get("id", ""))))
		"aktif":
			butang.text = "Researching..."
			butang.disabled = true
		"selesai":
			butang.text = "Completed"
			butang.disabled = true
		_:
			butang.text = "Locked"
			butang.disabled = true
	susun.add_child(butang)
	return kad

func ekspand_ikon(ikon: TextureRect) -> void:
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

func _research_kemas_ui() -> void:
	if not _research_ui_dibina or not is_instance_valid(_research_ui):
		return
	if _research_state.is_empty():
		_research_status_label.text = "Waiting for server..."
		return
	var aktif := str(_research_state.get("aktif", ""))
	var progres := clampf(float(_research_state.get("progres", 0.0)), 0.0, 1.0)
	if is_instance_valid(_research_bar):
		_research_bar.value = progres
	if is_instance_valid(_research_progres_label):
		_research_progres_label.text = "%d%%" % roundi(progres * 100.0)
	if aktif != "":
		var def := ResearchDataRef.cari(aktif)
		var nama := str(def.get("nama", aktif))
		var masa := float(_research_state.get("masa", 0.0))
		var masa_maks := float(_research_state.get("masa_maks", 0.0))
		_research_status_label.text = "Researching: %s (%d/%ds)" % [nama, floori(masa), ceili(masa_maks)]
		_research_status_label.add_theme_color_override("font_color", WARNA_MAKLUMAT)
	else:
		_research_status_label.text = "Shared research. Pay materials from your inventory to start a project."
		_research_status_label.add_theme_color_override("font_color", WARNA_MAKLUMAT)

	var sig := aktif + "|" + str(_research_state.get("pilih", ""))
	for def in _research_state.get("senarai", []):
		if typeof(def) == TYPE_DICTIONARY:
			sig += "%s:%s;" % [str(def.get("id", "")), str(def.get("status", ""))]
	if sig == _research_sig:
		return
	_research_sig = sig
	if not is_instance_valid(_research_list_box):
		return
	for anak in _research_list_box.get_children():
		_research_list_box.remove_child(anak)
		anak.queue_free()
	for def in _research_state.get("senarai", []):
		if typeof(def) != TYPE_DICTIONARY:
			continue
		_research_list_box.add_child(_research_bina_kad(def))

func _research_minta_bayar(id_projek: String) -> void:
	if not NetworkManager.aktif or NetworkManager.mod_server:
		return
	if id_projek == "":
		return
	if is_instance_valid(_research_error_label):
		_research_error_label.text = ""
	_research_hantar_mesej({"type": "research_bayar", "id": id_projek})

func _bina_kad_pekerja() -> void:
	if _kad_pekerja_dibina or menu_ui == null:
		return
	var sar = menu_ui.get_node_or_null("VBoxContainer/SenaraiResipi")
	if sar == null:
		return
	_kad_pekerja_dibina = true
	for def in ResearchStorageRef.semua_projek():
		var id := str(def.get("id", ""))
		var kad := PanelContainer.new()
		kad.name = "Kad" + str(def.get("nama", id)).replace(" ", "")
		kad.custom_minimum_size = Vector2(0, 60)
		kad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var baris := HBoxContainer.new()
		baris.add_theme_constant_override("separation", 2)
		kad.add_child(baris)
		var kiri := VBoxContainer.new()
		kiri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kiri.add_theme_constant_override("separation", 2)
		baris.add_child(kiri)
		var nama := Label.new()
		nama.name = "NamaResipi"
		nama.custom_minimum_size = Vector2(78, 0)
		nama.text = str(def.get("nama", "Research"))
		nama.add_theme_font_size_override("font_size", 10)
		nama.clip_text = true
		kiri.add_child(nama)
		var bawah := HBoxContainer.new()
		bawah.add_theme_constant_override("separation", 6)
		kiri.add_child(bawah)
		var ikon := TextureRect.new()
		ikon.name = "IkonHasil"
		ikon.custom_minimum_size = Vector2(32, 32)
		ikon.texture = load(str(def.get("ikon_path", "")))
		ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bawah.add_child(ikon)
		var bahan := GridContainer.new()
		bahan.name = "Bahan"
		bahan.columns = 2
		bahan.add_theme_constant_override("h_separation", 4)
		bahan.add_theme_constant_override("v_separation", 2)
		bawah.add_child(bahan)
		var labels: Array = []
		var kos: Array = def.get("kos", [])
		for i in mini(4, kos.size()):
			var b: Dictionary = kos[i]
			var row := HBoxContainer.new()
			row.name = "Bahan%d" % (i + 1)
			row.add_theme_constant_override("separation", 2)
			bahan.add_child(row)
			var ik := TextureRect.new()
			ik.custom_minimum_size = Vector2(18, 18)
			ik.texture = load(str(b.get("ikon_path", "")))
			ik.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ik.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(ik)
			var lbl := Label.new()
			lbl.name = "BilBahan%d" % (i + 1)
			lbl.custom_minimum_size = Vector2(14, 0)
			lbl.add_theme_font_size_override("font_size", 8)
			lbl.text = "%d/0" % int(b.get("diperlukan", 0))
			row.add_child(lbl)
			labels.append({"id": str(b.get("id", "")), "perlu": int(b.get("diperlukan", 0)), "label": lbl})
		var kuantiti := VBoxContainer.new()
		kuantiti.custom_minimum_size = Vector2(54, 0)
		kuantiti.add_theme_constant_override("separation", 2)
		baris.add_child(kuantiti)
		var masa := Label.new()
		masa.name = "LabelMasa"
		masa.text = "%ds" % int(def.get("masa", 0.0))
		masa.add_theme_font_size_override("font_size", 9)
		masa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kuantiti.add_child(masa)
		var btn := Button.new()
		btn.name = "ButangCraftBaris"
		btn.custom_minimum_size = Vector2(44, 26)
		btn.add_theme_font_size_override("font_size", 8)
		btn.text = "RESEARCH"
		btn.pressed.connect(_mula_research_projek.bind(id))
		baris.add_child(btn)
		var baris_craft := HBoxContainer.new()
		baris_craft.name = "BarisCraft"
		baris_craft.visible = false
		baris_craft.add_theme_constant_override("separation", 2)
		baris.add_child(baris_craft)
		var unit := Label.new()
		unit.name = "LabelUnit"
		unit.custom_minimum_size = Vector2(22, 0)
		unit.add_theme_font_size_override("font_size", 7)
		unit.text = "0%"
		baris_craft.add_child(unit)
		var bar := ProgressBar.new()
		bar.name = "BarKemajuan"
		bar.custom_minimum_size = Vector2(44, 18)
		bar.show_percentage = false
		baris_craft.add_child(bar)
		var batal := Button.new()
		batal.name = "ButangCancel"
		batal.custom_minimum_size = Vector2(46, 24)
		batal.add_theme_font_size_override("font_size", 7)
		batal.text = "Cancel"
		batal.pressed.connect(_batal_research_projek.bind(id))
		baris_craft.add_child(batal)
		sar.add_child(kad)
		_kad_pekerja[id] = {"kad": kad, "btn": btn, "bar": bar, "unit": unit, "masa": masa, "cancel": batal, "craft": baris_craft, "bahan": labels}

func _cukup_bahan_projek(id: String) -> bool:
	for b in ResearchStorageRef.kos_bahan_projek(id):
		if _bilangan_bahan_sp(str(b.get("id", ""))) < int(b.get("diperlukan", 0)):
			return false
	return true

func _mula_research_projek(id: String) -> void:
	if _mp_klien:
		if NetworkManager.aktif and not NetworkManager.mod_server:
			NetworkManager.send({"type": "research_storage_mula", "projek": id,
				"x": global_position.x, "y": global_position.y})
		return
	if not _sp_aktif or not ResearchStorageRef.id_projek_sah(id):
		return
	var kos: Array = ResearchStorageRef.kos_bahan_projek(id)
	if not ResearchStorageRef.boleh_mula_projek(_research_sp, id, has_power, _cukup_bahan_projek(id)):
		_kemas_kini_ui_sp()
		return
	if REPAIR.rosak(self):
		return
	if not BahanBinaan.tolak_bahan(self, kos):
		_kemas_kini_ui_sp()
		return
	ResearchStorageRef.mula_projek(_research_sp, id)
	_kemas_kini_ui_sp()

func _batal_research_projek(id: String) -> void:
	if not _sp_aktif or _mp_klien:
		return
	ResearchStorageRef.batal_projek(_research_sp, id)
	_kemas_kini_ui_sp()

func _kemas_kini_kad_pekerja() -> void:
	for id in _kad_pekerja.keys():
		var ui: Dictionary = _kad_pekerja[id]
		for b in ui.get("bahan", []):
			var lbl: Label = b["label"]
			var perlu: int = int(b["perlu"])
			var ada: int = _bilangan_bahan_sp(str(b["id"]))
			lbl.text = "%d/%d" % [perlu, ada]
			lbl.add_theme_color_override("font_color", WARNA_KURANG if ada < perlu else WARNA_MAKLUMAT)
		var aktif: bool = ResearchStorageRef.sedang_aktif_projek(_research_sp, id)
		var selesai: bool = ResearchStorageRef.sudah_unlock_projek(_research_sp, id)
		var progres: float = ResearchStorageRef.progres_projek(_research_sp, id)
		var masa_maks: float = ResearchStorageRef.masa_projek(id)
		var masa: Label = ui["masa"]
		if selesai:
			masa.text = "DONE"
		elif aktif:
			var sub: Dictionary = ResearchStorageRef._sub(_research_sp, id)
			masa.text = "%ds" % ceili(maxf(0.0, masa_maks - float(sub.get("masa", 0.0))))
		else:
			masa.text = "%ds" % int(masa_maks)
		(ui["bar"] as ProgressBar).value = progres * 100.0
		(ui["unit"] as Label).text = "%d%%" % roundi(progres * 100.0)
		(ui["craft"] as Control).visible = aktif or selesai
		(ui["cancel"] as Button).visible = aktif and _sp_aktif
		var btn: Button = ui["btn"]
		btn.visible = not aktif and not selesai
		btn.text = "RESEARCH"
		btn.disabled = (not has_power) or ResearchStorageRef.ada_aktif(_research_sp) or (not _cukup_bahan_projek(id)) or REPAIR.rosak(self)

## Dipanggil oleh MultiplayerWorld setiap kali server siar research_state /
## snapshot membawa state penyelidikan.
func pakai_keadaan_research(data: Dictionary) -> void:
	_research_state = data.duplicate(true)
	if _mp_klien:
		_research_kemas_ui()

## Mesej ralat daripada server (bahan tak cukup, dikunci, sedang menyelidik).
func research_ralat(mesej: String) -> void:
	if is_instance_valid(_research_error_label):
		_research_error_label.text = mesej
	if is_instance_valid(menu_ui) and not menu_ui.visible:
		Sfx.mainkan("menu_tutup", -7.0)

func _exit_tree() -> void:
	PowerGridRef.nyahdaftar_perabot(self)


# ==========================================================
# SINGLE PLAYER: RESEARCH STORAGE ACCESS (Fasa 1)
# ==========================================================
# Panel ikut gaya Kitchen (satu kad Storage Access, butang RESEARCH, bar
# progres). Bahan diambil automatik dari beg/Storage zon bina yang sama
# melalui BahanBinaan. MP tidak menggunakan UI atau logik ini.

func _sedia_ui_research_sp() -> void:
	if _btn_research and not _btn_research.pressed.is_connected(_mula_research_sp):
		_btn_research.pressed.connect(_mula_research_sp)
	if _btn_cancel and not _btn_cancel.pressed.is_connected(_batal_research_sp):
		_btn_cancel.pressed.connect(_batal_research_sp)
	if _btn_research:
		_btn_research.text = "RESEARCH"
	var pager := menu_ui.get_node_or_null("VBoxContainer/HalamanResipi") if menu_ui != null else null
	if pager != null:
		for nama in ["ButangSebelum", "ButangSeterusnya"]:
			var b := pager.get_node_or_null(nama) as Button
			if b != null:
				b.disabled = true
	_bina_kad_pekerja()
	_kemas_kini_ui_sp()

func _sembunyi_ui_research_sp() -> void:
	if menu_ui == null:
		return
	for laluan in ["VBoxContainer/SenaraiResipi", "VBoxContainer/HalamanResipi",
			"VBoxContainer/BekasKotakOutput", "VBoxContainer/JarakOutput",
			"VBoxContainer/Header/LabelStatus"]:
		var nod := menu_ui.get_node_or_null(laluan) as Control
		if nod != null:
			nod.visible = false

func _sedia_ui_research_mp() -> void:
	if _btn_research and not _btn_research.pressed.is_connected(_mula_research_sp):
		_btn_research.pressed.connect(_mula_research_sp)
	if _btn_research:
		_btn_research.text = "RESEARCH"
	var pager := menu_ui.get_node_or_null("VBoxContainer/HalamanResipi") if menu_ui != null else null
	if pager != null:
		for nama in ["ButangSebelum", "ButangSeterusnya"]:
			var b := pager.get_node_or_null(nama) as Button
			if b != null:
				b.disabled = true
	_bina_kad_pekerja()
	_kemas_kini_ui_sp()

func _bilangan_bahan_sp(id_item: String) -> int:
	if _mp_klien:
		var inv = get_node_or_null("/root/InventoryManager")
		var dari_beg: int = int(inv.bilangan_item(id_item)) if inv != null else 0
		return dari_beg + int(_stok_mp.get(id_item, 0))
	return BahanBinaan.bilangan_tersedia(self, id_item)

func _cukup_bahan_sp() -> bool:
	for b in ResearchStorageRef.kos_bahan():
		if _bilangan_bahan_sp(str(b.get("id", ""))) < int(b.get("diperlukan", 0)):
			return false
	return true

func _status_sp() -> String:
	if not has_power:
		return "NO GRID POWER"
	if ResearchStorageRef.sudah_unlock(_research_sp):
		return "COMPLETED"
	if ResearchStorageRef.sedang_aktif(_research_sp):
		return "RESEARCHING"
	if not _cukup_bahan_sp():
		return "NEED MATERIALS"
	return "READY"

func _kemas_kini_ui_sp() -> void:
	if not (_sp_aktif or _mp_klien) or _research_sp.is_empty():
		return
	ResearchStorageRef.tambah_unlock_daripada_state(_research_sp)
	var status := _status_sp()
	if label_status != null:
		label_status.text = status
		var warna := Color(0.5, 0.95, 0.62, 1.0)
		match status:
			"NO GRID POWER":
				warna = Color(1.0, 0.69, 0.35, 1.0)
			"NEED MATERIALS":
				warna = Color(1.0, 0.44, 0.44, 1.0)
			"RESEARCHING":
				warna = Color(0.72, 0.86, 0.95, 1.0)
		label_status.add_theme_color_override("font_color", warna)
	var kos: Array = ResearchStorageRef.kos_bahan()
	for i in mini(2, kos.size()):
		var b: Dictionary = kos[i]
		var lbl := _kad_research.get_node_or_null("Baris/Kiri/Bawah/Bahan/Bahan%d/BilBahan%d" % [i + 1, i + 1]) as Label if _kad_research != null else null
		if lbl == null:
			continue
		var perlu: int = int(b.get("diperlukan", 0))
		var ada: int = _bilangan_bahan_sp(str(b.get("id", "")))
		lbl.text = "%d/%d" % [perlu, ada]
		lbl.add_theme_color_override("font_color", WARNA_KURANG if ada < perlu else WARNA_MAKLUMAT)
	var aktif: bool = ResearchStorageRef.sedang_aktif(_research_sp)
	var selesai: bool = ResearchStorageRef.sudah_unlock(_research_sp)
	var progres: float = ResearchStorageRef.progres(_research_sp)
	if _label_masa != null:
		if selesai:
			_label_masa.text = "DONE"
		elif aktif:
			_label_masa.text = "%ds" % ceili(maxf(0.0, ResearchStorageRef.MASA - float(_research_sp.get("masa", 0.0))))
		else:
			_label_masa.text = "%ds" % int(ResearchStorageRef.MASA)
	if _bar_progres != null:
		_bar_progres.value = progres * 100.0
	if _label_unit != null:
		_label_unit.text = "%d%%" % roundi(progres * 100.0)
	if _baris_craft != null:
		_baris_craft.visible = aktif or selesai
	if _btn_cancel != null:
		_btn_cancel.visible = aktif and _sp_aktif
	if _btn_research != null:
		_btn_research.visible = not aktif and not selesai
		_btn_research.text = "RESEARCH"
		_btn_research.disabled = (not has_power) or (not _cukup_bahan_sp()) or REPAIR.rosak(self) or ResearchStorageRef.ada_aktif(_research_sp)
	_kemas_kini_kad_pekerja()

func _proses_research_sp(delta: float) -> void:
	if ResearchStorageRef.sedang_aktif(_research_sp):
		var siap := ResearchStorageRef.kemajukan(_research_sp, delta, has_power)
		if siap:
			_kemas_kini_ui_sp()
	for def in ResearchStorageRef.semua_projek():
		var pid := str(def.get("id", ""))
		if ResearchStorageRef.sedang_aktif_projek(_research_sp, pid):
			if ResearchStorageRef.kemajukan_projek(_research_sp, pid, delta, has_power):
				_kemas_kini_ui_sp()
	_ui_tick_sp += delta
	if _ui_tick_sp >= 0.05:
		_ui_tick_sp = 0.0
		if menu_ui != null and menu_ui.visible:
			_kemas_kini_ui_sp()

func _mula_research_sp() -> void:
	if _mp_klien:
		if NetworkManager.aktif and not NetworkManager.mod_server:
			NetworkManager.send({"type": "research_storage_mula",
				"x": global_position.x, "y": global_position.y})
		return
	if not _sp_aktif:
		return
	if not ResearchStorageRef.boleh_mula(_research_sp, has_power, _cukup_bahan_sp()):
		_kemas_kini_ui_sp()
		return
	if REPAIR.rosak(self):
		return
	if not BahanBinaan.tolak_bahan(self, ResearchStorageRef.kos_bahan()):
		_kemas_kini_ui_sp()
		return
	ResearchStorageRef.mula(_research_sp)
	_kemas_kini_ui_sp()

func _batal_research_sp() -> void:
	if not _sp_aktif or _mp_klien:
		return
	ResearchStorageRef.batal(_research_sp)
	_kemas_kini_ui_sp()

func get_data_simpanan_tambahan() -> Dictionary:
	return ResearchStorageRef.data_simpan(_research_sp)

func pakai_data_simpanan_tambahan(data: Dictionary) -> void:
	_research_sp = ResearchStorageRef.pakai_data_simpan(data)
	_kemas_kini_ui_sp()


## Fasa 2A: state Storage Access daripada server (per grid PowerGrid).
## Klien hanya papar; tidak menutup menu yang sedang dibuka.
func pakai_keadaan_research_storage(senarai: Array) -> void:
	if not _mp_klien:
		return
	var kunci := ResearchStorageRef.kunci_grid(self)
	var jumpa: Dictionary = {}
	var unlock_ids: Dictionary = {}
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if bool(e.get("unlock", false)):
			unlock_ids[ResearchStorageRef.ID_UNLOCK] = true
		var ru = e.get("research_unlock", [])
		if typeof(ru) == TYPE_ARRAY:
			for uid in ru:
				unlock_ids[str(uid)] = true
		if str(e.get("kunci", "")) == kunci:
			jumpa = e
	var st: Dictionary = ResearchStorageRef.state_baru() if jumpa.is_empty() else ResearchStorageRef.pakai_data_simpan(jumpa)
	var u: Array = st.get("unlock", [])
	for uid in unlock_ids.keys():
		if not u.has(uid):
			u.append(uid)
	st["unlock"] = u
	_research_sp = ResearchStorageRef.bersih_state(st)
	if jumpa.is_empty():
		_stok_mp = {}
	else:
		var stok = jumpa.get("stok", {})
		_stok_mp = stok if typeof(stok) == TYPE_DICTIONARY else {}
	_kemas_kini_ui_sp()

func research_storage_ralat(mesej: String) -> void:
	if label_status != null and mesej != "":
		label_status.text = mesej
		label_status.add_theme_color_override("font_color", WARNA_KURANG)
