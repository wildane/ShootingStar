extends StaticBody2D

## Kilang angkasa (Space Factory).
##
## Perabot besar 8x8 tile (128 px) yang diletak di angkasa, sama konsep dengan
## panel solar (tidak perlu lantai). Pemain boleh berjalan di dalam dewan ini.
## Konsol di dinding dalam membuka menu kad kapal. Tekan Craft untuk menolak
## bahan dan memunculkan hologram di ruang bina 5x5 di tengah. Pemain mesti
## pergi dekat hologram dan ketuknya untuk mula bina; selepas kerja bina siap,
## kapal sebenar muncul di ruang itu.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PANEL_REPAIR := preload("res://scene/level_3/build_system/PanelRepair.gd")

const TEKSTUR := preload("res://scene/level_3/build_system/SpaceFactory/spac_factory.png")
const TEKSTUR_KAPAL := preload("res://scene/level_3/build_system/Spaceship/spaceship.png")

## Saiz dewan (tile 16 px).
const SAIZ_DEWAN: float = 128.0
const TEBAL_DINDING: float = 16.0
## Ruang bina hologram 5x5 tile.
const SAIZ_RUANG_BINA: float = 80.0
## Jarak sebenar dari PUSAT pemain ke PUSAT konsol supaya skrin menyala (px).
## 16 px lebih kurang satu panjang konsol: pemain mesti hampir menyentuh
## konsol. Nilai lama 34 px terlalu jauh, jadi skrin menyala dari jauh.
const JARAK_NYALA: float = 16.0
## Jarak sebenar dari PUSAT pemain ke PUSAT hologram supaya ketukan hologram
## mula membina (px). Sama dengan jarak nyala konsol.
const JARAK_HOLOGRAM: float = 16.0
## Kotak ketukan hologram dalam ruang tempatan kilang (hologram di (0, 4)).
const KOTAK_HOLOGRAM := Rect2(-18.0, -14.0, 36.0, 36.0)
## Warna kiraan bahan pada kad: hijau bila cukup, merah bila kurang.
const WARNA_CUKUP := Color(0.5, 0.95, 0.62, 1.0)
const WARNA_KURANG := Color(1.0, 0.44, 0.44, 1.0)
const WARNA_MAKLUMAT := Color(0.72, 0.86, 0.95, 1.0)
## Konsol kini sebahagian PNG kilang: monitor kecil pada dinding atas dewan.
## Lukisan PNG (98..158, 28..62) = 60 x 34 px PNG, iaitu 30 x 17 px dalam
## permainan. Tengahnya di sini.
const POSISI_KONSOL := Vector2(0.0, -41.5)
## Kotak ketukan: HANYA kawasan konsol dalam PNG, bukan seluruh dinding.
const KOTAK_KONSOL := Rect2(-15.0, -50.0, 30.0, 17.0)
## Kawasan skrin dalam PNG: dipakai untuk lapisan cahaya bila pemain dekat.
const KOTAK_SKRIN := Rect2(-13.0, -45.5, 26.0, 7.5)
## Susunan lukisan. Lantai di belakang semua, cahaya konsol di hadapannya.
const Z_LANTAI: int = -2
const Z_KONSOL: int = 2
const MASA_BINA: float = 3.0
const SELA_BUNYI_KERJA: float = 0.35
## Saiz panel menu, SAMA dengan panel vault/storage (Storage_Actual.tscn:
## offset -132..132 dan -236..236). Skrin permainan 280 x 480 px, jadi panel
## ini muat pada telefon.
const SAIZ_PANEL := Vector2(264.0, 472.0)
## Bilangan kad kosong ("Coming soon") di bawah kad kapal. Tiga kad padat
## masih muat dalam panel 472 px.
const BILANGAN_KAD_KOSONG: int = 2
## Saiz ikon kad: PNG kapal 128 x 128 dipaparkan 32 px, sama dengan saiz kapal
## dalam permainan (sprite 128 px x skala 0.25).
const SAIZ_IKON_KAPAL: float = 32.0

## Pintu masuk di dinding bawah. Ia melebar automatik bila kapal dekat supaya
## kapal 2x2 boleh masuk dan keluar tanpa tersangkut.
const LEBAR_PINTU_BIASA: float = 72.0
const LEBAR_PINTU_BESAR: float = 96.0
## Jarak kapal ke pintu untuk pintu mula terbuka (px).
const JARAK_PINTU_AUTO: float = 84.0
## Berapa cepat pintu terbuka atau tertutup (0..1 sesaat).
const LAJU_PINTU: float = 1.8

## Senarai blueprint yang pemain ada. Buat masa ini semua tersedia; nanti
## boleh dikunci ikut item blueprint yang dijumpai.
const BLUEPRINT: Array[Dictionary] = [
	{
		"id": "kapal_kecil",
		"nama": "Small Spaceship",
		"penerangan": "Small 2x2 ship. Board it to fly around.",
		"tekstur": "res://scene/level_3/build_system/Spaceship/spaceship.png",
		"scene": "res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn",
		"kos": [
			{
				"id": "item_0009", "nama": "Steel", "diperlukan": 25,
				"ikon": "res://scene/Item/0009Steel/Image_steel.png",
				"scene_path": "res://scene/Item/0009Steel/Steel.tscn",
			},
			{
				"id": "item_0003", "nama": "Raw Silica", "diperlukan": 10,
				"ikon": "res://scene/Item/0003RawSilica/Image_495.png",
				"scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn",
			},
		],
	},
	{
		"id": "kapal_lombong",
		"nama": "Mining Ship",
		"penerangan": "Small 2x2 mining ship. No weapons; the Mining Tool mines meteorites.",
		"tekstur": "res://scene/level_3/build_system/Spaceship/mining_ship.png",
		"scene": "res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn",
		"kos": [
			{
				"id": "item_0009", "nama": "Steel", "diperlukan": 20,
				"ikon": "res://scene/Item/0009Steel/Image_steel.png",
				"scene_path": "res://scene/Item/0009Steel/Steel.tscn",
			},
			{
				"id": "item_0003", "nama": "Raw Silica", "diperlukan": 12,
				"ikon": "res://scene/Item/0003RawSilica/Image_495.png",
				"scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn",
			},
			{
				"id": "item_0002", "nama": "Meteorite Ice", "diperlukan": 4,
				"ikon": "res://scene/Item/0002MeteoriteIce/Image_393.png",
				"scene_path": "res://scene/Item/0002MeteoriteIce/MeteoriteIce.tscn",
			},
		],
	},
]

var player_dekat: bool = false
## Konsol sedang menyala (pemain dalam JARAK_NYALA).
var menyala: bool = false
var masa_ketikan_terakhir: float = 0.0
const SELA_MASA_MINIMUM: float = 0.2

var _lapis: CanvasLayer = null
var _menu: PanelContainer = null
var _kad: PanelContainer = null
var _label_nama: Label = null
## Blueprint yang sedang dipilih pada kad (0 = kapal kecil, 1 = kapal lombong).
var _indeks_bp: int = 0
## Blueprint yang sudah dibayar dan sedang menunggu hologram/bina.
var _bp_hologram: int = 0
## Wadah baris bahan pada kad; dibina semula bila blueprint ditukar.
var _senarai_bahan_kad: VBoxContainer = null
## Ikon kapal pada kad.
var _ikon_kad: TextureRect = null
## Butang pilih blueprint (satu butang bagi setiap blueprint).
var _butang_pilih: Array[Button] = []

var _label_status: Label = null
## Setiap baris bahan pada kad: label, id, nama dan keperluan.
var _baris_bahan: Array[Dictionary] = []
var _butang_craft: Button = null
var _butang_batal: Button = null
var _bar: ProgressBar = null
## Hologram sudah dibayar (bahan ditolak) dan menunggu pemain ketuk.
var _hologram_aktif: bool = false
var _membina: bool = false
var _kemajuan: float = 0.0
var _masa_bunyi: float = 0.0
var _hologram: Sprite2D = null
var _masa_hologram: float = 0.0
## Teks "Tap to build" di atas hologram; kelihatan hanya bila pemain dekat.
var _label_tap: Label = null
## Mesej ringkas di bawah skrin (contoh "A ship is already in the factory").
var _pesan: Label = null
## Kotak latar mesej ringkas supaya teks kekal jelas di atas panel besar.
var _kotak_pesan: PanelContainer = null
var _gen_pesan: int = 0
var _cache_ikon: Dictionary = {}
## Konsol: Area2D untuk ketukan dan zon jarak. Lukisannya dari PNG kilang.
var _konsol: Area2D = null
## Lapisan warna di atas kawasan skrin dalam PNG; menyala bila pemain dekat.
var _cahaya: Polygon2D = null
## Sinar lembut di sekeliling skrin (gradien dijana dalam kod).
var _sinar: Sprite2D = null
var _panel_repair = null
## Dua keping dinding bawah di kiri dan kanan pintu.
var _dinding_bawah: Array[CollisionShape2D] = []
## 0 = pintu biasa (28 px), 1 = pintu terbuka luas (96 px).
var _bukaan_pintu: float = 0.0

func _ready() -> void:
	add_to_group("SpaceFactory")
	collision_layer = 2
	collision_mask = 0
	_bina_rupa()
	_bina_menu()
	_bina_panel_repair()
	set_process(false)
	set_physics_process(true)

# ----------------------------------------------------------
# RUPA: sprite dewan, dinding dan konsol
# ----------------------------------------------------------
func _bina_rupa() -> void:
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.texture = TEKSTUR
	sprite.scale = Vector2(0.5, 0.5)
	# Scene ini y_sort_enabled: anak dengan Y lebih kecil dilukis dahulu.
	# Lantai (Y=0) dulu menutup konsol (Y=-30). z_index kecil memaksa lantai
	# di belakang semua lukisan lain dalam dewan.
	sprite.z_index = Z_LANTAI
	add_child(sprite)

	# Dinding perimeter 1 tile. Dinding bawah dibahagi dua supaya ada pintu
	# masuk 28 px di tengah. Tiada dinding penuh di bawah: kalau ada, pemain
	# tidak boleh masuk ke dalam dewan.
	var separuh: float = SAIZ_DEWAN * 0.5
	var lebar_pintu: float = LEBAR_PINTU_BIASA
	var lebar_bawah: float = separuh - lebar_pintu * 0.5
	var dinding := [
		Vector2(SAIZ_DEWAN, TEBAL_DINDING),
		Vector2(TEBAL_DINDING, SAIZ_DEWAN),
		Vector2(TEBAL_DINDING, SAIZ_DEWAN),
		Vector2(lebar_bawah, TEBAL_DINDING),
		Vector2(lebar_bawah, TEBAL_DINDING),
	]
	var posisi := [
		Vector2(0.0, -separuh + TEBAL_DINDING * 0.5),
		Vector2(-separuh + TEBAL_DINDING * 0.5, 0.0),
		Vector2(separuh - TEBAL_DINDING * 0.5, 0.0),
		Vector2(-(lebar_pintu * 0.5 + lebar_bawah * 0.5), separuh - TEBAL_DINDING * 0.5),
		Vector2(lebar_pintu * 0.5 + lebar_bawah * 0.5, separuh - TEBAL_DINDING * 0.5),
	]
	for i in dinding.size():
		var bentuk := CollisionShape2D.new()
		var segi := RectangleShape2D.new()
		segi.size = dinding[i]
		bentuk.shape = segi
		bentuk.position = posisi[i]
		add_child(bentuk)
		# Dua keping dinding bawah (indeks 3 dan 4) ialah daun pintu.
		if i >= 3:
			_dinding_bawah.append(bentuk)

	# Zon larangan bina dan spawn: SELURUH ruang dalam dewan, termasuk ruang
	# tempat kapal duduk. Ia Area2D penanda sahaja (layer 6), tiada badan fizik
	# pejal, jadi pemain dan kapal masih boleh masuk dan keluar ikut pintu.
	# Saiz 96x96 = dewan 128 px tolak dinding 16 px di setiap sisi.
	var saiz_dalam: float = SAIZ_DEWAN - TEBAL_DINDING * 2.0
	ZonBinaan.cipta_segi(self, "ZonBinaan", Vector2(saiz_dalam, saiz_dalam))

	# Konsol: lukisannya sudah ada dalam PNG kilang, jadi di sini hanya kawasan
	# ketukan (Area2D tanpa collision: layer 0 dan mask 0, tidak menyekat
	# pemain, tembakan, mob, dron atau meteorit) dan lapisan cahaya skrin.
	_konsol = Area2D.new()
	_konsol.name = "Konsol"
	_konsol.position = POSISI_KONSOL
	_konsol.collision_layer = 0
	_konsol.collision_mask = 0
	_konsol.input_pickable = true
	var bentuk_k := CollisionShape2D.new()
	var segi_k := RectangleShape2D.new()
	segi_k.size = KOTAK_KONSOL.size
	bentuk_k.shape = segi_k
	_konsol.add_child(bentuk_k)

	# Skrin menyala: satu lapisan warna di atas kawasan skrin dalam PNG.
	# Tiada PNG baharu; lapisan ini hanya muncul bila pemain dekat.
	_cahaya = Polygon2D.new()
	_cahaya.name = "SkrinMenyala"
	_cahaya.polygon = PackedVector2Array([
		KOTAK_SKRIN.position,
		Vector2(KOTAK_SKRIN.end.x, KOTAK_SKRIN.position.y),
		KOTAK_SKRIN.end,
		Vector2(KOTAK_SKRIN.position.x, KOTAK_SKRIN.end.y),
	])
	_cahaya.color = Color(0.45, 0.92, 1.0, 0.6)
	_cahaya.z_index = Z_KONSOL
	_cahaya.visible = false
	add_child(_cahaya)

	# Sinar lembut di sekeliling skrin (gradien dijana dalam kod, tiada PNG).
	var gradien := Gradient.new()
	gradien.set_color(0, Color(0.4, 0.9, 1.0, 0.35))
	gradien.set_color(1, Color(0.4, 0.9, 1.0, 0.0))
	var tex_cahaya := GradientTexture2D.new()
	tex_cahaya.gradient = gradien
	tex_cahaya.fill = GradientTexture2D.FILL_RADIAL
	tex_cahaya.fill_from = Vector2(0.5, 0.5)
	tex_cahaya.fill_to = Vector2(1.0, 0.5)
	tex_cahaya.width = 64
	tex_cahaya.height = 64
	_sinar = Sprite2D.new()
	_sinar.name = "SinarKonsol"
	_sinar.texture = tex_cahaya
	_sinar.position = KOTAK_SKRIN.get_center()
	_sinar.scale = Vector2(0.7, 0.42)
	_sinar.z_index = Z_KONSOL - 1
	_sinar.visible = false
	add_child(_sinar)

	add_child(_konsol)

	# Hologram kapal di ruang bina 5x5.
	_hologram = Sprite2D.new()
	_hologram.name = "HologramKapal"
	_hologram.texture = TEKSTUR_KAPAL
	_hologram.scale = Vector2(0.25, 0.25)
	_hologram.position = Vector2(0.0, 4.0)
	_hologram.modulate = Color(0.35, 0.9, 1.0, 0.55)
	_hologram.visible = false
	add_child(_hologram)

	# Bar kemajuan bina diletak di dunia (di atas hologram), bukan dalam menu,
	# supaya ia kelihatan selepas menu konsol ditutup.
	_bar = ProgressBar.new()
	_bar.name = "BarBina"
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.position = Vector2(-30.0, -18.0)
	_bar.size = Vector2(60.0, 5.0)
	_bar.custom_minimum_size = Vector2(60.0, 5.0)
	_bar.z_index = 6
	_bar.visible = false
	TemaPerabot.pasang(_bar)
	add_child(_bar)

	# Petunjuk kecil di atas hologram: hanya muncul bila pemain dalam
	# JARAK_HOLOGRAM dari pusat hologram.
	_label_tap = Label.new()
	_label_tap.name = "PetunjukHologram"
	_label_tap.text = "Tap to build"
	_label_tap.position = Vector2(-26.0, -30.0)
	_label_tap.size = Vector2(52.0, 9.0)
	_label_tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_tap.add_theme_font_size_override("font_size", 6)
	_label_tap.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0, 1.0))
	_label_tap.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.1, 1.0))
	_label_tap.add_theme_constant_override("outline_size", 2)
	_label_tap.z_index = 6
	_label_tap.visible = false
	add_child(_label_tap)

# ----------------------------------------------------------
# PINTU AUTO: lebar bila kapal dekat
# ----------------------------------------------------------
func _physics_process(delta: float) -> void:
	_kemas_kini_pintu(delta)
	_kemas_kini_nyala()
	_kemas_kini_hologram()

## Petunjuk "Tap to build" hanya kelihatan bila hologram aktif dan pemain
## dalam JARAK_HOLOGRAM dari pusat hologram.
func _kemas_kini_hologram() -> void:
	if _label_tap == null:
		return
	_label_tap.visible = _hologram_aktif and _jarak_hologram() <= JARAK_HOLOGRAM

## Jarak sebenar (px) dari pemain terdekat ke pusat konsol, diukur setiap
## bingkai fizik. INF bila tiada pemain dalam scene.
func _jarak_pemain() -> float:
	var pusat: Vector2 = to_global(POSISI_KONSOL)
	var jarak: float = INF
	for pemain in get_tree().get_nodes_in_group("Player"):
		if pemain is Node2D and is_instance_valid(pemain):
			jarak = minf(jarak, (pemain as Node2D).global_position.distance_to(pusat))
	return jarak

## Jarak sebenar (px) dari pemain terdekat ke pusat hologram, diukur setiap
## bingkai fizik. INF bila tiada pemain dalam scene.
func _jarak_hologram() -> float:
	var pusat: Vector2 = to_global(Vector2(0.0, 4.0))
	var jarak: float = INF
	for pemain in get_tree().get_nodes_in_group("Player"):
		if pemain is Node2D and is_instance_valid(pemain):
			jarak = minf(jarak, (pemain as Node2D).global_position.distance_to(pusat))
	return jarak

## Adakah sudah ada kapal lain di dalam kawasan kilang atau dalam mana-mana
## zon binaan? Semakan ini menghalang dua kapal bertindih di ruang bina.
func _ada_kapal_dalam_kilang() -> bool:
	var separuh: float = SAIZ_DEWAN * 0.5
	var tengah: Vector2 = to_global(Vector2.ZERO)
	var kotak := Rect2(tengah - Vector2(separuh, separuh), Vector2(SAIZ_DEWAN, SAIZ_DEWAN))
	var dunia: World2D = get_world_2d()
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		var titik: Vector2 = (kapal as Node2D).global_position
		if kotak.has_point(titik):
			return true
		if ZonBinaan.titik_dalam_zon(dunia, titik):
			return true
	return false

## Konsol menyala bila jarak sebenar pemain ke konsol <= JARAK_NYALA.
## Bila jauh, skrin dan sinar dipadam sepenuhnya (visible = false).
func _kemas_kini_nyala() -> void:
	var dekat: bool = _jarak_pemain() <= JARAK_NYALA
	menyala = dekat
	if _cahaya != null:
		_cahaya.visible = dekat
	if _sinar != null:
		_sinar.visible = dekat

func _ialah_pemain(badan: Node) -> bool:
	if badan == null or not is_instance_valid(badan):
		return false
	return badan.is_in_group("Player") or badan.name == "Player"

## Pintu bawah melebar bila kapal hampir, dan mengecil semula bila kapal jauh.
func _kemas_kini_pintu(delta: float) -> void:
	if _dinding_bawah.is_empty():
		return
	var sasaran: float = 1.0 if _kapal_dekat_pintu() else 0.0
	_bukaan_pintu = move_toward(_bukaan_pintu, sasaran, LAJU_PINTU * delta)
	var lebar_pintu: float = lerpf(LEBAR_PINTU_BIASA, LEBAR_PINTU_BESAR, _bukaan_pintu)
	var separuh: float = SAIZ_DEWAN * 0.5
	var lebar_bawah: float = separuh - lebar_pintu * 0.5
	var jarak_pusat: float = lebar_pintu * 0.5 + lebar_bawah * 0.5
	for i in _dinding_bawah.size():
		var bentuk := _dinding_bawah[i]
		if not is_instance_valid(bentuk):
			continue
		var segi := bentuk.shape as RectangleShape2D
		if segi == null:
			continue
		# set_deferred supaya perubahan bentuk selamat semasa fizik.
		segi.set_deferred("size", Vector2(lebar_bawah, TEBAL_DINDING))
		bentuk.set_deferred("position", Vector2(-jarak_pusat if i == 0 else jarak_pusat,
			separuh - TEBAL_DINDING * 0.5))

## Kapal dalam jarak pintu bawah?
func _kapal_dekat_pintu() -> bool:
	var pusat: Vector2 = to_global(Vector2(0.0, SAIZ_DEWAN * 0.5 - TEBAL_DINDING * 0.5))
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if kapal is Node2D and is_instance_valid(kapal):
			if kapal.global_position.distance_to(pusat) <= JARAK_PINTU_AUTO:
				return true
	return false

# ----------------------------------------------------------
# MENU KONSOL
# ----------------------------------------------------------
func _bina_menu() -> void:
	_lapis = CanvasLayer.new()
	_lapis.name = "CanvasLayer"
	_lapis.layer = 10
	add_child(_lapis)

	_menu = PanelContainer.new()
	_menu.name = "MenuUI"
	# Saiz dan kedudukan panel vault: tengah skrin, 264 x 472 px.
	_menu.custom_minimum_size = SAIZ_PANEL
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.offset_left = -SAIZ_PANEL.x * 0.5
	_menu.offset_top = -SAIZ_PANEL.y * 0.5
	_menu.offset_right = SAIZ_PANEL.x * 0.5
	_menu.offset_bottom = SAIZ_PANEL.y * 0.5
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.visible = false
	TemaPerabot.pasang(_menu)
	_lapis.add_child(_menu)

	var susun := VBoxContainer.new()
	susun.name = "VBoxContainer"
	susun.add_theme_constant_override("separation", 3)
	_menu.add_child(susun)

	var tajuk := Label.new()
	tajuk.name = "Tajuk"
	tajuk.text = "SPACE FACTORY"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 20)
	tajuk.add_theme_color_override("font_color", Color(0.72, 0.97, 1.0, 1.0))
	susun.add_child(tajuk)

	# Baris pilih kapal: satu butang bagi setiap blueprint. Kad di bawah
	# sentiasa tunjuk blueprint yang dipilih.
	var baris_pilih := HBoxContainer.new()
	baris_pilih.name = "PilihKapal"
	baris_pilih.add_theme_constant_override("separation", 3)
	susun.add_child(baris_pilih)
	_butang_pilih.clear()
	for i in BLUEPRINT.size():
		var butang_pilih := Button.new()
		butang_pilih.name = "Pilih%d" % i
		butang_pilih.text = str(BLUEPRINT[i]["nama"])
		butang_pilih.custom_minimum_size = Vector2(0.0, 20.0)
		butang_pilih.add_theme_font_size_override("font_size", 8)
		butang_pilih.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		butang_pilih.pressed.connect(_pilih_bp.bind(i))
		_gaya_butang_utama(butang_pilih)
		baris_pilih.add_child(butang_pilih)
		_butang_pilih.append(butang_pilih)

	# Kad kapal: ikon, nama, penerangan dan SEMUA bahan. TIADA slot output
	# kerana output ialah hologram di dalam dewan.
	var bp: Dictionary = _bp()
	# Kad padat gaya kad smelter: satu baris tajuk + status, kemudian satu
	# baris bagi setiap bahan. Tiada penerangan, tiada padding besar.
	_kad = PanelContainer.new()
	_kad.name = "KadKapal"
	_kad.add_theme_stylebox_override("panel", _gaya_kad())
	susun.add_child(_kad)

	var isi_kad := VBoxContainer.new()
	isi_kad.name = "KandunganKad"
	isi_kad.add_theme_constant_override("separation", 1)
	_kad.add_child(isi_kad)

	var baris_atas := HBoxContainer.new()
	baris_atas.name = "BarisAtas"
	baris_atas.add_theme_constant_override("separation", 4)
	isi_kad.add_child(baris_atas)

	# Ikon guna PNG kapal sebenar yang sama dengan sprite dalam permainan.
	var ikon_kapal := TextureRect.new()
	ikon_kapal.name = "IkonKapal"
	_ikon_kad = ikon_kapal
	ikon_kapal.texture = _muat_ikon(str(bp["tekstur"]))
	ikon_kapal.custom_minimum_size = Vector2(SAIZ_IKON_KAPAL, SAIZ_IKON_KAPAL)
	ikon_kapal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon_kapal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ikon_kapal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ikon_kapal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	baris_atas.add_child(ikon_kapal)

	_label_nama = Label.new()
	_label_nama.name = "NamaKapal"
	_label_nama.text = str(bp["nama"])
	_label_nama.add_theme_font_size_override("font_size", 10)
	_label_nama.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_nama.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label_nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	baris_atas.add_child(_label_nama)

	# Status ringkas di kanan atas, satu baris dengan nama kad.
	_label_status = Label.new()
	_label_status.name = "StatusKad"
	_label_status.add_theme_font_size_override("font_size", 8)
	_label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	baris_atas.add_child(_label_status)

	var senarai_bahan := VBoxContainer.new()
	senarai_bahan.name = "Bahan"
	senarai_bahan.add_theme_constant_override("separation", 0)
	isi_kad.add_child(senarai_bahan)
	_senarai_bahan_kad = senarai_bahan
	_bina_baris_bahan_kad()

	# Butang Craft lebar di BAWAH kad, gaya butang biru lebar smelter. Ia
	# hanya menolak bahan dan memunculkan hologram; kapal dibina kemudian
	# dengan ketukan pada hologram.
	_butang_craft = Button.new()
	_butang_craft.name = "ButangCraft"
	_butang_craft.text = "Craft"
	_butang_craft.disabled = true
	_butang_craft.custom_minimum_size = Vector2(0.0, 22.0)
	_butang_craft.add_theme_font_size_override("font_size", 10)
	_butang_craft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_craft.pressed.connect(_on_craft)
	_gaya_butang_utama(_butang_craft)
	susun.add_child(_butang_craft)

	# Batal hologram: pulangkan bahan yang sudah dibayar pada langkah Craft.
	_butang_batal = Button.new()
	_butang_batal.name = "ButangBatal"
	_butang_batal.text = "Cancel hologram"
	_butang_batal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_batal.add_theme_font_size_override("font_size", 10)
	_butang_batal.custom_minimum_size = Vector2(0.0, 24.0)
	_butang_batal.visible = false
	_butang_batal.pressed.connect(_batal_hologram)
	# Di luar kad: kad kekal padat walaupun butang ini muncul.
	susun.add_child(_butang_batal)

	# Kad kosong sebagai ruang untuk blueprint lain nanti. Ia sengaja malap
	# dan bertanda "Coming soon": belum ada isi sebenar.
	for i in BILANGAN_KAD_KOSONG:
		_kad_placeholder("%d" % (i + 1))

	# Pengisi menghulur supaya baris Close/Demolish sentiasa di dasar panel,
	# sama seperti butang besar panel vault.
	var pengisi := Control.new()
	pengisi.name = "Pengisi"
	pengisi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pengisi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(pengisi)

	var baris := HBoxContainer.new()
	baris.name = "BarisButang"
	baris.add_theme_constant_override("separation", 4)
	susun.add_child(baris)

	var tutup := Button.new()
	tutup.name = "ButangTutup"
	tutup.text = "Close"
	tutup.custom_minimum_size = Vector2(0.0, 30.0)
	tutup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tutup.pressed.connect(_tutup_menu)
	baris.add_child(tutup)

	var demolish := Button.new()
	demolish.name = "ButangDemolish"
	demolish.text = "Demolish"
	demolish.custom_minimum_size = Vector2(0.0, 30.0)
	demolish.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	demolish.pressed.connect(_on_demolish)
	baris.add_child(demolish)

	# Mesej ringkas (contoh "A ship is already in the factory"). Panel menu
	# kini menutup hampir seluruh skrin, jadi mesej diletak dalam kotak gelap
	# di tengah skrin sebagai toast, bukan di bawah skrin.
	_kotak_pesan = PanelContainer.new()
	_kotak_pesan.name = "KotakMesej"
	_kotak_pesan.set_anchors_preset(Control.PRESET_CENTER)
	_kotak_pesan.offset_left = -120.0
	_kotak_pesan.offset_right = 120.0
	_kotak_pesan.offset_top = 86.0
	_kotak_pesan.offset_bottom = 114.0
	_kotak_pesan.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_kotak_pesan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gaya_pesan := StyleBoxFlat.new()
	gaya_pesan.bg_color = Color(0.02, 0.06, 0.1, 0.92)
	gaya_pesan.border_color = Color(1.0, 0.6, 0.45, 0.8)
	gaya_pesan.set_border_width_all(1)
	gaya_pesan.set_corner_radius_all(4)
	gaya_pesan.set_content_margin_all(4.0)
	_kotak_pesan.add_theme_stylebox_override("panel", gaya_pesan)
	_kotak_pesan.visible = false
	_lapis.add_child(_kotak_pesan)

	_pesan = Label.new()
	_pesan.name = "Mesej"
	_pesan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pesan.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pesan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pesan.add_theme_font_size_override("font_size", 10)
	_pesan.add_theme_color_override("font_color", Color(1.0, 0.75, 0.55, 1.0))
	_pesan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kotak_pesan.add_child(_pesan)

	if Sfx != null and Sfx.has_method("pasang_klik"):
		Sfx.pasang_klik(_menu)

## Baris bahan pada kad dibina semula bila blueprint ditukar. Guna blueprint
## yang sedang dipilih supaya kiraan bahan dan butang Craft sentiasa sepadan.
func _bina_baris_bahan_kad() -> void:
	if _senarai_bahan_kad == null:
		return
	for anak in _senarai_bahan_kad.get_children():
		_senarai_bahan_kad.remove_child(anak)
		anak.queue_free()
	_baris_bahan.clear()
	var bp: Dictionary = _bp()
	for data in bp["kos"]:
		var baris_bahan := HBoxContainer.new()
		baris_bahan.name = "Bahan" + str(data["nama"]).replace(" ", "")
		baris_bahan.add_theme_constant_override("separation", 3)
		_senarai_bahan_kad.add_child(baris_bahan)

		var ikon_bahan := TextureRect.new()
		ikon_bahan.custom_minimum_size = Vector2(10.0, 10.0)
		ikon_bahan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ikon_bahan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ikon_bahan.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ikon_bahan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ikon_bahan.texture = _muat_ikon(str(data.get("ikon", "")))
		baris_bahan.add_child(ikon_bahan)

		var label_bahan := Label.new()
		label_bahan.add_theme_font_size_override("font_size", 8)
		baris_bahan.add_child(label_bahan)

		_baris_bahan.append({
			"label": label_bahan,
			"id": str(data["id"]),
			"nama": str(data["nama"]),
			"perlu": int(data["diperlukan"]),
		})


## Blueprint yang sedang dipilih pada kad.
func _bp() -> Dictionary:
	return BLUEPRINT[clampi(_indeks_bp, 0, BLUEPRINT.size() - 1)]


## Tukar blueprint pada kad. Tidak dibenarkan semasa hologram menunggu atau
## semasa kapal sedang dibina, supaya bahan yang sudah dibayar tidak keliru.
func _pilih_bp(indeks: int) -> void:
	if indeks == _indeks_bp or _membina or _hologram_aktif:
		return
	if indeks < 0 or indeks >= BLUEPRINT.size():
		return
	_indeks_bp = indeks
	if _ikon_kad != null:
		_ikon_kad.texture = _muat_ikon(str(_bp()["tekstur"]))
	_bina_baris_bahan_kad()
	_segarkan_menu()
	Sfx.mainkan("klik", -7.0)


# Kad kosong untuk blueprint yang belum ada. Bingkai malap dan teks
# "Coming soon" di tengah: pemain tahu ruang ini masih kosong.
func _kad_placeholder(nama: String) -> PanelContainer:
	var kad := PanelContainer.new()
	kad.name = "KadKosong" + nama
	# Cukup tinggi untuk satu baris teks sahaja, sama gaya kad padat.
	kad.custom_minimum_size = Vector2(0.0, 20.0)
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.031, 0.082, 0.13, 0.55)
	gaya.border_color = Color(0.36, 0.9, 1, 0.22)
	gaya.set_border_width_all(1)
	gaya.set_corner_radius_all(3)
	gaya.set_content_margin_all(4.0)
	kad.add_theme_stylebox_override("panel", gaya)

	var label := Label.new()
	label.name = "TeksKosong"
	label.text = "Coming soon"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", Color(0.45, 0.62, 0.7, 0.75))
	kad.add_child(label)
	_menu.get_child(0).add_child(kad)
	return kad

# Kad gelap dengan bingkai cyan: sama gaya dengan kad resipi smelter.
func _gaya_kad() -> StyleBoxFlat:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.031, 0.082, 0.13, 0.95)
	gaya.border_color = Color(0.45, 0.92, 1, 0.95)
	gaya.set_border_width_all(1)
	gaya.set_corner_radius_all(3)
	gaya.set_content_margin_all(4.0)
	return gaya

# Butang Craft biru terang seperti butang Craft smelter.
func _gaya_butang_utama(butang: Button) -> void:
	if butang == null:
		return
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.24, 0.64, 0.8, 1.0)
	normal.border_color = Color(0.72, 0.98, 1, 1)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.set_content_margin_all(4.0)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.33, 0.78, 0.95, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.16, 0.5, 0.65, 1.0)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.09, 0.17, 0.22, 1.0)
	disabled.border_color = Color(0.28, 0.45, 0.53, 0.6)
	var fokus := normal.duplicate() as StyleBoxFlat
	fokus.draw_center = false
	fokus.bg_color = Color(0, 0, 0, 0)
	butang.add_theme_stylebox_override("normal", normal)
	butang.add_theme_stylebox_override("hover", hover)
	butang.add_theme_stylebox_override("pressed", pressed)
	butang.add_theme_stylebox_override("disabled", disabled)
	butang.add_theme_stylebox_override("focus", fokus)
	butang.add_theme_color_override("font_color", Color(0.02, 0.09, 0.13, 1))
	butang.add_theme_color_override("font_hover_color", Color(0.01, 0.05, 0.08, 1))
	butang.add_theme_color_override("font_pressed_color", Color(0.75, 0.95, 1, 1))
	butang.add_theme_color_override("font_disabled_color", Color(0.4, 0.52, 0.6, 1))

# Ikon dimuatkan sekali sahaja dan diguna semula oleh kad dan popup bahan.
func _muat_ikon(laluan: String) -> Texture2D:
	if laluan.is_empty():
		return null
	if _cache_ikon.has(laluan):
		return _cache_ikon[laluan]
	if not ResourceLoader.exists(laluan):
		return null
	var tekstur: Texture2D = load(laluan)
	_cache_ikon[laluan] = tekstur
	return tekstur

func _bina_panel_repair() -> void:
	if _menu == null:
		return
	_panel_repair = PANEL_REPAIR.new()
	_menu.get_child(0).add_child(_panel_repair)
	_menu.get_child(0).move_child(_panel_repair, 3)
	_panel_repair.sediakan(self)

# ----------------------------------------------------------
# INTERAKSI KONSOL
# ----------------------------------------------------------
func _input(event: InputEvent) -> void:
	# Satu laluan input sahaja: sentuhan sebenar atau tetikus sebenar. Tetikus
	# tiruan daripada sentuhan ditolak, jadi satu ketukan tidak menjadi dua.
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
		return
	if _menu != null and _menu.visible:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	# Hologram dahulu: ketukan pada hologram mula membina kapal.
	if _hologram_aktif and KOTAK_HOLOGRAM.has_point(_ke_tempatan(pos)):
		if not KetukanDunia.mula_tindakan():
			return
		_ketuk_hologram()
		get_viewport().set_input_as_handled()
		return
	# Kawasan ketukan HANYA konsol dalam PNG, bukan seluruh dinding.
	if not _tap_konsol(pos):
		return
	# Satu tindakan bagi setiap bingkai.
	if not KetukanDunia.mula_tindakan():
		return
	# Konsol hanya membuka menu bila ia menyala (pemain dekat). Jarak disemak
	# semula di sini, bukan hanya nilai bingkai lepas. Ketukan pada konsol
	# padam tetap ditelan supaya pemain tidak berjalan ke arah konsol.
	if _jarak_pemain() > JARAK_NYALA:
		menyala = false
		if _cahaya != null:
			_cahaya.visible = false
		if _sinar != null:
			_sinar.visible = false
		get_viewport().set_input_as_handled()
		return
	_buka_menu()
	get_viewport().set_input_as_handled()

## Ketukan pada konsol dalam PNG.
func _tap_konsol(pos_skrin: Vector2) -> bool:
	return KOTAK_KONSOL.has_point(_ke_tempatan(pos_skrin))

func _ke_tempatan(pos_skrin: Vector2) -> Vector2:
	return to_local(get_viewport().get_canvas_transform().affine_inverse() * pos_skrin)

func _buka_menu() -> void:
	_menu.visible = true
	_segarkan_menu()
	# Sentuhan pembuka tidak boleh terus menekan butang di dalam menu.
	KunciMenuSentuh.kunci(_menu)
	Sfx.mainkan("menu_fabrikasi", -7.0)

func _tutup_menu() -> void:
	_menu.visible = false
	Sfx.mainkan("menu_tutup", -7.0)

# ----------------------------------------------------------
# KAD KAPAL: CRAFT, BATAL, DAN KETUKAN HOLOGRAM
# ----------------------------------------------------------
## Segarkan kad: kiraan bahan (hijau/merah), status dan butang Craft.
func _segarkan_menu() -> void:
	if _butang_craft == null:
		return
	var bp: Dictionary = _bp()
	# Tab pilih kapal: butang blueprint aktif menyala, dan semua tab dikunci
	# semasa hologram menunggu atau semasa kapal sedang dibina.
	for i in _butang_pilih.size():
		var tab: Button = _butang_pilih[i]
		if tab == null or not is_instance_valid(tab):
			continue
		tab.disabled = _membina or _hologram_aktif
		tab.modulate = Color.WHITE if i == _indeks_bp else Color(1.0, 1.0, 1.0, 0.55)
	var kurang: Array[String] = []
	for i in _baris_bahan.size():
		var baris: Dictionary = _baris_bahan[i]
		var ada: int = BahanBinaan.bilangan_tersedia(self, str(baris["id"]))
		var perlu: int = int(baris["perlu"])
		var label: Label = baris["label"]
		if label != null:
			label.text = "%s %d/%d" % [str(baris["nama"]), ada, perlu]
			label.add_theme_color_override("font_color", WARNA_CUKUP if ada >= perlu else WARNA_KURANG)
		if ada < perlu:
			kurang.append("%d %s" % [perlu - ada, str(baris["nama"])])
	if _label_nama != null:
		_label_nama.text = str(bp["nama"])
	if _label_status != null:
		if _membina:
			_label_status.text = "Building..."
			_label_status.tooltip_text = "The ship is being built at the hologram."
			_label_status.add_theme_color_override("font_color", WARNA_MAKLUMAT)
		elif _hologram_aktif:
			_label_status.text = "Hologram ready"
			_label_status.tooltip_text = "Go to the hologram and tap it to build."
			_label_status.add_theme_color_override("font_color", WARNA_MAKLUMAT)
		elif kurang.is_empty():
			_label_status.text = "Ready"
			_label_status.tooltip_text = "Tap Craft to make a hologram."
			_label_status.add_theme_color_override("font_color", WARNA_CUKUP)
		else:
			# Status pendek supaya muat di kanan atas kad; senarai bahan yang
			# kurang ada pada tooltip dan baris bahan merah di bawahnya.
			_label_status.text = "Not enough materials"
			_label_status.tooltip_text = "Need " + ", ".join(kurang)
			_label_status.add_theme_color_override("font_color", WARNA_KURANG)
	_butang_craft.disabled = _membina or _hologram_aktif or not kurang.is_empty()
	_butang_craft.tooltip_text = "" if kurang.is_empty() else "Not enough materials"
	if _butang_batal != null:
		_butang_batal.visible = _hologram_aktif

## Craft: tolak bahan SEKALI sahaja, kemudian munculkan hologram. Kapal belum
## dibina di sini; pemain mesti ketuk hologram itu nanti.
func _on_craft() -> void:
	if _membina or _hologram_aktif:
		return
	var bp: Dictionary = _bp()
	if not BahanBinaan.cukup_bahan(self, bp["kos"]):
		_segarkan_menu()
		return
	if not BahanBinaan.tolak_bahan(self, bp["kos"]):
		_segarkan_menu()
		return
	_bp_hologram = _indeks_bp
	_hologram.texture = _muat_ikon(str(bp["tekstur"]))
	_hologram_aktif = true
	_hologram.visible = true
	_masa_hologram = 0.0
	_bar.visible = false
	_bar.value = 0.0
	set_process(true)
	_segarkan_menu()
	Sfx.mainkan("klik", -7.0)
	_tutup_menu()
	_mesej("Hologram created. Tap it to build.")

## Batal hologram: bahan yang dibayar pada langkah Craft dipulangkan.
## Kerja bina yang sudah bermula tidak boleh dibatalkan.
func _batal_hologram() -> void:
	if not _hologram_aktif or _membina:
		return
	_hologram_aktif = false
	_hologram.visible = false
	_bar.visible = false
	_kemajuan = 0.0
	if _label_tap != null:
		_label_tap.visible = false
	BahanBinaan.pulangkan_senarai(self, BLUEPRINT[_bp_hologram]["kos"], to_global(Vector2(0.0, 4.0)))
	Sfx.mainkan("menu_tutup", -7.0)
	_mesej("Hologram cancelled. Materials returned.")
	_segarkan_menu()

## Ketukan pada hologram: mula bina hanya bila pemain dekat dan tiada kapal
## lain di dalam kilang. Bahan TIDAK ditolak lagi (sudah dibayar pada Craft).
func _ketuk_hologram() -> void:
	if not _hologram_aktif or _membina:
		return
	if _jarak_hologram() > JARAK_HOLOGRAM:
		_mesej("Move closer to the hologram to build.")
		return
	if _ada_kapal_dalam_kilang():
		_mesej("A ship is already in the factory")
		return
	_membina = true
	_kemajuan = 0.0
	_masa_bunyi = 0.0
	_bar.visible = true
	_bar.value = 0.0
	if _label_tap != null:
		_label_tap.visible = false
	set_process(true)
	Sfx.mainkan("klik", -7.0)

func _process(delta: float) -> void:
	if _hologram != null and _hologram.visible:
		_masa_hologram += delta
		_hologram.modulate.a = 0.4 + 0.2 * sin(_masa_hologram * 3.0)
	if not _membina:
		if _hologram == null or not _hologram.visible:
			set_process(false)
		return
	_kemajuan = clampf(_kemajuan + delta / MASA_BINA, 0.0, 1.0)
	if _bar != null:
		_bar.value = _kemajuan
	_masa_bunyi -= delta
	if _masa_bunyi <= 0.0:
		_masa_bunyi = SELA_BUNYI_KERJA
		Sfx.mainkan_di("bina", to_global(Vector2(0.0, 4.0)), -7.0)
	if _kemajuan >= 1.0:
		_selesai_bina()

func _selesai_bina() -> void:
	_membina = false
	_hologram_aktif = false
	_bar.visible = false
	_hologram.visible = false
	if _label_tap != null:
		_label_tap.visible = false
	Sfx.mainkan_di("bina_siap", global_position, -3.0)
	var adegan := load(str(BLUEPRINT[_bp_hologram]["scene"])) as PackedScene
	if adegan == null:
		_mesej("Could not load the ship scene.")
		_segarkan_menu()
		return
	var induk: Node = get_parent()
	if induk == null:
		_mesej("Could not place the ship here.")
		_segarkan_menu()
		return
	var kapal := adegan.instantiate() as Node2D
	induk.add_child(kapal)
	kapal.global_position = to_global(Vector2(0.0, 4.0))
	_mesej("%s built." % str(BLUEPRINT[_bp_hologram]["nama"]))
	_segarkan_menu()

## Mesej ringkas di bawah skrin; hilang sendiri selepas 2.5 saat. Hanya mesej
## terbaru kekal (generasi dikira supaya mesej lama tidak memadam mesej baru).
func _mesej(teks: String) -> void:
	if _pesan == null:
		return
	_gen_pesan += 1
	var gen: int = _gen_pesan
	_pesan.text = teks
	if _kotak_pesan != null:
		_kotak_pesan.visible = true
	await get_tree().create_timer(2.5).timeout
	if not is_instance_valid(self) or _kotak_pesan == null:
		return
	if gen == _gen_pesan:
		_kotak_pesan.visible = false

# ----------------------------------------------------------
# DEMOLISH
# ----------------------------------------------------------
func _on_demolish() -> void:
	DialogSahkan.tanya(self, "DEMOLISH", "Demolish Space Factory?", "Demolish", _roboh)

func _roboh() -> void:
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
	Sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()

func _exit_tree() -> void:
	# Kilang dibuang (demolish atau tukar level) semasa hologram masih menunggu:
	# bahan yang sudah dibayar dipulangkan supaya pemain tidak rugi.
	if _hologram_aktif:
		_hologram_aktif = false
		BahanBinaan.pulangkan_senarai(self, BLUEPRINT[_bp_hologram]["kos"], global_position)

# Kos bina kilang, dipakai oleh BahanBinaan.pulangkan semasa demolish.
func kos_bina() -> Array:
	return [
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon": load("res://scene/Item/0001BasicIronOre/Image_959.png"), "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "diperlukan": 20},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": load("res://scene/Item/0003RawSilica/Image_495.png"), "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "diperlukan": 10},
		{"id": "item_0009", "nama": "Steel", "ikon": load("res://scene/Item/0009Steel/Image_steel.png"), "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "diperlukan": 10},
	]
