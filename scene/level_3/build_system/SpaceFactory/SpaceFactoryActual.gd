extends StaticBody2D

## Kilang angkasa (Space Factory).
##
## Perabot besar 8x8 tile (128 px) yang diletak di angkasa, sama konsep dengan
## panel solar (tidak perlu lantai). Pemain boleh berjalan di dalam dewan ini.
## Konsol di dinding dalam membuka menu blueprint. Bila blueprint dipilih,
## hologram muncul di ruang bina 5x5 di tengah. Tekan Build untuk menolak bahan,
## dan selepas kerja bina siap, kapal sebenar muncul di ruang itu.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PANEL_REPAIR := preload("res://scene/level_3/build_system/PanelRepair.gd")

const TEKSTUR := preload("res://scene/level_3/build_system/SpaceFactory/spac_factory.png")
const TEKSTUR_KONSOL_MATI := preload("res://scene/level_3/build_system/SpaceFactory/konsol_mati.png")
const TEKSTUR_KONSOL_HIDUP := preload("res://scene/level_3/build_system/SpaceFactory/konsol_hidup.png")
const TEKSTUR_KAPAL := preload("res://scene/level_3/build_system/Spaceship/spaceship.png")
const SCENE_KAPAL := "res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn"

## Saiz dewan (tile 16 px).
const SAIZ_DEWAN: float = 128.0
const TEBAL_DINDING: float = 16.0
## Ruang bina hologram 5x5 tile.
const SAIZ_RUANG_BINA: float = 80.0
## Jarak pemain ke tengah kilang untuk menu boleh dibuka (laluan tap dinding).
const JARAK_KONSOL: float = 90.0
## Jarak pemain ke konsol supaya konsol menyala (px).
const JARAK_NYALA: float = 48.0
## Kedudukan konsol: di pangkal dinding dalam atas dewan, di atas lantai.
const POSISI_KONSOL := Vector2(0.0, -24.0)
## Saiz lukisan konsol. 64 px x 0.75 = 48 px, jelas pada skrin telefon.
const SKALA_KONSOL: float = 0.75
## Kotak ketukan konsol (koordinat tempatan badan kilang), ikut rupa 48x48 px.
const KOTAK_KONSOL := Rect2(-24.0, -49.0, 48.0, 50.0)
## Kotak ketukan dinding di atas konsol: laluan lama masih berfungsi.
const KOTAK_DINDING := Rect2(-34.0, -70.0, 68.0, 18.0)
## Susunan lukisan. Lantai di belakang semua, konsol di hadapan lantai.
const Z_LANTAI: int = -2
const Z_KONSOL: int = 2
## Bingkai terang di belakang konsol: kontras terhadap lantai gelap.
const WARNA_BINGKAI_TERANG := Color(0.32, 0.86, 1.0, 1.0)
const WARNA_BINGKAI_SURAM := Color(0.16, 0.42, 0.52, 1.0)
const WARNA_BINGKAI_DALAM := Color(0.07, 0.13, 0.17, 1.0)
const MASA_BINA: float = 3.0
const SELA_BUNYI_KERJA: float = 0.35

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
		"kos": [
			{"id": "item_0009", "nama": "Steel", "diperlukan": 25},
			{"id": "item_0003", "nama": "Raw Silica", "diperlukan": 10},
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
var _senarai_blueprint: VBoxContainer = null
var _butang_bina: Button = null
var _label_kos: Label = null
var _bar: ProgressBar = null
var _pilihan: int = 0
var _membina: bool = false
var _kemajuan: float = 0.0
var _masa_bunyi: float = 0.0
var _hologram: Sprite2D = null
var _masa_hologram: float = 0.0
## Konsol: Area2D untuk ketukan, zon jarak, dan dua sprite (mati / hidup).
var _konsol: Area2D = null
var _zon_nyala: Area2D = null
var _sprite_konsol_mati: Sprite2D = null
var _sprite_konsol_hidup: Sprite2D = null
## Bingkai luar (terang) dan dalam (gelap) di belakang konsol.
var _bingkai_luar: Polygon2D = null
var _bingkai_dalam: Polygon2D = null
## Cahaya lembut di belakang konsol; menyala bila pemain dekat.
var _cahaya: Sprite2D = null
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

	# Konsol (PC) di hadapan dinding dalam atas. Ia Area2D sahaja: layer 0 dan
	# mask 0, jadi ia tidak menyekat pemain, tembakan, mob, dron atau meteorit.
	_konsol = Area2D.new()
	_konsol.name = "Konsol"
	_konsol.position = POSISI_KONSOL
	_konsol.collision_layer = 0
	_konsol.collision_mask = 0
	_konsol.input_pickable = true
	# z_index tinggi: konsol mesti di atas lantai dan bingkai dinding.
	_konsol.z_index = Z_KONSOL
	var bentuk_k := CollisionShape2D.new()
	var segi_k := RectangleShape2D.new()
	segi_k.size = Vector2(36.0, 36.0)
	bentuk_k.shape = segi_k
	_konsol.add_child(bentuk_k)

	# Cahaya lembut di belakang bingkai (hanya satu tekstur gradien).
	var gradien := Gradient.new()
	gradien.set_color(0, Color(0.35, 0.9, 1.0, 0.55))
	gradien.set_color(1, Color(0.35, 0.9, 1.0, 0.0))
	var tex_cahaya := GradientTexture2D.new()
	tex_cahaya.gradient = gradien
	tex_cahaya.fill = GradientTexture2D.FILL_RADIAL
	tex_cahaya.fill_from = Vector2(0.5, 0.5)
	tex_cahaya.fill_to = Vector2(1.0, 0.5)
	tex_cahaya.width = 64
	tex_cahaya.height = 64
	_cahaya = Sprite2D.new()
	_cahaya.name = "CahayaKonsol"
	_cahaya.texture = tex_cahaya
	_cahaya.scale = Vector2(2.0, 2.0)
	_cahaya.z_index = -2
	_cahaya.visible = false
	_konsol.add_child(_cahaya)

	# Bingkai terang: kontras jelas terhadap lantai dewan yang gelap.
	_bingkai_luar = Polygon2D.new()
	_bingkai_luar.name = "BingkaiLuar"
	_bingkai_luar.polygon = PackedVector2Array([
		Vector2(-22.0, -22.0), Vector2(22.0, -22.0),
		Vector2(22.0, 22.0), Vector2(-22.0, 22.0),
	])
	_bingkai_luar.color = WARNA_BINGKAI_SURAM
	_bingkai_luar.z_index = -1
	_konsol.add_child(_bingkai_luar)

	_bingkai_dalam = Polygon2D.new()
	_bingkai_dalam.name = "BingkaiDalam"
	_bingkai_dalam.polygon = PackedVector2Array([
		Vector2(-19.0, -19.0), Vector2(19.0, -19.0),
		Vector2(19.0, 19.0), Vector2(-19.0, 19.0),
	])
	_bingkai_dalam.color = WARNA_BINGKAI_DALAM
	_bingkai_dalam.z_index = -1
	_konsol.add_child(_bingkai_dalam)

	# Dua rupa: lampu padam dan skrin menyala.
	_sprite_konsol_mati = Sprite2D.new()
	_sprite_konsol_mati.name = "KonsolMati"
	_sprite_konsol_mati.texture = TEKSTUR_KONSOL_MATI
	_sprite_konsol_mati.scale = Vector2(SKALA_KONSOL, SKALA_KONSOL)
	_konsol.add_child(_sprite_konsol_mati)

	_sprite_konsol_hidup = Sprite2D.new()
	_sprite_konsol_hidup.name = "KonsolHidup"
	_sprite_konsol_hidup.texture = TEKSTUR_KONSOL_HIDUP
	_sprite_konsol_hidup.scale = Vector2(SKALA_KONSOL, SKALA_KONSOL)
	_sprite_konsol_hidup.visible = false
	_konsol.add_child(_sprite_konsol_hidup)

	# Zon jarak (Area2D, bukan badan fizik): menyala bila pemain masuk.
	# Mask 1 = layer pemain. Layer 0 = tiada apa-apa boleh melanggar zon ini.
	_zon_nyala = Area2D.new()
	_zon_nyala.name = "ZonNyala"
	_zon_nyala.collision_layer = 0
	_zon_nyala.collision_mask = 1
	_zon_nyala.monitoring = true
	var bentuk_z := CollisionShape2D.new()
	var bulatan_z := CircleShape2D.new()
	bulatan_z.radius = JARAK_NYALA
	bentuk_z.shape = bulatan_z
	_zon_nyala.add_child(bentuk_z)
	_konsol.add_child(_zon_nyala)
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

# ----------------------------------------------------------
# PINTU AUTO: lebar bila kapal dekat
# ----------------------------------------------------------
func _physics_process(delta: float) -> void:
	_kemas_kini_pintu(delta)
	_kemas_kini_nyala()

## Konsol menyala bila pemain dalam JARAK_NYALA, padam semula bila pemain jauh.
func _kemas_kini_nyala() -> void:
	if _zon_nyala == null or not is_instance_valid(_zon_nyala):
		return
	var ada_pemain := false
	for badan in _zon_nyala.get_overlapping_bodies():
		if _ialah_pemain(badan):
			ada_pemain = true
			break
	if ada_pemain == menyala:
		return
	menyala = ada_pemain
	if _sprite_konsol_mati != null:
		_sprite_konsol_mati.visible = not menyala
	if _sprite_konsol_hidup != null:
		_sprite_konsol_hidup.visible = menyala
	if _bingkai_luar != null:
		_bingkai_luar.color = WARNA_BINGKAI_TERANG if menyala else WARNA_BINGKAI_SURAM
	if _cahaya != null:
		_cahaya.visible = menyala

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
	_menu.custom_minimum_size = Vector2(200.0, 120.0)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.visible = false
	TemaPerabot.pasang(_menu)
	_lapis.add_child(_menu)

	var susun := VBoxContainer.new()
	susun.add_theme_constant_override("separation", 4)
	_menu.add_child(susun)

	var tajuk := Label.new()
	tajuk.text = "Space Factory"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 11)
	susun.add_child(tajuk)

	var label_bp := Label.new()
	label_bp.text = "BLUEPRINTS"
	label_bp.add_theme_font_size_override("font_size", 7)
	label_bp.add_theme_color_override("font_color", Color(0.62, 0.78, 0.88, 1))
	susun.add_child(label_bp)

	_senarai_blueprint = VBoxContainer.new()
	_senarai_blueprint.name = "SenaraiBlueprint"
	_senarai_blueprint.add_theme_constant_override("separation", 2)
	susun.add_child(_senarai_blueprint)

	var rangka := VBoxContainer.new()
	rangka.add_theme_constant_override("separation", 1)
	for i in BLUEPRINT.size():
		var butang := Button.new()
		butang.name = "Blueprint%d" % i
		butang.text = str(BLUEPRINT[i]["nama"])
		butang.pressed.connect(_pilih_blueprint.bind(i))
		rangka.add_child(butang)
	_senarai_blueprint.add_child(rangka)

	_label_kos = Label.new()
	_label_kos.name = "KosBlueprint"
	_label_kos.add_theme_font_size_override("font_size", 8)
	_label_kos.visible = false
	susun.add_child(_label_kos)

	_bar = ProgressBar.new()
	_bar.name = "BarBina"
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_bar.visible = false
	susun.add_child(_bar)

	var baris := HBoxContainer.new()
	baris.add_theme_constant_override("separation", 4)
	susun.add_child(baris)

	var tutup := Button.new()
	tutup.text = "Close"
	tutup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tutup.pressed.connect(_tutup_menu)
	baris.add_child(tutup)

	var demolish := Button.new()
	demolish.text = "Demolish"
	demolish.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	demolish.pressed.connect(_on_demolish)
	baris.add_child(demolish)

	_butang_bina = Button.new()
	_butang_bina.name = "ButangBina"
	_butang_bina.text = "Build"
	_butang_bina.disabled = true
	_butang_bina.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_bina.pressed.connect(_mula_bina)
	susun.add_child(_butang_bina)

	if Sfx != null and Sfx.has_method("pasang_klik"):
		Sfx.pasang_klik(_menu)

func _bina_panel_repair() -> void:
	if _menu == null:
		return
	_panel_repair = PANEL_REPAIR.new()
	_menu.get_child(0).add_child(_panel_repair)
	_menu.get_child(0).move_child(_panel_repair, 2)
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
	var dalam_konsol: bool = _tap_konsol(pos)
	var dalam_dinding: bool = _tap_dinding(pos)
	if not dalam_konsol and not dalam_dinding:
		return
	# Satu tindakan bagi setiap bingkai.
	if not KetukanDunia.mula_tindakan():
		return
	var boleh_buka: bool = false
	if dalam_konsol:
		# Konsol hanya membuka menu bila ia menyala (pemain dekat).
		# Ketukan pada konsol padam tetap ditelan supaya pemain tidak berjalan
		# ke arah konsol dan bukan membuka menu.
		boleh_buka = menyala
		if not boleh_buka:
			get_viewport().set_input_as_handled()
			return
	else:
		# Laluan lama: tap dinding di atas konsol masih membuka menu yang sama.
		boleh_buka = _dekat_pemain()
	if not boleh_buka:
		return
	_buka_menu()
	get_viewport().set_input_as_handled()

func _dekat_pemain() -> bool:
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	return pemain != null and is_instance_valid(pemain) \
		and global_position.distance_to(pemain.global_position) <= JARAK_KONSOL

## Ketukan pada badan konsol (skrin, kekunci dan tapak).
func _tap_konsol(pos_skrin: Vector2) -> bool:
	return KOTAK_KONSOL.has_point(_ke_tempatan(pos_skrin))

## Ketukan pada dinding di sekeliling konsol (laluan lama, masih berfungsi).
func _tap_dinding(pos_skrin: Vector2) -> bool:
	return KOTAK_DINDING.has_point(_ke_tempatan(pos_skrin))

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
# BLUEPRINT
# ----------------------------------------------------------
func _pilih_blueprint(indeks: int) -> void:
	_pilihan = clampi(indeks, 0, BLUEPRINT.size() - 1)
	_hologram.visible = true
	_masa_hologram = 0.0
	set_process(true)
	Sfx.mainkan("klik", -7.0)
	_segarkan_menu()

func _segarkan_menu() -> void:
	if _butang_bina == null:
		return
	var bp: Dictionary = BLUEPRINT[_pilihan]
	var teks := ""
	var cukup := true
	for bahan in bp["kos"]:
		var ada: int = BahanBinaan.bilangan_tersedia(self, str(bahan["id"]))
		var perlu: int = int(bahan["diperlukan"])
		teks += "%s %d/%d\n" % [str(bahan["nama"]), ada, perlu]
		if ada < perlu:
			cukup = false
	_label_kos.text = teks.strip_edges()
	_butang_bina.disabled = _membina or not cukup
	_butang_bina.tooltip_text = "" if cukup else "Not enough materials"

func _mula_bina() -> void:
	if _membina:
		return
	var bp: Dictionary = BLUEPRINT[_pilihan]
	if not BahanBinaan.cukup_bahan(self, bp["kos"]):
		_segarkan_menu()
		return
	if not BahanBinaan.tolak_bahan(self, bp["kos"]):
		return
	_membina = true
	_kemajuan = 0.0
	_masa_bunyi = 0.0
	_bar.visible = true
	_bar.value = 0.0
	_butang_bina.disabled = true
	set_process(true)

func _process(delta: float) -> void:
	if _hologram != null and _hologram.visible:
		_masa_hologram += delta
		_hologram.modulate.a = 0.4 + 0.2 * sin(_masa_hologram * 3.0)
	if not _membina:
		if not _hologram.visible:
			set_process(false)
		return
	_kemajuan = clampf(_kemajuan + delta / MASA_BINA, 0.0, 1.0)
	_bar.value = _kemajuan
	_masa_bunyi -= delta
	if _masa_bunyi <= 0.0:
		_masa_bunyi = SELA_BUNYI_KERJA
		Sfx.mainkan_di("bina", to_global(Vector2(0.0, SAIZ_RUANG_BINA * 0.5)), -7.0)
	if _kemajuan >= 1.0:
		_selesai_bina()

func _selesai_bina() -> void:
	_membina = false
	_bar.visible = false
	_hologram.visible = false
	Sfx.mainkan_di("bina_siap", global_position, -3.0)
	var adegan := load(SCENE_KAPAL) as PackedScene
	if adegan == null:
		return
	var induk: Node = get_parent()
	var kapal := adegan.instantiate() as Node2D
	if induk == null:
		return
	induk.add_child(kapal)
	kapal.global_position = to_global(Vector2(0.0, 4.0))
	_segarkan_menu()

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
	pass

# Kos bina kilang, dipakai oleh BahanBinaan.pulangkan semasa demolish.
func kos_bina() -> Array:
	return [
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon": load("res://scene/Item/0001BasicIronOre/Image_959.png"), "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "diperlukan": 20},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": load("res://scene/Item/0003RawSilica/Image_495.png"), "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "diperlukan": 10},
		{"id": "item_0009", "nama": "Steel", "ikon": load("res://scene/Item/0009Steel/Image_steel.png"), "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "diperlukan": 10},
	]
