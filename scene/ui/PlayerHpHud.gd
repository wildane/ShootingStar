extends Control

## HUD pemain di bahagian atas tengah skrin: stat Weight (semasa atas kaki),
## bar HP (hati) + bar tenaga (kilat). Kumpulan berpusat pada skrin.

const IKON_BERAT: Texture2D = preload("res://scene/ui/ikon/weight_icon.png")
const SafeArea := preload("res://scene/ui/SafeArea.gd")
const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const WARNA_AMARAN: Color = Color(1.0, 0.78, 0.35, 1.0)
## Saiz tetap ikon Weight HUD (px), sama dengan HUD kapal. Tekstur asal ada
## padding lutsinar besar; region dipotong supaya saiz nampak setanding hati.
const SAIZ_IKON_BERAT: float = 22.0
const BERAT_REGION: Rect2 = Rect2(72.0, 72.0, 112.0, 112.0)
## Kedudukan tinggi asal dekat atas skrin; pertindihan dengan teks debug
## FPS/CPU/Mem dibenarkan.
const JIDAR_ATAS: float = 6.0

var _bar_hp: HpBar
var _bar_tenaga: HpBar
var _baris_berat: Control
var _label_berat: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Stat di atas tengah skrin. Susunan kiri ke kanan: Weight, HP, tenaga.
	# Anchor 0.5 dengan offset simetri supaya kumpulan kekal berpusat walau
	# saiz skrin berubah. ALIGNMENT_CENTER mengekalkan HP+tenaga di tengah
	# bila Weight disembunyikan semasa pemain berada dalam kapal.
	var lebar: float = HpBar.SAIZ_MENEGAK.x * 3.0 + 4.0 * 2.0
	var susunan := HBoxContainer.new()
	susunan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susunan.alignment = BoxContainer.ALIGNMENT_CENTER
	susunan.add_theme_constant_override("separation", 4)
	susunan.anchor_left = 0.5
	susunan.anchor_right = 0.5
	susunan.anchor_top = 0.0
	susunan.anchor_bottom = 0.0
	susunan.offset_left = -lebar * 0.5
	susunan.offset_right = lebar * 0.5
	# Turun ke bawah status bar/notch; inset 0 = 6 px (tinggi dekat atas).
	SafeArea.alih_atas(susunan, JIDAR_ATAS, JIDAR_ATAS + HpBar.SAIZ_MENEGAK.y)
	add_child(susunan)

	_baris_berat = _cipta_stat_berat()
	susunan.add_child(_baris_berat)

	_bar_hp = HpBar.cipta(HpBar.SAIZ_MENEGAK, HpBar.FON_MENEGAK, "hp", true)
	susunan.add_child(_bar_hp)

	_bar_tenaga = HpBar.cipta(HpBar.SAIZ_MENEGAK, HpBar.FON_MENEGAK, "energi", true)
	# Kumpulan supaya tutorial boleh menunjuk ikon tenaga dengan cincin.
	_bar_tenaga.add_to_group("HudTenaga")
	susunan.add_child(_bar_tenaga)

## Stat Weight tegak: ikon biru glow di atas, nilai x/had di bawahnya.
## Gaya sama dengan bar HP/tenaga pemain (tanpa kotak latar).
func _cipta_stat_berat() -> Control:
	var baris := Control.new()
	baris.name = "BarisBerat"
	baris.custom_minimum_size = HpBar.SAIZ_MENEGAK
	baris.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var ikon := TextureRect.new()
	ikon.name = "Ikon"
	ikon.texture = _tekstur_berat()
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon.size = Vector2(SAIZ_IKON_BERAT, SAIZ_IKON_BERAT)
	ikon.position = Vector2((HpBar.SAIZ_MENEGAK.x - SAIZ_IKON_BERAT) * 0.5, 2.5)
	ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(ikon)

	var nilai := Label.new()
	nilai.name = "Nilai"
	nilai.text = "--/--"
	nilai.add_theme_font_size_override("font_size", HpBar.FON_MENEGAK)
	nilai.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	nilai.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 1))
	nilai.add_theme_constant_override("outline_size", 3)
	nilai.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nilai.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nilai.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nilai.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nilai.offset_top = 23.5
	nilai.offset_bottom = -13.0
	baris.add_child(nilai)
	_label_berat = nilai
	return baris

## Potong padding lutsinar weight_icon.png tanpa ubah fail asal (popup kekal).
func _tekstur_berat() -> Texture2D:
	var atlas := AtlasTexture.new()
	atlas.atlas = IKON_BERAT
	atlas.region = BERAT_REGION
	atlas.filter_clip = true
	return atlas

func _process(_delta: float) -> void:
	if _bar_hp == null or _bar_tenaga == null:
		return

	var player := get_tree().get_first_node_in_group("Player")
	if not is_instance_valid(player):
		_bar_hp.tetapkan(0.0, "--/--")
		_bar_tenaga.tetapkan(0.0, "--/--")
		_kemas_kini_berat(null)
		return

	var hc: Node = player.get_node_or_null("HealthComponent")
	if hc == null or not ("hp" in hc) or not ("max_hp" in hc):
		_bar_hp.tetapkan(0.0, "--/--")
	else:
		var hp_sekarang: int = max(int(hc.hp), 0)
		var hp_maks: int = max(int(hc.max_hp), 1)
		_bar_hp.tetapkan(float(hp_sekarang) / float(hp_maks), "%d/%d" % [hp_sekarang, hp_maks])

	var tenaga: Node = player.get_node_or_null("EnergyComponent")
	if tenaga == null or not ("tenaga" in tenaga) or not ("max_energy" in tenaga):
		_bar_tenaga.tetapkan(0.0, "--/--")
	else:
		var tenaga_semasa: int = max(int(round(tenaga.tenaga)), 0)
		var tenaga_maks: int = max(int(round(tenaga.max_energy)), 1)
		var kadar: float = tenaga.kadar_cas_semasa if ("kadar_cas_semasa" in tenaga) else 0.0
		if kadar <= 0.0 and ("pulih_sesaat" in tenaga):
			kadar = tenaga.pulih_sesaat
		_bar_tenaga.tetapkan(float(tenaga_semasa) / float(tenaga_maks), "%d/%d" % [tenaga_semasa, tenaga_maks], "+%.1f/s" % kadar)

	_kemas_kini_berat(player)

## Weight pemain hanya dipaparkan semasa atas kaki; dalam kapal, HUD kapal
## yang memaparkan berat kapal. Nilai dibaca terus daripada inventori tempatan
## yang diselaraskan server dalam MP.
func _kemas_kini_berat(pemain: Node) -> void:
	if _label_berat == null or not is_instance_valid(_label_berat):
		return
	var ada_pemain: bool = pemain != null and is_instance_valid(pemain)
	var dalam_kapal: bool = false
	if ada_pemain:
		dalam_kapal = pemain.is_in_group("DalamKapal") or bool(pemain.get_meta("dalam_kapal", false))
	if _baris_berat != null and is_instance_valid(_baris_berat):
		_baris_berat.visible = not dalam_kapal
	if not ada_pemain:
		_label_berat.text = "--/--"
		_label_berat.modulate = Color.WHITE
		return
	var inv = get_node_or_null("/root/InventoryManager")
	var senarai: Array = []
	if inv != null and typeof(inv.get("senarai_barang")) == TYPE_ARRAY:
		senarai = inv.get("senarai_barang")
	var berat: float = StatusPemainRef.berat_senarai(senarai)
	var had: float = StatusPemainRef.HAD_BERAT_PEMAIN
	var teks: String = "%d/%d" % [int(round(berat)), int(round(had))]
	if _label_berat.text != teks:
		_label_berat.text = teks
	var kuning: bool = had > 0.0 and berat >= had * StatusPemainRef.AMBANG_BERAT_PERLAHAN
	_label_berat.modulate = WARNA_AMARAN if kuning else Color.WHITE
