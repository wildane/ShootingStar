extends VBoxContainer

## Tiga bar status pemain di sebelah kanan PNG base state dalam panel Player
## Inventory: Health (HP sedia ada), Hunger dan Thirsty.
## Setiap bar: ikon PNG di kiri, label nama + nilai "100.0 / 100.0", dan bar isian.
## Tiada kotak/latar atau garis luar di sekeliling setiap status.

const IKON_HP: Texture2D = preload("res://assets/ui/ikon_hp.png")
const IKON_HUNGER: Texture2D = preload("res://assets/ui/ikon_hunger.png")
const IKON_THIRSTY: Texture2D = preload("res://assets/ui/ikon_thirsty.png")
const IKON_OXYGEN: Texture2D = preload("res://scene/ui/oxygen.svg")
const IKON_PULIH: Texture2D = preload("res://scene/ui/arrow_up.svg")
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const WARNA_PULIH: Color = Color(0.45, 1.0, 0.55, 1.0)

const WARNA_HEALTH: Color = Color("e0313a")
const WARNA_HUNGER: Color = Color("f2942a")
const WARNA_THIRSTY: Color = Color("3bb3e8")
const WARNA_OXYGEN: Color = Color(1.0, 1.0, 1.0, 1.0)
const WARNA_TREK: Color = Color(0.03, 0.075, 0.115, 0.9)
const WARNA_BINGKAI_BAR: Color = Color(0.36, 0.9, 1.0, 0.35)

var bar_health: ProgressBar = null
var bar_hunger: ProgressBar = null
var bar_thirsty: ProgressBar = null
var bar_oxygen: ProgressBar = null
var label_health: Label = null
var label_hunger: Label = null
var label_thirsty: Label = null
var label_oxygen: Label = null
var nilai_health: Label = null
var nilai_hunger: Label = null
var nilai_thirsty: Label = null
var nilai_oxygen: Label = null
var label_o2_supply: Label = null
var ikon_health: TextureRect = null
var ikon_hunger: TextureRect = null
var ikon_thirsty: TextureRect = null
var ikon_oxygen: TextureRect = null
var panah_hunger: TextureRect = null
var panah_thirsty: TextureRect = null
var label_weight: Label = null
var label_speed: Label = null
var nilai_weight: Label = null
var nilai_speed: Label = null
var label_overweight_weight: Label = null

const SAIZ_FON_WEIGHT_PEMAIN: int = 5
const SAIZ_FON_WEIGHT_MIN: int = 3

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 2)
	_bina_bar("health", "Health", IKON_HP, WARNA_HEALTH)
	_bina_bar("hunger", "Hunger", IKON_HUNGER, WARNA_HUNGER)
	_bina_bar("thirsty", "Thirsty", IKON_THIRSTY, WARNA_THIRSTY)
	_bina_bar("oxygen", "Oxygen", IKON_OXYGEN, WARNA_OXYGEN)
	_bina_stat_ringkas("weight", "Weight")
	_bina_stat_ringkas("speed", "Speed")
	_kemas_kini_nilai()

func _bina_bar(id: String, nama: String, ikon: Texture2D, warna: Color) -> void:
	var kotak := PanelContainer.new()
	kotak.name = "BarStatus_%s" % id.capitalize()
	kotak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kotak.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kotak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Tiada latar, kotak atau outline di sekeliling status; kandungan baris kekal.
	var gaya := StyleBoxEmpty.new()
	gaya.set_content_margin_all(0.0)
	kotak.add_theme_stylebox_override("panel", gaya)
	add_child(kotak)

	var baris := HBoxContainer.new()
	baris.name = "Baris_%s" % id.capitalize()
	baris.add_theme_constant_override("separation", 4)
	baris.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kotak.add_child(baris)

	var gambar := TextureRect.new()
	gambar.name = "Ikon_%s" % id.capitalize()
	gambar.texture = ikon
	gambar.custom_minimum_size = Vector2(18.0, 18.0)
	gambar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gambar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gambar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gambar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(gambar)

	var kanan := VBoxContainer.new()
	kanan.name = "Kanan_%s" % id.capitalize()
	kanan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kanan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kanan.add_theme_constant_override("separation", 2)
	kanan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(kanan)

	var atas := HBoxContainer.new()
	atas.name = "Teks_%s" % id.capitalize()
	atas.add_theme_constant_override("separation", 2)
	atas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kanan.add_child(atas)

	var label_nama := Label.new()
	label_nama.name = "Label_%s" % id.capitalize()
	label_nama.text = nama
	label_nama.add_theme_font_size_override("font_size", 7)
	label_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nama.clip_text = true
	label_nama.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atas.add_child(label_nama)

	if id != "health" and id != "oxygen":
		var panah := TextureRect.new()
		panah.name = "AnakPanah_%s" % id.capitalize()
		panah.texture = IKON_PULIH
		panah.custom_minimum_size = Vector2(7.0, 7.0)
		panah.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		panah.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		panah.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		panah.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		panah.modulate = WARNA_PULIH
		panah.visible = false
		panah.tooltip_text = "Recovering"
		panah.mouse_filter = Control.MOUSE_FILTER_IGNORE
		atas.add_child(panah)
		if id == "hunger":
			panah_hunger = panah
		else:
			panah_thirsty = panah

	if id == "oxygen":
		var penanda := Label.new()
		penanda.name = "Label_O2Supply"
		penanda.text = "O2 SUPPLY"
		penanda.add_theme_font_size_override("font_size", 5)
		penanda.add_theme_color_override("font_color", Color(0.55, 1.0, 0.9, 1.0))
		penanda.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		penanda.mouse_filter = Control.MOUSE_FILTER_IGNORE
		penanda.visible = false
		atas.add_child(penanda)
		label_o2_supply = penanda

	var label_nilai := Label.new()
	label_nilai.name = "Nilai_%s" % id.capitalize()
	label_nilai.text = "--"
	label_nilai.add_theme_font_size_override("font_size", 6)
	label_nilai.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label_nilai.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nilai.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atas.add_child(label_nilai)

	var bar := ProgressBar.new()
	bar.name = "Fill_%s" % id.capitalize()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, 6.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var trek := StyleBoxFlat.new()
	trek.bg_color = WARNA_TREK
	trek.border_color = WARNA_BINGKAI_BAR
	trek.set_border_width_all(1)
	trek.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", trek)
	var isi := StyleBoxFlat.new()
	isi.bg_color = warna
	isi.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", isi)
	kanan.add_child(bar)

	match id:
		"health":
			ikon_health = gambar
			label_health = label_nama
			nilai_health = label_nilai
			bar_health = bar
		"hunger":
			ikon_hunger = gambar
			label_hunger = label_nama
			nilai_hunger = label_nilai
			bar_hunger = bar
		"thirsty":
			ikon_thirsty = gambar
			label_thirsty = label_nama
			nilai_thirsty = label_nilai
			bar_thirsty = bar
		"oxygen":
			nilai_oxygen = label_nilai
			bar_oxygen = bar

## Baris teks ringkas tanpa kotak/bar untuk Weight dan Speed dalam ruang sedia ada.
func _bina_stat_ringkas(id: String, nama: String) -> void:
	var kotak := PanelContainer.new()
	kotak.name = "BarStatus_%s" % id.capitalize()
	kotak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kotak.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kotak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gaya := StyleBoxEmpty.new()
	gaya.set_content_margin_all(0.0)
	kotak.add_theme_stylebox_override("panel", gaya)
	add_child(kotak)

	var baris := HBoxContainer.new()
	baris.name = "Baris_%s" % id.capitalize()
	baris.add_theme_constant_override("separation", 4)
	baris.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kotak.add_child(baris)

	# Jarak kiri sama dengan lebar ikon bar status supaya teks sejajar.
	var ruang := Control.new()
	ruang.custom_minimum_size = Vector2(18.0, 0.0)
	ruang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(ruang)

	var label_nama := Label.new()
	label_nama.name = "Label_%s" % id.capitalize()
	label_nama.text = nama
	label_nama.add_theme_font_size_override("font_size", 7)
	label_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nama.clip_text = true
	label_nama.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(label_nama)

	var label_nilai := Label.new()
	label_nilai.name = "Nilai_%s" % id.capitalize()
	label_nilai.text = "--"
	var saiz_asas: int = SAIZ_FON_WEIGHT_PEMAIN if id == "weight" else 6
	label_nilai.add_theme_font_size_override("font_size", saiz_asas)
	label_nilai.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label_nilai.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_nilai.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if id == "weight":
		# Ruang nilai berat + teks Overweight! (saiz tetap) di bawah nombor.
		var kolum := VBoxContainer.new()
		kolum.name = "KolumNilaiWeight"
		kolum.add_theme_constant_override("separation", 0)
		kolum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kolum.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kolum.add_child(label_nilai)
		var oversize := Label.new()
		oversize.name = "OverweightWeight"
		oversize.text = StatusPemainRef.TEKS_OVERWEIGHT
		oversize.add_theme_font_size_override("font_size", 5)
		oversize.add_theme_color_override("font_color", StatusPemainRef.WARNA_OVERWEIGHT)
		oversize.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		oversize.mouse_filter = Control.MOUSE_FILTER_IGNORE
		oversize.visible = false
		kolum.add_child(oversize)
		baris.add_child(kolum)
		label_overweight_weight = oversize
		label_weight = label_nama
		nilai_weight = label_nilai
	else:
		baris.add_child(label_nilai)
		label_speed = label_nama
		nilai_speed = label_nilai

func _process(_delta: float) -> void:
	_kemas_kini_nilai()

## Pemain tempatan: utamakan meta local; fallback ahli pertama kumpulan Player.
func _pemain_tempatan() -> Node:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and bool(p.get_meta("local", true)):
			return p
	return null

## Kelajuan asas ikut nilai max_speed state aktif pemain (BaseState/AngkasaState).
## Tiada nilai pemalar: bila state bertukar, nilai state baharu terus dipakai.
func _kelajuan_asas_pemain(pemain: Node) -> float:
	if pemain != null and is_instance_valid(pemain):
		var sm = pemain.get_node_or_null("StateMachine")
		if sm != null and ("state_sekarang" in sm):
			var state = sm.get("state_sekarang")
			if state != null and is_instance_valid(state) and ("max_speed" in state):
				return maxf(float(state.get("max_speed")), 0.0)
	return 0.0

## Faktor jetpack ikut state aktif: hanya AngkasaState di luar kapal terjejas.
## BaseState, kapal dan stesen kekal 1.0; guna helper kongsi SP/server MP.
func _faktor_kelajuan_jetpack_pemain(pemain: Node) -> float:
	if pemain == null or not is_instance_valid(pemain):
		return 1.0
	var angkasa: bool = false
	var sm = pemain.get_node_or_null("StateMachine")
	if sm != null and ("state_sekarang" in sm):
		var state = sm.get("state_sekarang")
		if state != null and is_instance_valid(state):
			angkasa = (state is AstroAngkasaState) \
				or str(state.name).to_lower().contains("angkasa")
	if not angkasa:
		return 1.0
	if pemain.is_in_group("DalamKapal") or bool(pemain.get_meta("dalam_kapal", false)):
		return 1.0
	return StatusPemainRef.faktor_kelajuan_jetpack(true,
		EquipAuroraRef.item_slot(pemain, "backpack"),
		EquipAuroraRef.dura_slot(pemain, "backpack"))

func _kemas_kini_nilai() -> void:
	var pemain: Node = _pemain_tempatan()
	var hp: float = 0.0
	var hp_maks: float = 0.0
	var hunger: float = 0.0
	var thirsty: float = 0.0
	var oxygen: float = 100.0
	var maks_oxygen: float = 100.0
	var maks_status: float = 100.0
	var pulih_hunger: float = 0.0
	var pulih_thirsty: float = 0.0
	if pemain != null:
		var hc: Node = pemain.get_node_or_null("HealthComponent")
		if hc != null and ("hp" in hc) and ("max_hp" in hc):
			hp = maxf(float(hc.get("hp")), 0.0)
			hp_maks = maxf(float(hc.get("max_hp")), 1.0)
		var status: Node = pemain.get_node_or_null("StatusPemain")
		if status != null:
			if "hunger" in status:
				hunger = clampf(float(status.get("hunger")), 0.0, 100.0)
			if "thirsty" in status:
				thirsty = clampf(float(status.get("thirsty")), 0.0, 100.0)
			if "oxygen" in status:
				oxygen = clampf(float(status.get("oxygen")), 0.0, 100.0)
			if "max_hunger" in status:
				maks_status = maxf(float(status.get("max_hunger")), 1.0)
			if "max_oxygen" in status:
				maks_oxygen = maxf(float(status.get("max_oxygen")), 1.0)
			if "_pulih_hunger" in status:
				pulih_hunger = float(status.get("_pulih_hunger"))
			if "_pulih_thirsty" in status:
				pulih_thirsty = float(status.get("_pulih_thirsty"))
	_set_nilai(bar_health, nilai_health, hp, hp_maks)
	_set_nilai(bar_hunger, nilai_hunger, hunger, maks_status)
	_set_nilai(bar_thirsty, nilai_thirsty, thirsty, maks_status)
	_set_nilai(bar_oxygen, nilai_oxygen, oxygen, maks_oxygen)
	if label_o2_supply != null:
		var aktif_o2: bool = false
		if pemain != null and is_instance_valid(pemain) and pemain is Node2D:
			var status_p: Node = pemain.get_node_or_null("StatusPemain")
			if NetworkManager.aktif and status_p != null and "o2_supply_aktif" in status_p:
				aktif_o2 = bool(status_p.get("o2_supply_aktif"))
			else:
				aktif_o2 = StatusPemainRef.dalam_rangkaian_oksigen((pemain as Node2D).global_position, pemain)
		label_o2_supply.visible = aktif_o2
	if panah_hunger != null:
		panah_hunger.visible = pulih_hunger > 0.0001
	if panah_thirsty != null:
		panah_thirsty.visible = pulih_thirsty > 0.0001
	# Weight dan Speed guna logik kongsi SP/server MP, dari inventori tempatan
	# yang diselaraskan server dalam MP.
	var inv = get_node_or_null("/root/InventoryManager")
	var senarai: Array = []
	if inv != null and typeof(inv.get("senarai_barang")) == TYPE_ARRAY:
		senarai = inv.get("senarai_barang")
	var berat: float = StatusPemainRef.berat_senarai(senarai)
	var had: float = StatusPemainRef.HAD_BERAT_PEMAIN
	if nilai_weight != null:
		var teks_berat: String = "%d/%d" % [int(round(berat)), int(round(had))]
		nilai_weight.text = teks_berat
		var font: Font = nilai_weight.get_theme_font("font")
		var lebar: float = nilai_weight.size.x
		if lebar <= 1.0:
			lebar = 40.0
		var saiz: int = StatusPemainRef.saiz_fon_untuk_lebar(teks_berat, font, lebar,
			SAIZ_FON_WEIGHT_PEMAIN, SAIZ_FON_WEIGHT_MIN)
		if int(nilai_weight.get_theme_font_size("font_size")) != saiz:
			nilai_weight.add_theme_font_size_override("font_size", saiz)
		if label_overweight_weight != null:
			label_overweight_weight.visible = StatusPemainRef.berat_penuh(berat, had)
	if nilai_speed != null:
		if pemain != null:
			var kelajuan_asas: float = _kelajuan_asas_pemain(pemain)
			var faktor_jetpack: float = _faktor_kelajuan_jetpack_pemain(pemain)
			nilai_speed.text = str(StatusPemainRef.kelajuan_berkesan(
				kelajuan_asas, berat, had, faktor_jetpack))
		else:
			nilai_speed.text = "--"

func _set_nilai(bar: ProgressBar, label: Label, nilai: float, maks: float) -> void:
	if bar != null:
		bar.max_value = maxf(maks, 1.0)
		bar.value = clampf(nilai, 0.0, bar.max_value)
	if label != null:
		label.text = "%.1f / %.1f" % [nilai, maks]
