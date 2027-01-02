extends Node2D

## Rancangan (plan) perabot: preview kekal hijau di tempat yang ditanda tanpa
## menolak bahan. Bila pemain dekat dan ketuk rancangan, kad maklumat terbuka:
## nama perabot, penerangan ringkas, bahan (ada/perlu) dan keperluan kuasa.
## Butang Build hanya aktif bila semua bahan cukup; ketika itulah bahan
## ditolak dan perabot sebenar didirikan.
##
## Skrip ini anak kepada preview perabot (BuildPreview.gd, fabricator_preview.gd,
## SolarModule.gd). Semua data dibaca daripada preview melalui property sedia ada
## (sprite, area_penderia, data_mats_terekstrak, nama_bangunan,
## fail_bangunan_sebenar_tscn, penerangan_bangunan, keperluan_kuasa,
## hasilan_kuasa), jadi tiada preview perlu diubah selain mencipta nod ini.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")

## Jarak pemain ke rancangan untuk kad boleh dibuka.
const JARAK_DEKAT: float = 26.0
## Toleransi tap di luar tapak supaya plan kecil mudah disentuh.
const TOLERANSI_TAPAK: float = 8.0
## Kumpulan preview yang sudah menjadi rancangan diletak. Digunakan untuk
## menghalang plan baharu bertindih dengan plan sedia ada.
const KUMPULAN_RANCANGAN: String = "RancanganPerabotDiletak"
## Layer 5 (nilai 16) khas untuk halangan rancangan: hanya pemain ada layer
## ini dalam collision_mask-nya. Peluru, musuh dan objek lain menembusinya.
const LAYER_HALANG_PEMAIN: int = 16
## Masa membina selepas butang Build ditekan, sama dengan dinding/lantai.
const MASA_BINA: float = 0.9
## Ketukan bunyi kerja diulang setiap jarak ini selagi membina.
const JARAK_BUNYI_KERJA: float = 0.26
const ISIPADU_BUNYI_KERJA: float = -7.0
const ISIPADU_BUNYI_SIAP: float = -3.0

## Bar kemajuan kecil di atas rancangan semasa perabot didirikan.
class BarBina extends Node2D:
	var kemajuan: float = 0.0

	func _draw() -> void:
		var lebar: float = 16.0
		var tinggi: float = 3.0
		var asas := Rect2(Vector2(-lebar * 0.5, 0.0), Vector2(lebar, tinggi))
		draw_rect(asas, Color(0.05, 0.15, 0.05, 0.85))
		var isi := Rect2(asas.position, Vector2(lebar * clampf(kemajuan, 0.0, 1.0), tinggi))
		draw_rect(isi, Color(0.45, 1.0, 0.55, 0.95))

	func set_kemajuan(nilai: float) -> void:
		kemajuan = nilai
		queue_redraw()

## Hijau pekat = rancangan sudah ditanda; hijau terang = pemain dekat.
const WARNA_RANCANG: Color = Color(0.3, 1.0, 0.3, 0.72)
const WARNA_DEKAT: Color = Color(0.5, 1.0, 0.55, 0.95)
const WARNA_CUKUP: Color = Color(0.55, 1.0, 0.6, 1.0)
const WARNA_KURANG: Color = Color(1.0, 0.42, 0.38, 1.0)
const WARNA_TEKS_REDUP: Color = Color(0.62, 0.78, 0.88, 1.0)

var aktif: bool = false

var _dekat: bool = false
var _terbuka: bool = false
var _lapis: CanvasLayer
var _akar: Control
var _kad: PanelContainer
var _butang_bina: Button
var _baris: Array[Dictionary] = []
var _kunci_bahan: String = ""
# Halangan fizikal rancangan: hanya pemain terlanggar, benda lain tembus.
var _badan_halang: StaticBody2D = null
# Kemajuan pembinaan selepas Build ditekan (bar + bunyi kerja).
var _membina: bool = false
var _mp_bina_inverter: bool = false
var _mp_bina_solar: bool = false
var _mp_bina_smelter: bool = false
var _mp_bina_kitchen: bool = false
var _mp_bina_charging_station: bool = false
var _mp_bina_fabricator: bool = false
var _mp_bina_storage: bool = false
var _mp_bina_turret: bool = false
var _mp_bina_research: bool = false
var _mp_bina_factory: bool = false
var _mp_bina_upgrade_station: bool = false
var _mp_bina_oxygen_diffuser: bool = false
var _mp_bina_bee_hive: bool = false
var _mp_pending: bool = false

func reset_bina_mp() -> void:
	if not _mp_bina_inverter and not _mp_bina_solar and not _mp_bina_smelter and not _mp_bina_kitchen and not _mp_bina_charging_station and not _mp_bina_fabricator and not _mp_bina_storage and not _mp_bina_turret and not _mp_bina_research and not _mp_bina_factory and not _mp_bina_upgrade_station and not _mp_bina_oxygen_diffuser and not _mp_bina_bee_hive and not _membina and not _mp_pending:
		return
	_membina = false
	_mp_bina_inverter = false
	_mp_bina_solar = false
	_mp_bina_smelter = false
	_mp_bina_kitchen = false
	_mp_bina_charging_station = false
	_mp_bina_fabricator = false
	_mp_bina_storage = false
	_mp_bina_turret = false
	_mp_bina_research = false
	_mp_bina_factory = false
	_mp_bina_upgrade_station = false
	_mp_bina_oxygen_diffuser = false
	_mp_bina_bee_hive = false
	_mp_pending = false
	_buang_bar_bina()
	_buang_halang_pemain()
	remove_from_group(&"AksiSekatGerak")
var _kemajuan: float = 0.0
var _masa_bunyi: float = 0.0
var _bar_bina: Node2D = null

func _ready() -> void:
	set_process(false)
	set_process_input(false)

## Pemain dalam kapal tidak boleh dekat/akses plan perabot atau mula/teruskan
## pembinaan, dalam SP dan MP.
func _dalam_kapal_bina() -> bool:
	return KetukanDunia.pemain_dalam_kapal(self)

# ==========================================================
# 🟢 MOD RANCANGAN (selepas preview diletak)
# ==========================================================
# Dipanggil oleh BuildManager selepas pemain tap/klik tempat yang sah, dan
# oleh SaveManager semasa plan dipulihkan daripada fail simpanan.
## Return true bila rancangan berjaya diletak. Gagal bila tempat itu sudah
## diduduki rancangan lain (dua plan tak boleh bertindih). bunyi=false dipakai
## semasa load supaya plan yang dipulihkan tidak berbunyi.
func mulakan(bunyi: bool = true, hantar_server: bool = true) -> bool:
	if aktif:
		return true
	var p := get_parent()
	if p == null or not (p is Node2D):
		return false

	var sprite = p.get("sprite")
	if sprite is Sprite2D and sprite.texture == null:
		return false

	if bertindih_rancangan_lain(p):
		return false

	# Zon larangan bina (contoh: dalam Space Factory). Penjaga terakhir: walaupun
	# preview terlepas imbasan, rancangan tetap tidak boleh diletak dalam zon.
	var area_p = p.get("area_penderia")
	var tapak_body := JADUAL.tapak_preview(p as Node2D)
	if tapak_body.has_area():
		if ZonBinaan.rect_kena_zon(p.get_world_2d(), tapak_body):
			print("RancanganPerabot: tapak dalam zon larangan bina")
			return false
	elif area_p is Area2D and ZonBinaan.tapak_kena_zon(area_p):
		print("RancanganPerabot: tapak dalam zon larangan bina")
		return false

	aktif = true
	var rotasi: int = JADUAL.rotasi_preview(p)
	_dekat = false
	p.add_to_group(KUMPULAN_RANCANGAN)
	_pasang_halang_pemain(p)
	_warna_rancang()
	# Bunyi yang sama dengan plan wall/floor/door: pemain terus tahu plan diterima.
	if bunyi:
		Sfx.mainkan_di("rancang_ok", p.global_position, -7.0)
	# Multiplayer: simpan plan di server supaya kekal selepas reconnect.
	if hantar_server and NetworkManager.aktif and not NetworkManager.mod_server:
		var v = p.get("fail_bangunan_sebenar_tscn")
		var laluan := "" if v == null else str(v)
		if laluan.contains("OxygenDiffuser"):
			NetworkManager.send({"type": "oxygen_diffuser_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})

		if laluan.contains("BeeHive"):
			NetworkManager.send({"type": "bee_hive_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("PowerInverter"):
			NetworkManager.send({"type": "inverter_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("SolarModule"):
			NetworkManager.send({"type": "solar_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("Smelter"):
			NetworkManager.send({"type": "smelter_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("Kitchen"):
			NetworkManager.send({"type": "kitchen_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("ChargingStation"):
			NetworkManager.send({"type": "charging_station_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("Fabricator"):
			NetworkManager.send({"type": "fabricator_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("UpgradeStation"):
			NetworkManager.send({"type": "upgrade_station_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("Storage"):
			NetworkManager.send({"type": "storage_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("Turret"):
			NetworkManager.send({"type": "turret_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("ResearchTable"):
			NetworkManager.send({"type": "research_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})
		if laluan.contains("SpaceFactory"):
			NetworkManager.send({"type": "factory_plan", "x": p.global_position.x, "y": p.global_position.y, "rot": rotasi})

	# Senarai bahan terapung dan butang ✓/✗ preview disembunyi: selepas ini
	# maklumat ada dalam kad, bukan lagi di bawah hologram.
	var bekas = p.get("bekas_ui_utama")
	if bekas is Control:
		bekas.visible = false
	var label_info = p.get("label_info")
	if label_info is Label:
		label_info.text = ""
		p.set("teks_info_ditulis", "")

	# Preview selesai: hentikan imbasan fizik preview (kekal hijau).
	var area = p.get("area_penderia")
	if area is Area2D:
		area.monitoring = false
		area.monitorable = false

	set_process(true)
	set_process_input(true)
	return true

func _process(delta: float) -> void:
	if _dalam_kapal_bina():
		if _dekat:
			_dekat = false
			_warna_rancang()
		if _terbuka:
			tutup_kad()
		# Batal kerja bina tempatan yang sedang berjalan; plan kekal.
		reset_bina_mp()
		if aktif and not is_processing():
			set_process(true)
		return
	# Sedang membina: kad sudah ditutup, hanya bar kemajuan di dunia.
	if _membina:
		_kemas_kini_pembinaan(delta)
		return
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	var dekat: bool = pemain != null and is_instance_valid(pemain) \
		and global_position.distance_to(pemain.global_position) <= _jarak_dekat()
	if dekat != _dekat:
		_dekat = dekat
		_warna_rancang()
	if not _terbuka:
		return
	if not _dekat:
		tutup_kad()
		return
	# Bahan boleh berubah semasa kad dibuka (craft, buang item).
	_segarkan_bahan()

func _warna_rancang() -> void:
	var sprite = get_parent().get("sprite")
	if sprite is Sprite2D:
		sprite.modulate = WARNA_DEKAT if _dekat else WARNA_RANCANG

# Jarak dekat ikut saiz perabot. Perabot besar (contoh kilang angkasa 8x8)
# menetapkan "jarak_dekat" sendiri; perabot kecil kekal 26 px.
func _jarak_dekat() -> float:
	var p := get_parent()
	if p != null and "jarak_dekat" in p:
		return maxf(JARAK_DEKAT, float(p.get("jarak_dekat")))
	return JARAK_DEKAT

# ==========================================================
# 👆 SENTUH / KLIK RANCANGAN
# ==========================================================
# Guna _input (bukan _unhandled_input) kerana AstroStateMachine menandakan tap
# dunia sebagai handled lebih awal. Tap yang mula di atas UI dikecualikan.
func _input(event: InputEvent) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if not aktif or _terbuka or _membina or _dalam_kapal_bina():
		return
	if BuildManager.mod_pembinaan or BuildGrid.mod_aktif:
		return
	var pos_skrin := Vector2(-1.0, -1.0)
	if event is InputEventScreenTouch and event.pressed:
		pos_skrin = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos_skrin = event.position
	else:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	if not _dekat or not _dalam_tapak(pos_skrin):
		return
	buka_kad()
	get_viewport().set_input_as_handled()

func _dalam_tapak(pos_skrin: Vector2) -> bool:
	var sprite = get_parent().get("sprite")
	if not (sprite is Sprite2D) or sprite.texture == null:
		return false
	var kotak: Rect2 = sprite.get_rect()
	var xf: Transform2D = sprite.global_transform
	var sudut := [
		xf * kotak.position,
		xf * Vector2(kotak.end.x, kotak.position.y),
		xf * kotak.end,
		xf * Vector2(kotak.position.x, kotak.end.y),
	]
	var min_v: Vector2 = sudut[0]
	var maks_v: Vector2 = sudut[0]
	for t in sudut:
		min_v = min_v.min(t)
		maks_v = maks_v.max(t)
	var dunia: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * pos_skrin
	return Rect2(min_v, maks_v - min_v).grow(TOLERANSI_TAPAK).has_point(dunia)

# ==========================================================
# 📐 SEMAKAN PERTINDIHAN
# ==========================================================
# Tapak dunia (AABB) sesebuah preview daripada bentuk kolider Area2D-nya.
# Bentuk kolider digunakan supaya sama dengan semakan zon bina; sprite jadi
# sandaran kalau tiada kolider.
static func tapak_dunia(nod: Node) -> Rect2:
	# Sentiasa guna footprint body grid, bukan area trigger yang lebih besar.
	var kunci := JADUAL.kunci_daripada_nod(nod)
	if not kunci.is_empty() and nod is Node2D:
		var n2 := nod as Node2D
		var saiz := JADUAL.saiz_dunia(kunci, JADUAL.rotasi_preview(nod))
		if saiz.x > 0.0 and saiz.y > 0.0:
			return Rect2(n2.global_position - saiz * 0.5, saiz)
	var hasil := Rect2()
	var ada: bool = false
	var area = nod.get("area_penderia")
	if area is Area2D and is_instance_valid(area):
		for anak in _semua_kolider(area):
			if not (anak is CollisionShape2D) or anak.shape == null:
				continue
			var bentuk := anak as CollisionShape2D
			var setempat: Rect2 = bentuk.shape.get_rect()
			var kotak := _aabb_dari_transform(setempat, bentuk.global_transform)
			hasil = kotak if not ada else hasil.merge(kotak)
			ada = true
	if ada:
		return hasil

	var sprite = nod.get("sprite")
	if sprite is Sprite2D and sprite.texture != null:
		return _aabb_dari_transform(sprite.get_rect(), sprite.global_transform)
	return hasil

static func _semua_kolider(nod: Node) -> Array[Node]:
	var senarai: Array[Node] = []
	for anak in nod.get_children():
		if anak is CollisionShape2D:
			senarai.append(anak)
		else:
			senarai.append_array(_semua_kolider(anak))
	return senarai

static func _aabb_dari_transform(kotak: Rect2, xf: Transform2D) -> Rect2:
	var sudut := [
		xf * kotak.position,
		xf * Vector2(kotak.end.x, kotak.position.y),
		xf * kotak.end,
		xf * Vector2(kotak.position.x, kotak.end.y),
	]
	var min_v: Vector2 = sudut[0]
	var maks_v: Vector2 = sudut[0]
	for t in sudut:
		min_v = min_v.min(t)
		maks_v = maks_v.max(t)
	return Rect2(min_v, maks_v - min_v)

# Adakah tapak preview ini bertindih dengan rancangan yang sudah diletak?
static func bertindih_rancangan_lain(nod: Node) -> bool:
	var tapak := tapak_dunia(nod)
	if tapak.size.x <= 0.0 or tapak.size.y <= 0.0:
		return false
	for lain in nod.get_tree().get_nodes_in_group(KUMPULAN_RANCANGAN):
		if lain == nod or not is_instance_valid(lain):
			continue
		# Nod yang sedang queue_free (cth. dibuang semasa snapshot join)
		# tidak boleh menyekat rancangan baharu.
		if lain.is_queued_for_deletion():
			continue
		var tapak_lain := tapak_dunia(lain)
		if tapak_lain.size.x <= 0.0 or tapak_lain.size.y <= 0.0:
			continue
		if JADUAL.tapak_bertindih_sel(tapak, tapak_lain):
			return true
	return false

# ==========================================================
# 🪪 KAD MAKLUMAT
# ==========================================================
func buka_kad() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if not aktif or _dalam_kapal_bina():
		return
	_bina_kad_jika_perlu()
	_segarkan_bahan()
	_terbuka = true
	_lapis.visible = true
	Sfx.mainkan("menu_relau", -7.0)

func tutup_kad() -> void:
	_terbuka = false
	if is_instance_valid(_lapis):
		_lapis.visible = false

func _bina_kad_jika_perlu() -> void:
	if is_instance_valid(_kad):
		return
	_lapis = CanvasLayer.new()
	_lapis.name = "KadRancangan"
	_lapis.layer = 100
	_lapis.visible = false
	add_child(_lapis)

	# Lapisan penuh lutsinar: tap di luar kad menutup kad, dan input dunia
	# tidak tembus semasa kad dibuka.
	_akar = Control.new()
	_akar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_akar.mouse_filter = Control.MOUSE_FILTER_STOP
	_akar.gui_input.connect(_on_akar_input)
	_lapis.add_child(_akar)

	var pusat := CenterContainer.new()
	pusat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pusat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_akar.add_child(pusat)

	_kad = PanelContainer.new()
	_kad.name = "Kad"
	_kad.custom_minimum_size = Vector2(236.0, 0.0)
	_kad.mouse_filter = Control.MOUSE_FILTER_STOP
	TemaPerabot.pasang(_kad)
	pusat.add_child(_kad)

	var susun := VBoxContainer.new()
	susun.add_theme_constant_override("separation", 5)
	_kad.add_child(susun)

	# Tajuk kad: nama perabot (butang tutup duduk di bawah, sama macam panel
	# perabot lain).
	var judul := Label.new()
	judul.text = _nama_perabot()
	judul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	judul.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	judul.add_theme_font_size_override("font_size", 12)
	susun.add_child(judul)

	var penerangan := Label.new()
	penerangan.text = _teks_penerangan()
	penerangan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	penerangan.add_theme_font_size_override("font_size", 8)
	penerangan.add_theme_color_override("font_color", WARNA_TEKS_REDUP)
	susun.add_child(penerangan)

	var tajuk_bahan := Label.new()
	tajuk_bahan.text = "MATERIALS"
	tajuk_bahan.add_theme_font_size_override("font_size", 7)
	tajuk_bahan.add_theme_color_override("font_color", WARNA_TEKS_REDUP)
	susun.add_child(tajuk_bahan)

	_baris.clear()
	for data in _senarai_bahan():
		if typeof(data) == TYPE_DICTIONARY:
			susun.add_child(_bina_baris_bahan(data))

	var kuasa := Label.new()
	kuasa.text = _teks_kuasa()
	kuasa.add_theme_font_size_override("font_size", 8)
	kuasa.add_theme_color_override("font_color", WARNA_TEKS_REDUP)
	susun.add_child(kuasa)

	var butang := HBoxContainer.new()
	butang.add_theme_constant_override("separation", 6)
	susun.add_child(butang)

	var batal := Button.new()
	batal.text = "Cancel"
	batal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	batal.pressed.connect(_tanya_batal_rancangan)
	butang.add_child(batal)

	_butang_bina = Button.new()
	_butang_bina.text = "Build"
	_butang_bina.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_butang_bina.pressed.connect(_bina_sekarang)
	butang.add_child(_butang_bina)

	# Butang tutup sama macam panel perabot lain: butang "Close" selebar kad
	# di bawah sekali. Ia cuma menutup kad; plan kekal di dunia.
	var tutup := Button.new()
	tutup.text = "Close"
	tutup.tooltip_text = "Close"
	tutup.focus_mode = Control.FOCUS_NONE
	# Tiada override saiz: butang ini ikut tema kad, jadi tinggi dan saiz
	# fonnya sama dengan butang Cancel plan / Build.
	tutup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tutup.pressed.connect(tutup_kad)
	susun.add_child(tutup)

func _bina_baris_bahan(data: Dictionary) -> HBoxContainer:
	var baris := HBoxContainer.new()
	baris.add_theme_constant_override("separation", 4)

	var ikon := TextureRect.new()
	ikon.custom_minimum_size = Vector2(14.0, 14.0)
	ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tekstur = data.get("ikon")
	if tekstur is Texture2D:
		ikon.texture = tekstur
	baris.add_child(ikon)

	var nama := Label.new()
	nama.text = str(data.get("nama", ""))
	nama.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nama.add_theme_font_size_override("font_size", 9)
	baris.add_child(nama)

	var jumlah := Label.new()
	jumlah.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	jumlah.custom_minimum_size = Vector2(46.0, 0.0)
	jumlah.add_theme_font_size_override("font_size", 9)
	baris.add_child(jumlah)

	_baris.append({
		"id": str(data.get("id", "")),
		"nama": str(data.get("nama", "")),
		"perlu": int(data.get("diperlukan", 0)),
		"label": jumlah,
	})
	return baris

func _on_akar_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if tap:
		tutup_kad()

# Kira semula "ada / perlu" setiap baris dan hidupkan butang Build hanya bila
# semua bahan cukup. Butang kelabu (disabled) = bahan belum cukup.
func _segarkan_bahan() -> void:
	if not is_instance_valid(_butang_bina):
		return
	var sumber := get_parent()
	var cukup := true
	var kunci := ""
	for baris in _baris:
		var perlu: int = int(baris.get("perlu", 0))
		var ada: int = BahanBinaan.bilangan_tersedia(sumber, str(baris.get("id", "")))
		kunci += "%s:%d/%d;" % [str(baris.get("id", "")), ada, perlu]
		if ada < perlu:
			cukup = false
	# Teks tidak ditulis semula setiap frame selagi jumlah bahan sama.
	if kunci == _kunci_bahan:
		return
	_kunci_bahan = kunci
	for baris in _baris:
		var perlu: int = int(baris.get("perlu", 0))
		var ada: int = BahanBinaan.bilangan_tersedia(sumber, str(baris.get("id", "")))
		var label = baris.get("label")
		if label is Label:
			label.text = "%d / %d" % [ada, perlu]
			label.add_theme_color_override("font_color", WARNA_CUKUP if ada >= perlu else WARNA_KURANG)
	_butang_bina.disabled = not cukup
	_butang_bina.tooltip_text = "" if cukup else "Not enough materials"

# ==========================================================
# 🔨 BINA / BATAL
# ==========================================================
# Build ditekan: kad terus ditutup, bahan ditolak, kemudian kerja bina berjalan
# di dunia dengan bar kemajuan dan bunyi kerja (sama macam dinding/lantai).
func _bina_sekarang() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	var p := get_parent()
	if p == null or not (p is Node2D) or _membina or _mp_pending or _dalam_kapal_bina():
		return
	# Bahan boleh datang dari beg atau dari Storage dalam zon bina yang sama.
	var kos: Array = []
	for baris in _baris:
		kos.append({
			"id": str(baris.get("id", "")),
			"diperlukan": int(baris.get("perlu", 0)),
		})
	var laluan := str(p.get("fail_bangunan_sebenar_tscn"))
	if load(laluan) == null:
		return

	# Multiplayer: inverter/solar/smelter bina server-authoritative. Klien main animasi/bunyi
	# seperti singleplayer, kemudian hantar permintaan ke server. Server potong bahan dan spawn.
	var mp_solar := laluan.contains("SolarModule")
	var mp_inv := laluan.contains("PowerInverter")
	var mp_smelter := laluan.contains("Smelter")
	var mp_kitchen := laluan.contains("Kitchen")
	var mp_charging := laluan.contains("ChargingStation")
	var mp_fabricator := laluan.contains("Fabricator")
	var mp_upgrade_station := laluan.contains("UpgradeStation")
	var mp_storage := laluan.contains("Storage")
	var mp_turret := laluan.contains("Turret")
	var mp_research := laluan.contains("ResearchTable")
	var mp_factory := laluan.contains("SpaceFactory")
	var mp_diffuser := laluan.contains("OxygenDiffuser")
	var mp_bee_hive := laluan.contains("BeeHive")
	if NetworkManager.aktif and not NetworkManager.mod_server and (mp_solar or mp_inv or mp_smelter or mp_kitchen or mp_charging or mp_fabricator or mp_upgrade_station or mp_storage or mp_turret or mp_research or mp_factory or mp_diffuser or mp_bee_hive):
		tutup_kad()
		_membina = true
		if mp_inv:
			_mp_bina_inverter = true
		elif mp_solar:
			_mp_bina_solar = true
		elif mp_smelter:
			_mp_bina_smelter = true
		elif mp_kitchen:
			_mp_bina_kitchen = true
		elif mp_charging:
			_mp_bina_charging_station = true
		elif mp_fabricator:
			_mp_bina_fabricator = true
		elif mp_upgrade_station:
			_mp_bina_upgrade_station = true
		elif mp_turret:
			_mp_bina_turret = true
		elif mp_research:
			_mp_bina_research = true
		elif mp_factory:
			_mp_bina_factory = true
		elif mp_bee_hive:
			_mp_bina_bee_hive = true
		elif mp_diffuser:
			_mp_bina_oxygen_diffuser = true
		else:
			_mp_bina_storage = true
		add_to_group(&"AksiSekatGerak")
		_kemajuan = 0.0
		_masa_bunyi = 0.0
		_pasang_bar_bina()
		_bunyi("bina", ISIPADU_BUNYI_KERJA)
		set_process(true)
		return

	# Semak semua dahulu, baru tolak: tiada bahan ditolak separuh jalan.
	if not BahanBinaan.cukup_bahan(p, kos):
		_segarkan_bahan()
		return

	tutup_kad()
	if not BahanBinaan.tolak_bahan(p, kos):
		return

	_membina = true
	# Bina perabot berjalan: pemain berhenti sampai kerja siap.
	add_to_group(&"AksiSekatGerak")
	_kemajuan = 0.0
	_masa_bunyi = 0.0
	_pasang_bar_bina()
	_bunyi("bina", ISIPADU_BUNYI_KERJA)
	# Multiplayer: beritahu server mula kerja supaya pemain lain dengar bunyi
	# ketukan bina yang sama (pemain ini sudah main tempatan).
	if NetworkManager.aktif and not NetworkManager.mod_server:
		var induk_bina := get_parent()
		if induk_bina is Node2D:
			NetworkManager.send({
				"type": "bina_mula",
				"x": (induk_bina as Node2D).global_position.x,
				"y": (induk_bina as Node2D).global_position.y,
			})
	set_process(true)

func _pasang_bar_bina() -> void:
	if is_instance_valid(_bar_bina):
		return
	_bar_bina = BarBina.new()
	_bar_bina.name = "BarBina"
	_bar_bina.position = Vector2(0.0, -12.0)
	add_child(_bar_bina)

func _buang_bar_bina() -> void:
	if is_instance_valid(_bar_bina):
		_bar_bina.queue_free()
	_bar_bina = null

func _kemas_kini_pembinaan(delta: float) -> void:
	if get_parent() == null or _dalam_kapal_bina():
		return
	_kemajuan = clampf(_kemajuan + delta / MASA_BINA, 0.0, 1.0)
	_masa_bunyi -= delta
	if _masa_bunyi <= 0.0:
		_masa_bunyi = JARAK_BUNYI_KERJA
		_bunyi("bina", ISIPADU_BUNYI_KERJA)
	if is_instance_valid(_bar_bina):
		_bar_bina.set_kemajuan(_kemajuan)
	if _kemajuan < 1.0:
		return
	_selesai_bina()

func _selesai_bina() -> void:
	if _dalam_kapal_bina():
		reset_bina_mp()
		if aktif:
			set_process(true)
		return
	_membina = false
	# Kerja siap: pemain boleh bergerak semula.
	remove_from_group(&"AksiSekatGerak")
	_buang_bar_bina()
	_buang_halang_pemain()
	var p := get_parent()
	if p == null or not (p is Node2D):
		return
	var rotasi: int = JADUAL.rotasi_preview(p)
	var laluan := str(p.get("fail_bangunan_sebenar_tscn"))
	var induk: Node = p.get_parent()
	var pos: Vector2 = p.global_position
	# Multiplayer inverter: hantar ke server selepas animasi. Jangan spawn lokal, jangan tolak bahan.
	if _mp_bina_inverter and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("PowerInverter"):
		_mp_bina_inverter = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "inverter_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer solar: sama macam inverter.
	if _mp_bina_solar and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("SolarModule"):
		_mp_bina_solar = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "solar_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer smelter: sama macam inverter/solar.
	if _mp_bina_smelter and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("Smelter"):
		_mp_bina_smelter = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "smelter_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer kitchen: sama macam smelter/fabricator.
	if _mp_bina_kitchen and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("Kitchen"):
		_mp_bina_kitchen = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "kitchen_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer charging station: sama macam inverter/solar/smelter.
	if _mp_bina_charging_station and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("ChargingStation"):
		_mp_bina_charging_station = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "charging_station_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer fabricator: sama macam inverter/solar/smelter/charging.
	if _mp_bina_fabricator and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("Fabricator"):
		_mp_bina_fabricator = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "fabricator_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer upgrade station: server sahkan bahan/bagian dan spawn stesen.
	if _mp_bina_upgrade_station and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("UpgradeStation"):
		_mp_bina_upgrade_station = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "upgrade_station_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer storage: server sahkan bahan/bagian dan spawn Storage dikongsi.
	if _mp_bina_storage and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("Storage"):
		_mp_bina_storage = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "storage_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer turret: server sahkan bahan/bagian dan spawn Turret dikongsi.
	if _mp_bina_turret and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("Turret"):
		_mp_bina_turret = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "turret_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer research table: server sahkan bahan/bagian dan spawn meja.
	if _mp_bina_research and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("ResearchTable"):
		_mp_bina_research = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "research_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer space factory: server sahkan bahan/bagian dan spawn kilang.
	if _mp_bina_factory and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("SpaceFactory"):
		_mp_bina_factory = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "factory_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return

	# Multiplayer Bee Hive: server sahkan unlock, kos dan spawn perabot.
	if _mp_bina_bee_hive and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("BeeHive"):
		_mp_bina_bee_hive = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "bee_hive_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	# Multiplayer oxygen diffuser: server sahkan bahan/bagian dan spawn perabot.
	if _mp_bina_oxygen_diffuser and NetworkManager.aktif and not NetworkManager.mod_server and laluan.contains("OxygenDiffuser"):
		_mp_bina_oxygen_diffuser = false
		_membina = false
		_mp_pending = true
		set_process(false)
		NetworkManager.send({"type": "oxygen_diffuser_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
		return
	var scene := load(laluan) as PackedScene
	if scene == null or induk == null:
		p.queue_free()
		return
	var bangunan := scene.instantiate() as Node2D
	induk.add_child(bangunan)
	bangunan.global_position = pos
	JADUAL.guna_putaran(bangunan, rotasi)
	# Perabot siap didirikan: bunyi dan popup bahan yang sama seperti preview lama.
	_bunyi("bina_siap", ISIPADU_BUNYI_SIAP)
	BahanBinaan.papar_iklan(_senarai_bahan(), pos + Vector2(0.0, -10.0), bangunan, -1)
	PowerGrid.tanda_kotor_semua("bina_atau_roboh")
	p.queue_free()

# ----------------------------------------------------------
# 🧱 HALANGAN RANCANGAN (PEMAIN SAHAJA)
# ----------------------------------------------------------
# Rancangan yang sudah diletak menghalang pemain berjalan menembusinya.
# Layer 16 tidak ada dalam mask peluru, musuh atau objek lain, jadi semuanya
# masih boleh melaluinya; plan lain pun tidak terkesan (semakan tindihan guna
# kumpulan, bukan fizik).
func _pasang_halang_pemain(p: Node2D) -> void:
	if is_instance_valid(_badan_halang):
		return
	var tapak := tapak_dunia(p)
	var saiz := tapak.size
	if saiz.x <= 0.0 or saiz.y <= 0.0:
		saiz = Vector2(14.0, 14.0)
	var badan := StaticBody2D.new()
	badan.name = "HalangPemain"
	badan.collision_layer = LAYER_HALANG_PEMAIN
	badan.collision_mask = 0
	var bentuk := CollisionShape2D.new()
	var segi := RectangleShape2D.new()
	segi.size = saiz
	bentuk.shape = segi
	badan.add_child(bentuk)
	add_child(badan)
	_badan_halang = badan

func _buang_halang_pemain() -> void:
	if is_instance_valid(_badan_halang):
		_badan_halang.queue_free()
	_badan_halang = null

# Bunyi melalui /root/Sfx (sama macam BuildGrid) supaya ujian headless selamat.
func _bunyi(nama: String, isipadu_db: float = ISIPADU_BUNYI_KERJA) -> void:
	var p := get_parent()
	var pos: Vector2 = (p as Node2D).global_position if p is Node2D else global_position
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di(nama, pos, isipadu_db)

# Buang plan mesti disahkan dahulu: plan yang dibuang hilang dari dunia.
func _tanya_batal_rancangan() -> void:
	DialogSahkan.tanya(self, "CANCEL PLAN", "Discard this plan?", "Discard", _batal_rancangan)

func _batal_rancangan() -> void:
	tutup_kad()
	_buang_halang_pemain()
	Sfx.mainkan("menu_tutup", -7.0)
	var p := get_parent()
	if p != null:
		if NetworkManager.aktif and not NetworkManager.mod_server:
			var v = p.get("fail_bangunan_sebenar_tscn")
			var laluan := "" if v == null else str(v)
			if laluan.contains("OxygenDiffuser"):
				NetworkManager.send({"type": "oxygen_diffuser_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})

			if laluan.contains("BeeHive"):
				NetworkManager.send({"type": "bee_hive_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("PowerInverter"):
				NetworkManager.send({"type": "inverter_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("SolarModule"):
				NetworkManager.send({"type": "solar_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("Smelter"):
				NetworkManager.send({"type": "smelter_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("Kitchen"):
				NetworkManager.send({"type": "kitchen_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("ChargingStation"):
				NetworkManager.send({"type": "charging_station_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("Fabricator"):
				NetworkManager.send({"type": "fabricator_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("Storage"):
				NetworkManager.send({"type": "storage_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("Turret"):
				NetworkManager.send({"type": "turret_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("ResearchTable"):
				NetworkManager.send({"type": "research_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("SpaceFactory"):
				NetworkManager.send({"type": "factory_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
			if laluan.contains("UpgradeStation"):
				NetworkManager.send({"type": "upgrade_station_plan_hapus", "x": p.global_position.x, "y": p.global_position.y})
		p.remove_from_group(KUMPULAN_RANCANGAN)
		p.queue_free()

# ==========================================================
# 📋 DATA DARIPADA PREVIEW
# ==========================================================
func _senarai_bahan() -> Array:
	var p := get_parent()
	if p == null:
		return []
	var senarai = p.get("data_mats_terekstrak")
	if senarai is Array:
		return senarai
	return []

func _nama_perabot() -> String:
	var p := get_parent()
	if p == null:
		return "Furniture"
	if p.has_method("_nama_bangunan_untuk_ui"):
		var nama := str(p.call("_nama_bangunan_untuk_ui")).strip_edges()
		if not nama.is_empty():
			return nama
	return "Furniture"

func _teks_penerangan() -> String:
	var p := get_parent()
	if p == null or not ("penerangan_bangunan" in p):
		return "No description yet."
	var teks := str(p.get("penerangan_bangunan")).strip_edges()
	if teks.is_empty():
		return "No description yet."
	return teks

func _teks_kuasa() -> String:
	var p := get_parent()
	if p == null:
		return "Power: -"
	var perlu: float = 0.0
	var hasil: float = 0.0
	if "keperluan_kuasa" in p:
		perlu = float(p.get("keperluan_kuasa"))
	if "hasilan_kuasa" in p:
		hasil = float(p.get("hasilan_kuasa"))
	if perlu > 0.0:
		return "Power: %d W" % int(perlu)
	if hasil > 0.0:
		return "Power: +%d W generated" % int(hasil)
	return "Power: not required"
