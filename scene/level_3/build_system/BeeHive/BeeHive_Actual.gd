extends StaticBody2D

## Bee Hive: perabot 2x2 (32x32 px) atas grid bina, perlu kuasa grid.
## Dibuka melalui research Bee Hive di Research Table.

const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")
const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
const ResearchStorageRef := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")

## Data koloni dan tugasan untuk panel pekerja.
const KOLONI: Array[Dictionary] = [
	{"id": "amber", "nama": "Amber", "kapasiti": 6, "kunci": "bee_worker_amber", "ikon_path": "res://scene/Item/0019AmberBeeHead/Image_amber_bee_head.png"},
	{"id": "nila", "nama": "Nila", "kapasiti": 8, "kunci": "bee_worker_nila", "ikon_path": "res://scene/Item/0023NilaBeeHead/Image_nila_bee_head.png"},
	{"id": "magma", "nama": "Magma", "kapasiti": 5, "kunci": "bee_worker_magma", "ikon_path": "res://scene/Item/0027MagmaBeeHead/Image_magma_bee_head.png"},
]
const STATUS_PEKERJA: String = "Idle"
## Senarai tugasan pekerja; butang tugasan pusing ikut urutan ini.
const TUGAS_PEKERJA: Array[String] = ["Idle", "Gather Pollen", "Gather Beeswax", "Guard"]
const WARNA_AKTIF := Color(0.5, 0.95, 0.62, 1.0)
const WARNA_TERKUNCI := Color(1.0, 0.44, 0.44, 1.0)
const WARNA_MAKLUMAT := Color(0.72, 0.86, 0.95, 1.0)

@onready var sprite = get_node_or_null("Sprite2D")
@onready var area_penderia = get_node_or_null("Area2D")
@onready var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
@onready var label_status = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/LabelStatus")
@onready var butang_tutup = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
@onready var butang_demolish = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")
@onready var senarai_koloni_box = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/ScrollContainer/SenaraiKoloni")
@onready var label_jumlah = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/LabelJumlah")

@export var power_required: float = 30.0
var has_power: bool = false
var inverter_pembekal: Node2D = null
var player_dekat: bool = false
var _tugasan: Dictionary = {} # "koloni:indeks" -> nama tugasan
var _baris_tugasan: Dictionary = {} # "koloni:indeks" -> {label, button}

func _ready() -> void:
	add_to_group("Furniture")
	add_to_group("BeeHive")
	JADUAL.sedia_actual(self)
	if area_penderia:
		area_penderia.input_pickable = true
		area_penderia.body_entered.connect(_on_body_entered)
		area_penderia.body_exited.connect(_on_body_exited)
	if menu_ui:
		menu_ui.hide()
		TemaPerabot.pasang(menu_ui)
	if butang_tutup: butang_tutup.pressed.connect(_on_butang_tutup_pressed)
	if butang_demolish: butang_demolish.pressed.connect(_on_butang_demolish_pressed)
	_kemas_kini_warna_visual()
	_kemas_kini_label_status()
	_segarkan_senarai_pekerja()
	PowerGridRef.daftar_perabot(self)

func _exit_tree() -> void:
	PowerGridRef.nyahdaftar_perabot(self)

## Resipi bina: 2 Steel + 2 Raw Silica + 1 Amber Bee Head + 1 Amber Bee Body.
static func kos_bina_data() -> Array:
	return [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "res://scene/Item/0009Steel/Image_steel.png", "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "jumlah": 2},
		{"id": "item_0003", "nama": "Raw Silica", "ikon_path": "res://scene/Item/0003RawSilica/Image_495.png", "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "jumlah": 2},
		{"id": "item_0019", "nama": "Amber Bee Head", "ikon_path": "res://scene/Item/0019AmberBeeHead/Image_amber_bee_head.png", "scene_path": "res://scene/Item/0019AmberBeeHead/0019AmberBeeHead.tscn", "jumlah": 1},
		{"id": "item_0020", "nama": "Amber Bee Body", "ikon_path": "res://scene/Item/0020AmberBeeBody/Image_amber_bee_body.png", "scene_path": "res://scene/Item/0020AmberBeeBody/0020AmberBeeBody.tscn", "jumlah": 1},
	]

func kos_bina() -> Array:
	var hasil: Array = []
	for d in kos_bina_data():
		hasil.append({
			"id": str(d["id"]),
			"nama": str(d["nama"]),
			"ikon": load(str(d["ikon_path"])),
			"scene_path": str(d["scene_path"]),
			"diperlukan": int(d["jumlah"]),
		})
	return hasil

func set_power_status(status_elektrik: bool, pembekal: Node2D = null) -> void:
	var pembekal_baru: Node2D = inverter_pembekal
	if status_elektrik:
		pembekal_baru = pembekal
	elif inverter_pembekal == pembekal or pembekal == null:
		pembekal_baru = null
	if has_power == status_elektrik and inverter_pembekal == pembekal_baru:
		return
	has_power = status_elektrik
	inverter_pembekal = pembekal_baru
	_kemas_kini_warna_visual()
	_kemas_kini_label_status()

func _kemas_kini_warna_visual() -> void:
	if sprite == null:
		return
	if player_dekat and KetukanDunia.pemain_berjalan_kaki(self):
		sprite.modulate = Color(0.3, 1.0, 0.3, 1.0)
	elif has_power:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		sprite.modulate = Color(0.45, 0.45, 0.45, 1.0)

func _kemas_kini_label_status() -> void:
	if label_status != null:
		label_status.text = "Power: ONLINE" if has_power else "Power: OFFLINE"

func _pemain_tempatan(body: Node2D) -> bool:
	if not (body is CharacterBody2D):
		return false
	if body.has_meta("dari_server") and bool(body.get_meta("dari_server", false)):
		return false
	if body.has_meta("id_jauh"):
		return false
	if body.get_meta("local", false):
		return true
	for p in get_tree().get_nodes_in_group("Player"):
		if p == body:
			return true
	return false

func _on_body_entered(body: Node2D) -> void:
	if _pemain_tempatan(body):
		player_dekat = true
		_kemas_kini_warna_visual()

func _on_body_exited(body: Node2D) -> void:
	if _pemain_tempatan(body):
		player_dekat = false
		_kemas_kini_warna_visual()
		if menu_ui: menu_ui.hide()

func _input(event: InputEvent) -> void:
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
		return
	if not KetukanDunia.pemain_berjalan_kaki(self):
		return
	if not player_dekat or area_penderia == null:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	if KunciMenuSentuh.dalam_menu(get_node_or_null("CanvasLayer/MenuUI"), pos):
		return
	if not _klik_dalam_kawasan(pos):
		return
	var sentuhan := InputEventScreenTouch.new()
	sentuhan.index = 0
	sentuhan.position = pos
	sentuhan.pressed = true
	_on_area_input_event(get_viewport(), sentuhan, 0)
	get_viewport().set_input_as_handled()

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

func _on_area_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	var ada_sentuhan = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	if ada_sentuhan and player_dekat and KetukanDunia.pemain_berjalan_kaki(self):
		if not KetukanDunia.mula_tindakan():
			return
		if menu_ui:
			if menu_ui.visible:
				_tutup_panel()
			else:
				_buka_panel()
		get_viewport().set_input_as_handled()

## Unlock worker ikut koloni (state research sedia ada, sesi SP/MP).
static func koloni_unlock(kunci: String) -> bool:
	return ResearchStorageRef.ada_unlock_sesi(kunci)

static func senarai_koloni() -> Array:
	return KOLONI.duplicate(true)

static func kapasiti_koloni(koloni_id: String) -> int:
	for k in KOLONI:
		if str(k["id"]) == koloni_id:
			return int(k["kapasiti"])
	return 0

static func koloni_sah(koloni_id: String) -> bool:
	for k in KOLONI:
		if str(k["id"]) == koloni_id:
			return true
	return false

static func kunci_koloni(koloni_id: String) -> String:
	for k in KOLONI:
		if str(k["id"]) == koloni_id:
			return str(k["kunci"])
	return ""

static func senarai_tugasan() -> Array:
	return TUGAS_PEKERJA.duplicate()

static func tugas_lalai() -> String:
	return TUGAS_PEKERJA[0]

static func tugas_sah(tugas: String) -> bool:
	return TUGAS_PEKERJA.has(tugas)

static func tugas_seterusnya(tugas: String) -> String:
	var i := TUGAS_PEKERJA.find(tugas)
	if i < 0:
		i = 0
	return TUGAS_PEKERJA[(i + 1) % TUGAS_PEKERJA.size()]

static func kunci_tugasan(koloni_id: String, indeks: int) -> String:
	return "%s:%d" % [koloni_id, indeks]

## Nama pekerja bagi satu koloni (data tetap, semua status Idle).
static func pekerja_koloni(koloni_id: String) -> Array:
	var hasil: Array = []
	for k in KOLONI:
		if str(k["id"]) == koloni_id:
			if not koloni_unlock(str(k["kunci"])):
				return hasil
			for i in int(k["kapasiti"]):
				hasil.append({"nama": "%s Worker %d" % [str(k["nama"]), i + 1],
					"koloni": str(k["nama"]), "status": STATUS_PEKERJA})
			break
	return hasil
func tugasan_pekerja(koloni_id: String, indeks: int) -> String:
	return str(_tugasan.get(kunci_tugasan(koloni_id, indeks), TUGAS_PEKERJA[0]))

func set_tugasan_pekerja(koloni_id: String, indeks: int, tugas: String) -> bool:
	if not koloni_sah(koloni_id) or not tugas_sah(tugas):
		return false
	if indeks < 0 or indeks >= kapasiti_koloni(koloni_id):
		return false
	_tugasan[kunci_tugasan(koloni_id, indeks)] = tugas
	_kemas_kini_tugasan_pekerja(koloni_id, indeks)
	return true

func _kemas_kini_tugasan_pekerja(koloni_id: String, indeks: int) -> void:
	var kunci := kunci_tugasan(koloni_id, indeks)
	var teks := tugasan_pekerja(koloni_id, indeks)
	if not _baris_tugasan.has(kunci):
		return
	var baris: Dictionary = _baris_tugasan[kunci]
	var lbl = baris.get("label")
	if is_instance_valid(lbl) and lbl is Label:
		(lbl as Label).text = teks
	var btn = baris.get("button")
	if is_instance_valid(btn) and btn is Button:
		(btn as Button).tooltip_text = "Task: " + teks

func _tekan_tugas(koloni_id: String, indeks: int) -> void:
	if not koloni_sah(koloni_id) or indeks < 0 or indeks >= kapasiti_koloni(koloni_id):
		return
	var baru := tugas_seterusnya(tugasan_pekerja(koloni_id, indeks))
	# Multiplayer: hantar permintaan ke server; server sahkan dan siar ke semua klien.
	if NetworkManager.aktif and not NetworkManager.mod_server and bool(get_meta("server_spawned", false)):
		NetworkManager.send({"type": "bee_hive_tugas", "x": global_position.x, "y": global_position.y,
			"koloni": koloni_id, "indeks": indeks, "tugas": baru})
		return
	set_tugasan_pekerja(koloni_id, indeks, baru)

func get_data_simpanan_tambahan() -> Dictionary:
	return {"bee_hive_tugasan": _tugasan.duplicate(true)}

func pakai_data_simpanan_tambahan(data: Dictionary) -> void:
	_tugasan.clear()
	var mentah = data.get("bee_hive_tugasan", {})
	if typeof(mentah) == TYPE_DICTIONARY:
		for k in KOLONI:
			var kid := str(k["id"])
			for i in int(k["kapasiti"]):
				var kunci := kunci_tugasan(kid, i)
				var tugas := str(mentah.get(kunci, TUGAS_PEKERJA[0]))
				if tugas_sah(tugas):
					_tugasan[kunci] = tugas
	_segarkan_senarai_pekerja()

func _buka_panel() -> void:
	if menu_ui == null:
		return
	_segarkan_senarai_pekerja()
	menu_ui.show()
	KunciMenuSentuh.kunci(menu_ui)
	Sfx.mainkan("menu_cas", -7.0)

func _tutup_panel() -> void:
	if menu_ui != null:
		menu_ui.hide()
	Sfx.mainkan("menu_tutup", -7.0)

func _on_butang_tutup_pressed() -> void:
	_tutup_panel()

## Bina semula senarai koloni dan pekerja daripada unlock semasa (baca sahaja).
func _segarkan_senarai_pekerja() -> void:
	if senarai_koloni_box == null:
		return
	_baris_tugasan.clear()
	for anak in senarai_koloni_box.get_children():
		senarai_koloni_box.remove_child(anak)
		anak.queue_free()
	var jumlah_aktif := 0
	var jumlah_kapasiti := 0
	for k in KOLONI:
		var nama := str(k["nama"])
		var kol_id := str(k["id"])
		var kap := int(k["kapasiti"])
		var unlocked: bool = koloni_unlock(str(k["kunci"]))
		jumlah_kapasiti += kap
		var kad := PanelContainer.new()
		kad.name = "Koloni" + nama
		kad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kad.mouse_filter = Control.MOUSE_FILTER_PASS
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		kad.add_child(v)
		var baris := HBoxContainer.new()
		baris.add_theme_constant_override("separation", 6)
		v.add_child(baris)
		var ikon := TextureRect.new()
		ikon.name = "IkonKoloni"
		ikon.custom_minimum_size = Vector2(22, 22)
		ikon.texture = load(str(k["ikon_path"]))
		ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		baris.add_child(ikon)
		var nama_lbl := Label.new()
		nama_lbl.name = "NamaKoloni"
		nama_lbl.text = nama
		nama_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nama_lbl.add_theme_font_size_override("font_size", 10)
		baris.add_child(nama_lbl)
		var status_lbl := Label.new()
		status_lbl.name = "StatusKoloni"
		status_lbl.add_theme_font_size_override("font_size", 8)
		if unlocked:
			status_lbl.text = "Active: %d / %d" % [kap, kap]
			status_lbl.add_theme_color_override("font_color", WARNA_AKTIF)
			jumlah_aktif += kap
		else:
			status_lbl.text = "Locked"
			status_lbl.add_theme_color_override("font_color", WARNA_TERKUNCI)
		baris.add_child(status_lbl)
		var kap_lbl := Label.new()
		kap_lbl.name = "KapasitiKoloni"
		kap_lbl.text = "Capacity: %d" % kap
		kap_lbl.add_theme_font_size_override("font_size", 8)
		kap_lbl.add_theme_color_override("font_color", WARNA_MAKLUMAT)
		v.add_child(kap_lbl)
		var senarai := VBoxContainer.new()
		senarai.name = "SenaraiPekerja"
		senarai.add_theme_constant_override("separation", 1)
		v.add_child(senarai)
		if unlocked:
			for i in kap:
				var row := HBoxContainer.new()
				row.name = "Pekerja%d" % (i + 1)
				row.add_theme_constant_override("separation", 4)
				senarai.add_child(row)
				var p_nama := Label.new()
				p_nama.name = "NamaPekerja"
				p_nama.text = "%s Worker %d" % [nama, i + 1]
				p_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				p_nama.add_theme_font_size_override("font_size", 8)
				row.add_child(p_nama)
				var p_kol := Label.new()
				p_kol.name = "KoloniPekerja"
				p_kol.text = nama
				p_kol.custom_minimum_size = Vector2(42, 0)
				p_kol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				p_kol.add_theme_font_size_override("font_size", 8)
				row.add_child(p_kol)
				var p_status := Label.new()
				p_status.name = "StatusPekerja"
				p_status.text = tugasan_pekerja(kol_id, i)
				p_status.custom_minimum_size = Vector2(60, 0)
				p_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				p_status.add_theme_font_size_override("font_size", 8)
				row.add_child(p_status)
				var p_tugas := Button.new()
				p_tugas.name = "ButangTugas"
				p_tugas.text = ">"
				p_tugas.custom_minimum_size = Vector2(18, 16)
				p_tugas.focus_mode = Control.FOCUS_NONE
				p_tugas.add_theme_font_size_override("font_size", 8)
				p_tugas.tooltip_text = "Task: " + tugasan_pekerja(kol_id, i)
				p_tugas.pressed.connect(_tekan_tugas.bind(kol_id, i))
				row.add_child(p_tugas)
				_baris_tugasan[kunci_tugasan(kol_id, i)] = {"label": p_status, "button": p_tugas}
		senarai_koloni_box.add_child(kad)
	if label_jumlah != null:
		label_jumlah.text = "Active workers: %d / %d" % [jumlah_aktif, jumlah_kapasiti]

func _on_butang_demolish_pressed() -> void:
	DialogSahkan.tanya(self, "DEMOLISH", "Demolish Bee Hive?", "Demolish", _roboh_sekarang)

func _roboh_sekarang() -> void:
	# Multiplayer: hantar permintaan ke server; server pulangkan bahan kepada pemilik bina.
	if NetworkManager.aktif and not NetworkManager.mod_server and bool(get_meta("server_spawned", false)):
		NetworkManager.send({"type": "bee_hive_demolish", "x": global_position.x, "y": global_position.y})
		player_dekat = false
		return
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
	player_dekat = false
	PowerGridRef.nyahdaftar_perabot(self)
	Sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()
