extends StaticBody2D

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PANEL_REPAIR := preload("res://scene/level_3/build_system/PanelRepair.gd")

@onready var sprite = get_node_or_null("Sprite2D")
@onready var area_penderia = get_node_or_null("Area2D")

var bacaan_kuasa: Label = null

@export_category("Sistem Had Kuasa Inverter")
@export var radius_inverter_to_solar: float = 300.0
@export var radius_inverter_to_furniture: float = 250.0
@export var ketinggian_teks: float = -60.0
@export var font_size: int = 16
@export var font_offset_x: float = -150.0
@export var font_box_width: float = 300.0
@export var line_spacing: int = -6

@export_category("Sistem Warna Font")
@export var warna_selamat: Color = Color(0.3, 1.0, 0.3)
@export var warna_overload: Color = Color(1.0, 0.3, 0.3)
@export var warna_kosong: Color = Color(1.0, 1.0, 1.0)

@export_category("Data Semasa")
@export var total_power_supply: float = 0.0
@export var total_power_requirement: float = 0.0
@export var baki_tenaga: float = 0.0

var player_dekat: bool = false
var masa_ketikan_terakhir: float = 0.0
const SELA_MASA_MINIMUM: float = 0.2

## Panel baiki di atas butang menu (kelihatan hanya bila inverter rosak).
var _panel_repair = null

## Kad kuasa dalam menu: angka guna/bekalan/baki, kiraan panel solar yang
## tersambung, dan senarai perabot yang menerima kuasa dari inverter ini.
var _kad_kuasa: VBoxContainer = null
var _label_ringkasan: Label = null
var _senarai_perabot: VBoxContainer = null
var _baris_perabot: Array[Dictionary] = []
var _tandatangan_perabot: String = "<belum>"

## Butang papar/sembunyi sambungan: panel solar milik inverter ini dan
## lantai grid pada rangkaian yang sama menyala biru.
var _butang_sambungan: Button = null
var _sambungan_ditunjuk: bool = false

var masa_semakan_terakhir: float = 0.0
const SELA_MASA_SEMAKAN: float = 0.15

# Bendera serasi lama; sumber kebenaran kini PowerGrid.
var _grid_kotor: bool = true

static func tanda_grid_kotor(tree: SceneTree) -> void:
	if tree:
		PowerGridRef.tanda_kotor_semua("tanda_grid_kotor")

func tanda_kotor() -> void:
	_grid_kotor = true
	PowerGridRef.tanda_kotor_inverter(self, "tanda_kotor")

func _ready():
	add_to_group("PowerInverter")
	_pastikan_debug_overlay()
	bacaan_kuasa = Label.new()
	add_child(bacaan_kuasa)
	bacaan_kuasa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bacaan_kuasa.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bacaan_kuasa.add_theme_font_size_override("font_size", font_size)
	bacaan_kuasa.add_theme_constant_override("line_spacing", line_spacing)
	bacaan_kuasa.position = Vector2(font_offset_x, ketinggian_teks)
	bacaan_kuasa.size = Vector2(font_box_width, 50)

	if area_penderia:
		area_penderia.input_pickable = true
		area_penderia.body_entered.connect(_on_body_entered)
		area_penderia.body_exited.connect(_on_body_exited)
		# Laluan input_event Area2D tidak disambung: _input sahaja (satu laluan).

	var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
	var bt_tutup = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
	var bt_demo = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")

	if menu_ui:
		menu_ui.hide()
		TemaPerabot.pasang(menu_ui)
	if bt_tutup: bt_tutup.pressed.connect(_on_butang_tutup_pressed)
	if bt_demo: bt_demo.pressed.connect(_on_butang_demolish_pressed)
	_bina_panel_repair()
	_bina_kad_kuasa()

	_grid_kotor = true
	_kemas_kini_paparan_skrin()
	PowerGridRef.daftar_inverter(self)

func _physics_process(_delta: float) -> void:
	if not PowerGridRef.perlu_kira() and not _grid_kotor:
		return
	var masa_sekarang = Time.get_ticks_msec() / 1000.0
	if masa_sekarang - masa_semakan_terakhir < SELA_MASA_SEMAKAN:
		return
	masa_semakan_terakhir = masa_sekarang
	_grid_kotor = false
	PowerGridRef.proses(get_tree())

func kira_grid_kuasa_lokal() -> void:
	# Kekalkan API sedia ada. Kiraan sebenar dipusatkan di PowerGrid.
	PowerGridRef.tanda_kotor_semua("kira_grid_kuasa_lokal")
	PowerGridRef.proses(get_tree(), true)

static func kira_semua_grid(tree: SceneTree) -> void:
	PowerGridRef.tanda_kotor_semua("kira_semua_grid")
	PowerGridRef.proses(tree, true)

func _set_kuasa_kosong() -> void:
	if total_power_supply != 0.0 or total_power_requirement != 0.0:
		total_power_supply = 0.0
		total_power_requirement = 0.0
		baki_tenaga = 0.0
		_kemas_kini_paparan_skrin()

func _kemas_kini_paparan_skrin() -> void:
	if not is_instance_valid(bacaan_kuasa): return
	bacaan_kuasa.text = "Used: " + str(total_power_requirement) + "W / " + str(total_power_supply) + "W\nBal: " + str(baki_tenaga) + "W"
	if baki_tenaga < 0: bacaan_kuasa.modulate = warna_overload
	elif baki_tenaga == 0 and total_power_supply == 0: bacaan_kuasa.modulate = warna_kosong
	else: bacaan_kuasa.modulate = warna_selamat
	_kemas_kini_kad_kuasa()

# =========================
# Kad kuasa dalam menu inverter
# =========================
# Baris pertama: kuasa digunakan, kuasa tersedia, baki yang tidak digunakan,
# dan bilangan panel solar yang tersambung. Di bawahnya: setiap perabot yang
# menerima kuasa dari inverter ini, dengan ikon sprite perabot itu.
func _bina_kad_kuasa() -> void:
	if _kad_kuasa != null and is_instance_valid(_kad_kuasa):
		return
	var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
	if menu_ui == null:
		return
	var vbox := menu_ui.get_node_or_null("VBoxContainer")
	if vbox == null:
		return

	_kad_kuasa = VBoxContainer.new()
	_kad_kuasa.name = "KadKuasa"
	_kad_kuasa.add_theme_constant_override("separation", 1)
	vbox.add_child(_kad_kuasa)
	vbox.move_child(_kad_kuasa, 1)

	_label_ringkasan = Label.new()
	_label_ringkasan.name = "RingkasanKuasa"
	_label_ringkasan.add_theme_font_size_override("font_size", 8)
	_kad_kuasa.add_child(_label_ringkasan)

	# Butang toggle: tekan = tunjuk sambungan (biru), tekan lagi = sembunyi.
	_butang_sambungan = Button.new()
	_butang_sambungan.name = "ButangSambungan"
	_butang_sambungan.text = "Show connections"
	_butang_sambungan.toggle_mode = true
	_butang_sambungan.add_theme_font_size_override("font_size", 8)
	_butang_sambungan.pressed.connect(_on_butang_sambungan_pressed)
	_kad_kuasa.add_child(_butang_sambungan)

	_senarai_perabot = VBoxContainer.new()
	_senarai_perabot.name = "SenaraiPerabot"
	_senarai_perabot.add_theme_constant_override("separation", 1)
	_kad_kuasa.add_child(_senarai_perabot)


func _kemas_kini_kad_kuasa() -> void:
	if not is_instance_valid(_label_ringkasan):
		return
	var guna := int(roundf(total_power_requirement))
	var ada := int(roundf(total_power_supply))
	var baki := int(roundf(baki_tenaga))
	var solar := _bilangan_solar_tersambung()
	_label_ringkasan.text = "Power used: %dW\nPower available: %dW\nPower balance: %dW\nSolar panels: %d" % [guna, ada, baki, solar]
	_label_ringkasan.add_theme_color_override("font_color", _warna_ringkasan())
	_kemas_kini_senarai_perabot()
	# Pemilikan solar boleh berubah semasa menu dibuka; segarkan sorotan.
	if _sambungan_ditunjuk:
		_kemas_kini_sorotan_solar()


# =========================
# Sorotan sambungan kuasa
# =========================
func _on_butang_sambungan_pressed() -> void:
	Sfx.mainkan("klik", -7.0)
	_sambungan_ditunjuk = _butang_sambungan.button_pressed
	_butang_sambungan.text = "Hide connections" if _sambungan_ditunjuk else "Show connections"
	_kemas_kini_sorotan_sambungan()


# Hidupkan/matikan sorotan biru pada panel solar dan lantai grid.
func _kemas_kini_sorotan_sambungan() -> void:
	_kemas_kini_sorotan_solar()
	var tree := get_tree()
	if tree == null:
		return
	var grid := PowerGridRef._get_build_grid(tree)
	if grid == null or not grid.has_method("set_sorotan_kuasa"):
		return
	var sel: Dictionary = {}
	if _sambungan_ditunjuk:
		sel = PowerGridRef.sel_rangkaian_nod(tree, self)
	grid.set_sorotan_kuasa(sel)


# Panel solar yang menyumbang kuasa kepada inverter ini menyala biru.
func _kemas_kini_sorotan_solar() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for solar in tree.get_nodes_in_group("SolarModule"):
		if not is_instance_valid(solar) or solar.is_queued_for_deletion() or not solar.has_method("set_sorotan_kuasa"):
			continue
		var milik: bool = "inverter_pembeli" in solar and solar.inverter_pembeli == self
		solar.set_sorotan_kuasa(_sambungan_ditunjuk and milik)


# Sorotan kekal hidup bila menu ditutup. Ia hanya dimatikan bila butang
# Hide connections ditekan, atau bila inverter dirobohkan.
func _tutup_sorotan_sambungan() -> void:
	if not _sambungan_ditunjuk:
		return
	_sambungan_ditunjuk = false
	if is_instance_valid(_butang_sambungan):
		_butang_sambungan.set_pressed_no_signal(false)
		_butang_sambungan.text = "Show connections"
	_kemas_kini_sorotan_sambungan()


# Butang mesti ikut keadaan sorotan sebenar bila menu dibuka semula, kerana
# sorotan masih hidup walaupun menu sudah ditutup.
func _selaraskan_butang_sambungan() -> void:
	if not is_instance_valid(_butang_sambungan):
		return
	_butang_sambungan.set_pressed_no_signal(_sambungan_ditunjuk)
	_butang_sambungan.text = "Hide connections" if _sambungan_ditunjuk else "Show connections"


func _warna_ringkasan() -> Color:
	if total_power_supply <= 0.0:
		return warna_kosong
	if baki_tenaga < 0.0:
		return warna_overload
	return warna_selamat


func _bilangan_solar_tersambung() -> int:
	var tree := get_tree()
	if tree == null:
		return 0
	var bilangan := 0
	for solar in tree.get_nodes_in_group("SolarModule"):
		if not is_instance_valid(solar) or solar.is_queued_for_deletion():
			continue
		if not solar.is_inside_tree():
			continue
		if not ("inverter_pembeli" in solar) or solar.inverter_pembeli != self:
			continue
		bilangan += 1
	return bilangan


# Perabot yang memang menerima kuasa dari inverter ini (PowerGrid memberi
# pembekal rangkaian pertama, jadi ia sama dengan senarai yang menyala).
func _perabot_tersambung() -> Array:
	var hasil: Array = []
	var tree := get_tree()
	if tree == null:
		return hasil
	for perabot in tree.get_nodes_in_group("Furniture"):
		if not is_instance_valid(perabot) or perabot.is_queued_for_deletion():
			continue
		if not ("power_required" in perabot):
			continue
		var pembekal = perabot.inverter_pembekal if "inverter_pembekal" in perabot else null
		if pembekal != self:
			continue
		hasil.append(perabot)
	hasil.sort_custom(func(a, b): return _nama_perabot(a) < _nama_perabot(b))
	return hasil


func _kemas_kini_senarai_perabot() -> void:
	if not is_instance_valid(_senarai_perabot):
		return
	var senarai := _perabot_tersambung()
	var cap := ""
	for p in senarai:
		cap += "%d|" % p.get_instance_id()
	if cap != _tandatangan_perabot:
		_tandatangan_perabot = cap
		for anak in _senarai_perabot.get_children():
			_senarai_perabot.remove_child(anak)
			anak.queue_free()
		_baris_perabot.clear()
		if senarai.is_empty():
			var kosong := Label.new()
			kosong.name = "TiadaPerabot"
			kosong.text = "No furniture connected"
			kosong.add_theme_font_size_override("font_size", 7)
			_senarai_perabot.add_child(kosong)
		else:
			for p in senarai:
				_baris_perabot.append(_bina_baris_perabot(p))

	# Watt dan status boleh berubah tanpa senarai berubah.
	for baris in _baris_perabot:
		var perabot: Node = baris["perabot"]
		if not is_instance_valid(perabot):
			continue
		var perlu := int(roundf(float(perabot.power_required)))
		var hidup: bool = "has_power" in perabot and bool(perabot.has_power)
		var label_watt: Label = baris["watt"]
		var label_status: Label = baris["status"]
		label_watt.text = "%dW" % perlu
		label_status.text = "ON" if hidup else "OFF"
		label_status.add_theme_color_override("font_color", warna_selamat if hidup else warna_kosong)


func _bina_baris_perabot(perabot: Node) -> Dictionary:
	var baris := HBoxContainer.new()
	baris.name = "Perabot_" + str(perabot.name)
	baris.add_theme_constant_override("separation", 3)

	var ikon := TextureRect.new()
	ikon.custom_minimum_size = Vector2(12, 12)
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon.texture = _ikon_perabot(perabot)
	baris.add_child(ikon)

	var label_nama := Label.new()
	label_nama.text = _nama_perabot(perabot)
	label_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nama.clip_text = true
	label_nama.add_theme_font_size_override("font_size", 7)
	baris.add_child(label_nama)

	var label_watt := Label.new()
	label_watt.add_theme_font_size_override("font_size", 7)
	baris.add_child(label_watt)

	var label_status := Label.new()
	label_status.custom_minimum_size = Vector2(20, 0)
	label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label_status.add_theme_font_size_override("font_size", 7)
	baris.add_child(label_status)

	_senarai_perabot.add_child(baris)
	return {"perabot": perabot, "watt": label_watt, "status": label_status}


# Ikon perabot: tekstur Sprite2D yang sama dengan rupa perabot di dunia.
func _ikon_perabot(perabot: Node) -> Texture2D:
	var sprite = perabot.get("sprite")
	if sprite is Sprite2D and (sprite as Sprite2D).texture != null:
		return (sprite as Sprite2D).texture
	var anak := perabot.get_node_or_null("Sprite2D")
	if anak is Sprite2D:
		return (anak as Sprite2D).texture
	return null


# Nama perabot: guna nama_bangunan bila ada, jika tidak nama fail scene
# ("ResearchTable_Actual.tscn" -> "Research Table").
func _nama_perabot(perabot: Node) -> String:
	if "nama_bangunan" in perabot:
		var nama := str(perabot.nama_bangunan).strip_edges()
		if not nama.is_empty():
			return nama
	var pangkal := str(perabot.scene_file_path).get_file().get_basename()
	pangkal = pangkal.trim_suffix("_Actual").trim_suffix("Actual")
	var teks := ""
	for i in pangkal.length():
		var huruf := pangkal[i]
		if i > 0 and huruf == huruf.to_upper() and huruf != huruf.to_lower():
			var sebelum := pangkal[i - 1]
			if sebelum == sebelum.to_lower() and sebelum != sebelum.to_upper():
				teks += " "
		teks += huruf
	teks = teks.strip_edges()
	return teks if not teks.is_empty() else "Furniture"


func _kemas_kini_status_perabot_tiada_kuasa() -> void:
	for perabot in get_tree().get_nodes_in_group("Furniture"):
		if is_instance_valid(perabot) and "inverter_pembekal" in perabot and perabot.inverter_pembekal == self and perabot.has_method("set_power_status"):
			perabot.set_power_status(false, self)

func _bebaskan_semua_solar_milik_saya() -> void:
	for solar in get_tree().get_nodes_in_group("SolarModule"):
		if is_instance_valid(solar) and solar.inverter_pembeli == self:
			solar.release_owner_inverter(self)

## Sorotan hijau hanya untuk pemain berjalan kaki, bukan semasa menaiki kapal.
func _kemas_kini_warna_visual() -> void:
	if sprite == null:
		return
	if player_dekat and KetukanDunia.pemain_berjalan_kaki(self):
		sprite.modulate = Color(0.3, 1.0, 0.3, 1.0)
	else:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _process(_delta: float) -> void:
	if player_dekat:
		_kemas_kini_warna_visual()


## Hanya pemain TEMPATAN boleh buka/tutup menu dan menetapkan player_dekat.
## Puppet pemain jauh (MultiplayerWorld set meta local=false dan id_jauh) dan
## bot ialah CharacterBody2D juga; mereka tidak boleh sentuh menu pemain ini.
func _pemain_tempatan(body: Node2D) -> bool:
	if not (body is CharacterBody2D):
		return false
	if body.has_meta("dari_server") and bool(body.get_meta("dari_server", false)):
		return false
	if body.has_meta("id_jauh"):
		return false
	if body.get_meta("local", false):
		return true
	# Single player tiada meta local: pemain tunggal dalam kumpulan Player.
	for p in get_tree().get_nodes_in_group("Player"):
		if p == body:
			return true
	return false

func _on_body_entered(body: Node2D):
	if _pemain_tempatan(body):
		player_dekat = true
		_kemas_kini_warna_visual()

func _on_body_exited(body: Node2D):
	if _pemain_tempatan(body):
		player_dekat = false
		_kemas_kini_warna_visual()
		var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
		if menu_ui: menu_ui.hide()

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
		var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
		if menu_ui:
			# Menu yang sedang terbuka akan ditutup: mainkan bunyi tutup generik.
			if menu_ui.visible:
				Sfx.mainkan("menu_tutup", -7.0)
			menu_ui.visible = !menu_ui.visible
			if menu_ui.visible:
				KunciMenuSentuh.kunci(menu_ui)
				Sfx.mainkan("menu_inverter", -7.0)
				_segarkan_repair()
				_selaraskan_butang_sambungan()
				_kemas_kini_kad_kuasa()
		get_viewport().set_input_as_handled()

func _on_butang_tutup_pressed():
	Sfx.mainkan("menu_tutup", -7.0)
	var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
	if menu_ui: menu_ui.hide()

# Panel baiki: bahan repair + butang Repair di atas butang tutup/demolish.
func _bina_panel_repair() -> void:
	var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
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

# Kos bina ikut PowerInverter_Preview.tscn: 2 Meteorite Ice + 3 Basic Iron Ore.
# Sumber tunggal: server multiplayer juga guna fungsi statik ini.
static func kos_bina_data() -> Array:
	return [
		{"id": "item_0002", "nama": "Meteorite Ice", "ikon_path": "res://scene/Item/0002MeteoriteIce/Image_393.png", "scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn", "jumlah": 2},
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png", "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "jumlah": 3},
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

func _on_butang_demolish_pressed() -> void:
	# Tanya pengesahan dahulu; bahan baru dipulangkan selepas pemain sahkan.
	DialogSahkan.tanya(self, "DEMOLISH", "Demolish Power Inverter?", "Demolish", _roboh_sekarang)

func _roboh_sekarang() -> void:
	# Multiplayer: hantar permintaan ke server; server yang sahkan dan siar perubahan.
	if NetworkManager.aktif and not NetworkManager.mod_server:
		NetworkManager.send({"type": "inverter_demolish", "x": global_position.x, "y": global_position.y})
		return
	# Pulangkan bahan bina (popup "+N <nama>") sebelum inverter dibuang.
	# Inverter yang rosak dirobohkan tanpa pulangan bahan langsung.
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
	_kemas_kini_status_perabot_tiada_kuasa()
	_tutup_sorotan_sambungan()
	_bebaskan_semua_solar_milik_saya()
	player_dekat = false
	if sprite: sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	PowerGridRef.nyahdaftar_inverter(self)
	# Bunyi roboh siap yang sama macam nyahbina tile: perabot runtuh berkecai.
	Sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()

func _exit_tree() -> void:
	# Lepaskan pemilikan dan pastikan grid/perabot tidak tersekat dengan rujukan lama.
	var tree = get_tree()
	if tree == null:
		return
	_tutup_sorotan_sambungan()
	for solar in tree.get_nodes_in_group("SolarModule"):
		if is_instance_valid(solar) and solar.inverter_pembeli == self:
			solar.release_owner_inverter(self)
	for perabot in tree.get_nodes_in_group("Furniture"):
		if not is_instance_valid(perabot) or perabot.is_queued_for_deletion():
			continue
		var pembekal = perabot.inverter_pembekal if "inverter_pembekal" in perabot else null
		if pembekal == self and perabot.has_method("set_power_status"):
			perabot.set_power_status(false, null)
	PowerGridRef.nyahdaftar_inverter(self)

func _pastikan_debug_overlay() -> void:
	var tree = get_tree()
	if tree == null:
		return
	if tree.root.find_child("PowerDebugOverlay", true, false) != null:
		return
	var skrip = load("res://scene/level_3/build_system/PowerInverter/PowerDebugOverlay.gd")
	if skrip == null:
		return
	var nod = CanvasLayer.new()
	nod.set_script(skrip)
	tree.root.call_deferred("add_child", nod)
