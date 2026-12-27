extends Node2D

## Ujian regresi SP player creation (New Game):
## - Tekan New Game membuka skrin creation dahulu (menu utama + SaveMenu).
## - Teks pembuka dua baris, input nama berhad, jender, swatch bulat kulit/rambut.
## - Tiada grid Hair Style/scrollbar; anak panah kiri/kanan melintasi 79 style
##   satu-satu dengan wrap around dan label "Style X / 79".
## - Preview dua lapisan (kulit bawah, rambut atas) ditint shader; swatch override.
## - Style baharu reset warna asal jender (biru/pink + kulit default).
## - Confirm membuka popup Confirm Character; No tutup tanpa ubah, Yes sahkan
##   dan teruskan aliran SaveManager/level seperti sebelum ini.
## - Pilihan dipakai pada pemain dan kekal selepas simpan/muat.
## - Save lama tanpa medan profil kekal guna tingkah laku lama.

const PlayerCreationRef := preload("res://scene/ui/PlayerCreation.gd")
const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")
const SaveMenuRef := preload("res://scene/ui/SaveMenu.gd")
const MENU_SCENE := preload("res://scene/main_menu/main_menu.tscn")
const PLAYER_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

const TEKS_BARIS_1 := "You have been transferred to another world."
const TEKS_BARIS_2 := "Please state your name and your look."
const TEKS_BUKA := TEKS_BARIS_1 + "\n" + TEKS_BARIS_2
const LEBAR_PANEL_UJI := 264.0
const TINGGI_PANEL_UJI := 452.0
const JIDAR_KIRI_UJI := 16.0
const JIDAR_ATAS_UJI := 16.0
const JIDAR_BAWAH_UJI := 14.0
const SLOT_UJI := "uji_cipta_pemain"
const GAYA_UJI_PEREMPUAN: int = 97
const GAYA_UJI_LELAKI: int = 1

class SaveMenuUji extends SaveMenu:
	var pindah: bool = false
	func _pindah_ke_level() -> void:
		pindah = true
		await get_tree().process_frame

var lulus: bool = true
var _isyarat: Array = []

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	SaveManager.sesi_mp = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _sama_warna(a, b: Color) -> bool:
	if not (a is Color):
		return false
	var c: Color = a as Color
	return absf(c.r - b.r) <= 0.03 and absf(c.g - b.g) <= 0.03 and absf(c.b - b.b) <= 0.03

func _tekan_tombol(akar: Node, nama: String) -> void:
	var b := akar.find_child(nama, true, false) as Button
	if b != null:
		b.pressed.emit()

func _gaya_semasa(skrin: Control) -> int:
	return int(skrin.get("_gaya_rambut"))

func _label_gaya(skrin: Control) -> String:
	var l := skrin.find_child("LabelGaya", true, false) as Label
	return l.text if l != null else ""

func _pilih_gaya_anak_panah(skrin: Control, gaya: int) -> bool:
	var langkah: int = 0
	while _gaya_semasa(skrin) != gaya and langkah < 80:
		_tekan_tombol(skrin, "ButangGayaKanan")
		langkah += 1
	return _gaya_semasa(skrin) == gaya

func _ada_label_teks(akar: Node, teks: String) -> bool:
	for nod in akar.find_children("*", "Label", true, false):
		var l := nod as Label
		if l != null and l.text == teks:
			return true
	return false

func _isi_skrin(skrin: Control, nama: String, jantina: String, kulit: int, rambut: int, gaya: int) -> void:
	var input := skrin.find_child("InputNama", true, false) as LineEdit
	input.text = nama
	input.text_changed.emit(nama)
	_tekan_tombol(skrin, "ButangPerempuan" if jantina == "perempuan" else "ButangLelaki")
	# Style dipilih dahulu dengan anak panah (reset warna asal), kemudian swatch override.
	_pilih_gaya_anak_panah(skrin, gaya)
	_tekan_tombol(skrin, "Kulit%d" % kulit)
	_tekan_tombol(skrin, "Rambut%d" % rambut)

func _semak_semua_gaya_anak_panah(skrin: Control, label: String) -> void:
	var senarai: Array[int] = ProfilRef.senarai_semua_gaya()
	var dijangka: Array[int] = []
	dijangka.append_array(ProfilRef.SENARAI_LELAKI)
	dijangka.append_array(ProfilRef.SENARAI_PEREMPUAN)
	_tekan_tombol(skrin, "ButangLelaki")
	var awal: int = _gaya_semasa(skrin)
	var dilalui: Array[int] = []
	var label_ok: bool = true
	for i in senarai.size():
		var semasa: int = _gaya_semasa(skrin)
		dilalui.append(semasa)
		if _label_gaya(skrin) != "Style %d / %d" % [ProfilRef.indeks_gaya(semasa) + 1, senarai.size()]:
			label_ok = false
		_tekan_tombol(skrin, "ButangGayaKanan")
	var set_dilalui: Array[int] = dilalui.duplicate()
	set_dilalui.sort()
	var set_dijangka: Array[int] = dijangka.duplicate()
	set_dijangka.sort()
	var wrap_kanan: bool = _gaya_semasa(skrin) == awal
	var indeks_awal: int = ProfilRef.indeks_gaya(awal)
	for i in indeks_awal:
		_tekan_tombol(skrin, "ButangGayaKiri")
	var di_awal_senarai: bool = _gaya_semasa(skrin) == senarai[0]
	_tekan_tombol(skrin, "ButangGayaKiri")
	var wrap_kiri: bool = _gaya_semasa(skrin) == senarai[senarai.size() - 1]
	_tekan_tombol(skrin, "ButangGayaKanan")
	var kembali: bool = _gaya_semasa(skrin) == senarai[0]
	_tekan_tombol(skrin, "ButangLelaki")
	_semak(senarai.size() == 79 and set_dilalui == set_dijangka and wrap_kanan and di_awal_senarai \
			and wrap_kiri and kembali and _gaya_semasa(skrin) == awal and label_ok,
		label + ": anak panah melintasi 79 style satu-satu, label Style X / 79, wrap kiri/kanan (%d style)"
		% dilalui.size())

func _popup_terbuka(skrin: Control) -> bool:
	var p := skrin.find_child("PopupSahkan", true, false) as Control
	return p != null and p.visible

func _semak_geometri_cipta(skrin: Control, label: String, saiz_skrin: Vector2) -> void:
	var panel := skrin.find_child("Panel", true, false) as Control
	var susun := skrin.find_child("Susun", true, false) as VBoxContainer
	var mesej := skrin.find_child("MesejPembuka", true, false) as Label
	var daftar_skrol := skrin.find_children("*", "ScrollContainer", true, false)
	var ada: bool = panel != null and susun != null and mesej != null
	_semak(ada and daftar_skrol.is_empty()
			and skrin.find_child("SkrolGaya", true, false) == null
			and skrin.find_child("GridGaya", true, false) == null
			and not _ada_label_teks(skrin, "Hair Style"),
		label + "a: panel, susun dan mesej wujud; tiada grid Hair Style/ScrollContainer")
	if not ada:
		return
	var pr: Rect2 = panel.get_global_rect()
	var mr: Rect2 = mesej.get_global_rect()
	_semak(pr.size.distance_to(Vector2(LEBAR_PANEL_UJI, TINGGI_PANEL_UJI)) <= 0.6,
		label + "b: saiz panel tetap %.0f x %.0f (%.1f x %.1f)"
		% [LEBAR_PANEL_UJI, TINGGI_PANEL_UJI, pr.size.x, pr.size.y])
	var margin_kiri: float = pr.position.x
	var margin_atas: float = pr.position.y
	var margin_kanan: float = saiz_skrin.x - pr.end.x
	var margin_bawah: float = saiz_skrin.y - pr.end.y
	_semak(margin_kiri >= 6.0 and margin_atas >= 6.0 and margin_kanan >= 6.0 and margin_bawah >= 6.0,
		label + "c: panel berada dalam skrin dengan margin sekeliling (kiri %.1f atas %.1f kanan %.1f bawah %.1f)"
		% [margin_kiri, margin_atas, margin_kanan, margin_bawah])
	_semak(absf(pr.position.x - (saiz_skrin.x - pr.size.x) * 0.5) <= 0.6
			and absf(pr.position.y - (saiz_skrin.y - pr.size.y) * 0.5) <= 0.6,
		label + "e: panel tetap berpusat mendatar dan menegak (%.1f, %.1f)" % [pr.position.x, pr.position.y])
	_semak(mr.position.y - pr.position.y >= JIDAR_ATAS_UJI - 0.5 \
			and mr.position.x - pr.position.x >= JIDAR_KIRI_UJI - 0.5 \
			and pr.end.x - mr.end.x >= JIDAR_KIRI_UJI - 0.5,
		label + "f: mesej pembuka duduk dalam padding panel (kiri %.1f atas %.1f kanan %.1f)"
		% [mr.position.x - pr.position.x, mr.position.y - pr.position.y, pr.end.x - mr.end.x])
	var font := mesej.get_theme_font("font")
	var saiz_font := mesej.get_theme_font_size("font_size")
	var lebar_ok: bool = true
	for baris in mesej.text.split("\n"):
		var lw: float = font.get_string_size(baris, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz_font).x
		if lw > mr.size.x + 0.5:
			lebar_ok = false
	_semak(mesej.text == TEKS_BUKA and mesej.get_line_count() == 2 and lebar_ok,
		label + "g: ayat pembuka dua baris penuh dalam border (%d baris, tinggi %.1f)"
		% [mesej.get_line_count(), mr.size.y])
	var susun_ok: bool = true
	var sebelum: Rect2 = Rect2()
	var ada_sebelum: bool = false
	for anak in susun.get_children():
		if not (anak is Control) or not (anak as Control).visible:
			continue
		var cr: Rect2 = (anak as Control).get_global_rect()
		if cr.position.x < pr.position.x + JIDAR_KIRI_UJI - 0.5 \
				or cr.end.x > pr.end.x - JIDAR_KIRI_UJI + 0.5 \
				or cr.position.y < pr.position.y + JIDAR_ATAS_UJI - 0.5 \
				or cr.end.y > pr.end.y - JIDAR_BAWAH_UJI + 0.5:
			susun_ok = false
		if ada_sebelum and cr.position.y < sebelum.end.y - 0.5:
			susun_ok = false
		sebelum = cr
		ada_sebelum = true
	_semak(susun_ok,
		label + "h: semua kumpulan tidak bertindih dan kekal dalam padding panel")
	var aksi := skrin.find_child("BarisAksi", true, false) as Control
	var aksi_ok: bool = aksi != null and pr.end.y - aksi.get_global_rect().end.y >= JIDAR_BAWAH_UJI - 0.5
	_semak(aksi_ok, label + "i: Back dan Confirm berada di atas padding bawah panel (bawah %.1f)"
		% (pr.end.y - aksi.get_global_rect().end.y if aksi != null else -1.0))
	var butang_ok: bool = true
	for nod in skrin.find_children("*", "Button", true, false):
		var b := nod as Button
		if b == null or not b.is_visible_in_tree():
			continue
		var br: Rect2 = b.get_global_rect()
		if br.position.x < pr.position.x + JIDAR_KIRI_UJI - 0.5 \
				or br.end.x > pr.end.x - JIDAR_KIRI_UJI + 0.5 \
				or br.position.y < pr.position.y + JIDAR_ATAS_UJI - 0.5 \
				or br.end.y > pr.end.y - JIDAR_BAWAH_UJI + 0.5:
			butang_ok = false
	_semak(butang_ok, label + "j: semua butang berada dalam padding panel")
	var kiri := skrin.find_child("ButangGayaKiri", true, false) as Button
	var kanan := skrin.find_child("ButangGayaKanan", true, false) as Button
	var prat := skrin.find_child("Pratonton", true, false) as Control
	var panah_ok: bool = kiri != null and kanan != null and prat != null \
		and kiri.get_global_rect().end.x <= prat.get_global_rect().position.x \
		and kanan.get_global_rect().position.x >= prat.get_global_rect().end.x \
		and absf(kiri.get_global_rect().get_center().y - prat.get_global_rect().get_center().y) <= 1.0 \
		and absf(kanan.get_global_rect().get_center().y - prat.get_global_rect().get_center().y) <= 1.0
	var sb_kiri := kiri.get_theme_stylebox("normal") as StyleBoxFlat if kiri != null else null
	var bulat_ok: bool = sb_kiri != null and sb_kiri.corner_radius_top_left >= int(kiri.size.x * 0.5) - 1
	_semak(panah_ok and bulat_ok,
		label + "l: anak panah bulat di kiri/kanan kepala dan label style di bawah")

func _semak_geometri_popup(skrin: Control, label: String, saiz_skrin: Vector2) -> void:
	var popup := skrin.find_child("PopupSahkan", true, false) as Control
	var kad := skrin.find_child("KadSahkan", true, false) as Control
	var tajuk := skrin.find_child("TajukSahkan", true, false) as Label
	var prat := skrin.find_child("PopPratonton", true, false) as Control
	var nama := skrin.find_child("LabelNamaSah", true, false) as Label
	var jantina := skrin.find_child("LabelJantinaSah", true, false) as Label
	var ya := skrin.find_child("ButangYa", true, false) as Button
	var tidak := skrin.find_child("ButangTidak", true, false) as Button
	var ada: bool = popup != null and popup.visible and kad != null and tajuk != null \
		and prat != null and nama != null and jantina != null and ya != null and tidak != null
	if not ada:
		_semak(false, label + "k: popup Confirm lengkap dan terbuka")
		return
	var kr: Rect2 = kad.get_global_rect()
	var pr: Rect2 = prat.get_global_rect()
	var nr: Rect2 = nama.get_global_rect()
	var dalam_skrin: bool = kr.position.x >= 6.0 and kr.position.y >= 6.0 \
		and kr.end.x <= saiz_skrin.x - 6.0 and kr.end.y <= saiz_skrin.y - 6.0
	var isi_ok: bool = kr.encloses(pr) and kr.encloses(nr) \
		and kr.encloses(ya.get_global_rect()) and kr.encloses(tidak.get_global_rect())
	var susun_ok: bool = tajuk.get_global_rect().end.y <= pr.position.y + 0.5 \
		and nr.position.y - pr.end.y >= 8.0 \
		and jantina.get_global_rect().position.y >= nr.end.y - 0.5 \
		and ya.get_global_rect().position.x < tidak.get_global_rect().position.x
	_semak(dalam_skrin and isi_ok and susun_ok
			and tajuk.text == "Confirm Character" and ya.text == "Yes" and tidak.text == "No"
			and nama.text.begins_with("Name : ") and jantina.text.begins_with("Gender : "),
		label + "k: popup Confirm dalam skrin, kad kemas, gap bawah PNG, Yes/No (%.0f x %.0f)"
		% [kr.size.x, kr.size.y])

func _semak_preview(skrin: Control, folder: String, gaya: int, kulit: int, rambut: int,
		label: String) -> void:
	var pratonton := skrin.find_child("Pratonton", true, false) as Control
	var lap_k := pratonton.get_node_or_null("LapisanKulit") as TextureRect if pratonton != null else null
	var lap_r := pratonton.get_node_or_null("LapisanRambut") as TextureRect if pratonton != null else null
	var akhiran_k: String = "lapisan/%s/kepala_%d_kulit.png" % [folder, gaya]
	var akhiran_r: String = "lapisan/%s/kepala_%d_rambut.png" % [folder, gaya]
	var path_k: String = lap_k.texture.resource_path if lap_k != null and lap_k.texture != null else ""
	var path_r: String = lap_r.texture.resource_path if lap_r != null and lap_r.texture != null else ""
	var saiz_ok: bool = pratonton != null and pratonton.size.x > 0.0 and pratonton.size.y > 0.0 \
		and lap_k != null and lap_r != null \
		and lap_k.size.is_equal_approx(pratonton.size) \
		and lap_r.size.is_equal_approx(pratonton.size)
	var susunan_ok: bool = saiz_ok and pratonton.get_child_count() == 2 \
		and pratonton.get_child(0) == lap_k and pratonton.get_child(1) == lap_r
	var mat_k := lap_k.material as ShaderMaterial if lap_k != null else null
	var mat_r := lap_r.material as ShaderMaterial if lap_r != null else null
	var shader_ok: bool = mat_k != null and mat_r != null \
		and int(mat_k.get_shader_parameter("mod_lapisan")) == 1 \
		and int(mat_r.get_shader_parameter("mod_lapisan")) == 2 \
		and _sama_warna(mat_k.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(kulit)) \
		and _sama_warna(mat_k.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(rambut)) \
		and _sama_warna(mat_r.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(kulit)) \
		and _sama_warna(mat_r.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(rambut))
	_semak(susunan_ok and path_k.ends_with(akhiran_k) and path_r.ends_with(akhiran_r) and shader_ok,
		label + " (%s | %s)" % [path_k, path_r])

func _uji_skrin_portrait() -> void:
	# Tiru skrin portrait iPhone 11 (logik kanvas 280 x 606).
	var sv := SubViewport.new()
	sv.name = "SubPortrait"
	sv.size = Vector2i(280, 606)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sv)
	var skrin := PlayerCreationRef.new()
	sv.add_child(skrin)
	await _tunggu(120)
	_semak(skrin.size.distance_to(Vector2(280.0, 606.0)) <= 1.0,
		"C17: skrin creation dalam viewport portrait (%.1f x %.1f)" % [skrin.size.x, skrin.size.y])
	_semak_geometri_cipta(skrin, "C17", Vector2(280.0, 606.0))
	var input := skrin.find_child("InputNama", true, false) as LineEdit
	input.text = "Uji"
	input.text_changed.emit("Uji")
	_tekan_tombol(skrin, "ButangSahkan")
	await get_tree().process_frame
	_semak_geometri_popup(skrin, "C17", Vector2(280.0, 606.0))
	_tekan_tombol(skrin, "ButangTidak")
	await get_tree().process_frame
	sv.queue_free()
	await _tunggu(40)

func _uji_skrin_pc() -> void:
	# Tiru kanvas logik PC (tetingkap 1280 x 720, expand -> 853 x 480).
	var sv := SubViewport.new()
	sv.name = "SubPC"
	sv.size = Vector2i(853, 480)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sv)
	var skrin := PlayerCreationRef.new()
	sv.add_child(skrin)
	await _tunggu(120)
	_semak(skrin.size.distance_to(Vector2(853.0, 480.0)) <= 1.0,
		"C18: skrin creation dalam viewport PC (%.1f x %.1f)" % [skrin.size.x, skrin.size.y])
	_semak_geometri_cipta(skrin, "C18", Vector2(853.0, 480.0))
	var input := skrin.find_child("InputNama", true, false) as LineEdit
	input.text = "Uji"
	input.text_changed.emit("Uji")
	_tekan_tombol(skrin, "ButangSahkan")
	await get_tree().process_frame
	_semak_geometri_popup(skrin, "C18", Vector2(853.0, 480.0))
	_tekan_tombol(skrin, "ButangTidak")
	await get_tree().process_frame
	sv.queue_free()
	await _tunggu(40)

func _uji_skrin_cipta() -> void:
	var lapis := CanvasLayer.new()
	lapis.layer = 300
	add_child(lapis)
	var skrin := PlayerCreationRef.new()
	lapis.add_child(skrin)
	await _tunggu(80)
	_semak(skrin.is_visible_in_tree() and skrin.size.x > 0.0 and skrin.size.y > 0.0,
		"C0: skrin player creation wujud dan memenuhi skrin (%s)" % str(skrin.size))
	var mesej := skrin.find_child("MesejPembuka", true, false) as Label
	_semak(mesej != null and mesej.text == TEKS_BUKA and mesej.get_line_count() == 2,
		"C1: teks pembuka dua baris tepat (%s)" % (mesej.text if mesej != null else "tiada"))
	var input := skrin.find_child("InputNama", true, false) as LineEdit
	_semak(input != null and input.max_length == ProfilRef.NAMA_MAKS
			and input.max_length >= 8 and input.max_length <= 24,
		"C2: input nama wujud dengan had panjang munasabah (%s)" % (str(input.max_length) if input != null else "tiada"))
	_semak(skrin.find_child("ButangLelaki", true, false) is Button
			and skrin.find_child("ButangPerempuan", true, false) is Button,
		"C3: pilihan jender lelaki/perempuan wujud")
	var jumlah_kulit: int = 0
	var jumlah_rambut: int = 0
	for i in ProfilRef.WARNA_KULIT.size():
		if skrin.find_child("Kulit%d" % i, true, false) is Button:
			jumlah_kulit += 1
	for i in ProfilRef.WARNA_RAMBUT.size():
		if skrin.find_child("Rambut%d" % i, true, false) is Button:
			jumlah_rambut += 1
	_semak(jumlah_kulit == 5 and jumlah_rambut == 6,
		"C4: 5 swatch warna kulit (%d) dan 6 swatch warna rambut (%d) wujud" % [jumlah_kulit, jumlah_rambut])
	var swatch_bulat: bool = true
	for i in ProfilRef.WARNA_KULIT.size():
		var sw := skrin.find_child("Kulit%d" % i, true, false) as Button
		var sb := sw.get_theme_stylebox("normal") as StyleBoxFlat if sw != null else null
		if sb == null or sb.corner_radius_top_left < 12 or absf(sw.size.x - sw.size.y) > 0.6:
			swatch_bulat = false
	for i in ProfilRef.WARNA_RAMBUT.size():
		var sw := skrin.find_child("Rambut%d" % i, true, false) as Button
		var sb := sw.get_theme_stylebox("normal") as StyleBoxFlat if sw != null else null
		if sb == null or sb.corner_radius_top_left < 12 or absf(sw.size.x - sw.size.y) > 0.6:
			swatch_bulat = false
	_semak(swatch_bulat, "C4a: semua swatch kulit/rambut berbentuk bulat")
	_semak(skrin.find_child("GayaShort", true, false) == null
			and skrin.find_child("GayaPonytail", true, false) == null
			and skrin.find_child("SkrolGaya", true, false) == null
			and skrin.find_child("GridGaya", true, false) == null
			and skrin.find_child("KumpulanHairStyle", true, false) == null
			and not _ada_label_teks(skrin, "Hair Style"),
		"C5: grid Hair Style dan scrollbar sudah dibuang")
	_semak_semua_gaya_anak_panah(skrin, "C5a")
	_semak(skrin.find_child("ButangGayaKiri", true, false) is Button
			and skrin.find_child("ButangGayaKanan", true, false) is Button
			and _label_gaya(skrin) == "Style %d / 79" % (ProfilRef.indeks_gaya(87) + 1),
		"C5b: anak panah kiri/kanan dan label awal wujud (%s)" % _label_gaya(skrin))
	_semak_geometri_cipta(skrin, "C16", skrin.size)

	# Preview awal lelaki: style 87, lapisan kulit bawah + rambut biru atas.
	_semak_preview(skrin, "lelaki", 87, 0, 0,
		"C6: preview awal lelaki guna dua lapisan style 87, rambut biru")
	var pratonton := skrin.find_child("Pratonton", true, false) as Control
	var lap_r := pratonton.get_node_or_null("LapisanRambut") as TextureRect if pratonton != null else null
	var mat_r := lap_r.material as ShaderMaterial if lap_r != null else null
	_semak(mat_r != null
			and _sama_warna(mat_r.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(0))
			and _sama_warna(mat_r.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(0)),
		"C7: preview awal guna shader warna kulit/rambut lalai")

	# Swatch kulit dan rambut override warna asal serta-merta.
	_tekan_tombol(skrin, "Kulit3")
	await get_tree().process_frame
	_semak_preview(skrin, "lelaki", 87, 3, 0,
		"C8: pilih warna kulit menukar lapisan kulit/rambut serta-merta")
	_tekan_tombol(skrin, "Rambut2")
	await get_tree().process_frame
	_semak_preview(skrin, "lelaki", 87, 3, 2,
		"C9: pilih warna rambut override warna biru serta-merta")

	# Jender perempuan: style 86, warna pink lalai, label style tepat.
	_tekan_tombol(skrin, "ButangPerempuan")
	await _tunggu(60)
	_semak(_gaya_semasa(skrin) == 86
			and _label_gaya(skrin) == "Style %d / 79" % (ProfilRef.indeks_gaya(86) + 1),
		"C10a: pilih perempuan -> style 86 dan label %s" % _label_gaya(skrin))
	# Anak panah kiri/kanan tukar style satu-satu dalam jender sama.
	_tekan_tombol(skrin, "ButangGayaKiri")
	await get_tree().process_frame
	var kiri_ok: bool = _gaya_semasa(skrin) == 85 \
		and _label_gaya(skrin) == "Style %d / 79" % (ProfilRef.indeks_gaya(85) + 1)
	_tekan_tombol(skrin, "ButangGayaKanan")
	_tekan_tombol(skrin, "ButangGayaKanan")
	await get_tree().process_frame
	var kanan_ok: bool = _gaya_semasa(skrin) == 88 \
		and _label_gaya(skrin) == "Style %d / 79" % (ProfilRef.indeks_gaya(88) + 1)
	_tekan_tombol(skrin, "ButangGayaKiri")
	await get_tree().process_frame
	_semak(kiri_ok and kanan_ok and _gaya_semasa(skrin) == 86,
		"C10b: anak panah tukar style perempuan satu-satu dan kembali (%d)" % _gaya_semasa(skrin))
	_semak_preview(skrin, "perempuan", 86, 0, 1,
		"C10: pilih perempuan -> style 86, rambut pink lalai, kulit default")
	_tekan_tombol(skrin, "Kulit4")
	_tekan_tombol(skrin, "Rambut3")
	await get_tree().process_frame
	_semak_preview(skrin, "perempuan", 86, 4, 3,
		"C10c: swatch override warna style perempuan")

	# Ganti style dalam jender sama: warna reset ke asal jender.
	_tekan_tombol(skrin, "ButangGayaKanan")
	await get_tree().process_frame
	_semak_preview(skrin, "perempuan", 88, 0, 1,
		"C10d: style baharu perempuan reset rambut pink + kulit default")

	# Tukar ke jender lelaki, kemudian pilih style lelaki (bukan Short).
	_tekan_tombol(skrin, "ButangLelaki")
	await _tunggu(60)
	_pilih_gaya_anak_panah(skrin, GAYA_UJI_LELAKI)
	await _tunggu(60)
	_semak(_gaya_semasa(skrin) == GAYA_UJI_LELAKI and _label_gaya(skrin) == "Style 1 / 79",
		"C11a: anak panah boleh pilih style lelaki pertama (style %d)" % _gaya_semasa(skrin))
	_semak_preview(skrin, "lelaki", GAYA_UJI_LELAKI, 0, 0,
		"C11: pilih style lelaki -> layer style 1, rambut biru, kulit default")
	_tekan_tombol(skrin, "Kulit3")
	_tekan_tombol(skrin, "Rambut5")
	await get_tree().process_frame
	_semak_preview(skrin, "lelaki", GAYA_UJI_LELAKI, 3, 5,
		"C11b: swatch override selepas pilih style")
	_tekan_tombol(skrin, "ButangGayaKanan")
	await get_tree().process_frame
	_semak_preview(skrin, "lelaki", 2, 0, 0,
		"C11c: ganti style lelaki reset rambut biru + kulit default")

	# Style perempuan terakhir dalam senarai juga boleh dipilih.
	_tekan_tombol(skrin, "ButangPerempuan")
	await _tunggu(60)
	_pilih_gaya_anak_panah(skrin, GAYA_UJI_PEREMPUAN)
	await get_tree().process_frame
	_semak(_label_gaya(skrin) == "Style 79 / 79",
		"C12a: style terakhir senarai dilabel Style 79 / 79 (%s)" % _label_gaya(skrin))
	_semak_preview(skrin, "perempuan", GAYA_UJI_PEREMPUAN, 0, 1,
		"C12: style %d boleh dipilih dan guna lapisan perempuan" % GAYA_UJI_PEREMPUAN)

	# Back membatalkan.
	var batal: Array = [0]
	var cb_batal := func(): batal[0] += 1
	skrin.dibatalkan.connect(cb_batal)
	_tekan_tombol(skrin, "ButangKembali")
	await get_tree().process_frame
	_semak(batal[0] == 1, "C13: butang Back menghantar isyarat batal")

	# Isi pilihan akhir dan tekan Confirm: popup dibuka dahulu.
	var terima: Array = []
	var cb_sah := func(p: Dictionary): terima.append(p)
	skrin.disahkan.connect(cb_sah)
	_isi_skrin(skrin, "  Nadia  ", "perempuan", 3, 2, GAYA_UJI_PEREMPUAN)
	await get_tree().process_frame
	_semak_preview(skrin, "perempuan", GAYA_UJI_PEREMPUAN, 3, 2,
		"C13b: pilihan akhir dipaparkan sebelum Confirm")
	_tekan_tombol(skrin, "ButangSahkan")
	await get_tree().process_frame
	_semak(_popup_terbuka(skrin) and terima.is_empty(),
		"C14: Confirm membuka popup Confirm Character dahulu tanpa terus menghantar isyarat")
	_semak_geometri_popup(skrin, "C14", skrin.size)
	var pop_prat := skrin.find_child("PopPratonton", true, false) as Control
	var pop_k := pop_prat.get_node_or_null("PopLapisanKulit") as TextureRect if pop_prat != null else null
	var pop_r := pop_prat.get_node_or_null("PopLapisanRambut") as TextureRect if pop_prat != null else null
	var pop_path_k: String = pop_k.texture.resource_path if pop_k != null and pop_k.texture != null else ""
	var pop_path_r: String = pop_r.texture.resource_path if pop_r != null and pop_r.texture != null else ""
	var pop_mk := pop_k.material as ShaderMaterial if pop_k != null else null
	var pop_mr := pop_r.material as ShaderMaterial if pop_r != null else null
	var pop_preview_ok: bool = pop_prat != null and pop_prat.get_child_count() == 2 \
		and pop_prat.get_child(0) == pop_k and pop_prat.get_child(1) == pop_r \
		and pop_path_k.ends_with("lapisan/perempuan/kepala_%d_kulit.png" % GAYA_UJI_PEREMPUAN) \
		and pop_path_r.ends_with("lapisan/perempuan/kepala_%d_rambut.png" % GAYA_UJI_PEREMPUAN) \
		and pop_mk != null and pop_mr != null \
		and int(pop_mk.get_shader_parameter("mod_lapisan")) == 1 \
		and int(pop_mr.get_shader_parameter("mod_lapisan")) == 2 \
		and _sama_warna(pop_mk.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(3)) \
		and _sama_warna(pop_mk.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(2)) \
		and _sama_warna(pop_mr.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(3)) \
		and _sama_warna(pop_mr.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(2))
	var pop_nama := skrin.find_child("LabelNamaSah", true, false) as Label
	var pop_jantina := skrin.find_child("LabelJantinaSah", true, false) as Label
	_semak(pop_preview_ok and pop_nama != null and pop_nama.text == "Name : Nadia"
			and pop_jantina != null and pop_jantina.text == "Gender : Female",
		"C14b: popup papar PNG kepala pilihan, Name : Nadia dan Gender : Female")

	# No: popup tutup dan semua pilihan kekal tanpa perubahan.
	_tekan_tombol(skrin, "ButangTidak")
	await get_tree().process_frame
	_semak(not _popup_terbuka(skrin) and terima.is_empty() and input.text == "  Nadia  "
			and _gaya_semasa(skrin) == GAYA_UJI_PEREMPUAN,
		"C14c: No tutup popup dan kembali ke skrin creation tanpa ubah pilihan")
	_semak_preview(skrin, "perempuan", GAYA_UJI_PEREMPUAN, 3, 2,
		"C14d: pilihan warna/style kekal sama selepas No")

	# Yes: sahkan dan hantar profil lengkap seperti Confirm lama.
	_tekan_tombol(skrin, "ButangSahkan")
	await get_tree().process_frame
	_semak(_popup_terbuka(skrin), "C14e: Confirm kedua buka semula popup")
	_tekan_tombol(skrin, "ButangYa")
	await get_tree().process_frame
	var profil: Dictionary = terima[0] if not terima.is_empty() else {}
	_semak(not _popup_terbuka(skrin) and terima.size() == 1
			and str(profil.get("nama_pemain", "")) == "Nadia"
			and str(profil.get("jantina", "")) == "perempuan"
			and int(profil.get("warna_kulit", -1)) == 3
			and int(profil.get("warna_rambut", -1)) == 2
			and typeof(profil.get("gaya_rambut")) == TYPE_INT
			and int(profil.get("gaya_rambut", -1)) == GAYA_UJI_PEREMPUAN,
		"C14f: Yes menghantar pilihan lengkap dengan gaya_rambut nombor (%s)" % str(profil))

	# Nama kosong tidak sahkan dan tidak buka popup.
	terima.clear()
	input.text = "   "
	input.text_changed.emit("   ")
	_tekan_tombol(skrin, "ButangSahkan")
	await get_tree().process_frame
	_semak(terima.is_empty() and not _popup_terbuka(skrin), "C15: nama kosong tidak boleh disahkan")
	lapis.queue_free()
	await _tunggu(40)

func _uji_menu_utama() -> void:
	var menu := MENU_SCENE.instantiate()
	add_child(menu)
	await _tunggu(120)
	var btn_baru := menu.find_child("PermainanBaru", true, false) as Button
	_semak(btn_baru != null, "M0: butang New Game menu utama wujud")
	if btn_baru == null:
		menu.queue_free()
		return
	btn_baru.pressed.emit()
	await _tunggu(80)
	var skrin := menu.find_child("PlayerCreation", true, false) as Control
	_semak(skrin != null and skrin.is_visible_in_tree(),
		"M1: tekan New Game membuka skrin creation dahulu")
	if skrin != null:
		_tekan_tombol(skrin, "ButangKembali")
		await _tunggu(80)
	_semak(menu.find_child("PlayerCreation", true, false) == null,
		"M2: Back menutup skrin creation dan kekal di menu utama")
	menu.queue_free()
	await _tunggu(60)

func _uji_savemenu() -> void:
	var sm := SaveMenuUji.new()
	sm.mod_semasa = SaveMenuRef.MOD_MENU
	add_child(sm)
	await _tunggu(100)
	sm.call("_tanya_baru")
	await get_tree().process_frame
	sm.call("_dialog_ya")
	await _tunggu(80)
	var skrin := sm.find_child("PlayerCreation", true, false) as Control
	_semak(skrin != null and skrin.is_visible_in_tree() and not sm.pindah,
		"S0: New Game dalam SaveMenu membuka skrin creation dahulu")
	if skrin == null:
		sm.queue_free()
		return
	_tekan_tombol(skrin, "ButangKembali")
	await _tunggu(60)
	_semak(sm.find_child("PlayerCreation", true, false) == null and not sm.pindah
			and bool(sm.get("_hub").visible),
		"S1: Back dari creation kembali ke hub menu tanpa masuk game")
	sm.call("_tanya_baru")
	await get_tree().process_frame
	sm.call("_dialog_ya")
	await _tunggu(80)
	skrin = sm.find_child("PlayerCreation", true, false) as Control
	if skrin == null:
		_semak(false, "S2: skrin creation dibuka semula")
		sm.queue_free()
		return
	_isi_skrin(skrin, "Nadia", "perempuan", 3, 2, GAYA_UJI_PEREMPUAN)
	await get_tree().process_frame
	_tekan_tombol(skrin, "ButangSahkan")
	await get_tree().process_frame
	_semak(_popup_terbuka(skrin) and not sm.pindah and SaveManager.profil_penciptaan.is_empty(),
		"S2a: Confirm dalam SaveMenu membuka popup dahulu sebelum masuk game")
	_tekan_tombol(skrin, "ButangYa")
	await _tunggu(120)
	_semak(sm.pindah and not SaveManager.profil_penciptaan.is_empty()
			and str(SaveManager.profil_penciptaan.get("nama_pemain", "")) == "Nadia"
			and str(SaveManager.profil_penciptaan.get("jantina", "")) == "perempuan"
			and int(SaveManager.profil_penciptaan.get("warna_kulit", -1)) == 3
			and int(SaveManager.profil_penciptaan.get("warna_rambut", -1)) == 2
			and typeof(SaveManager.profil_penciptaan.get("gaya_rambut")) == TYPE_INT
			and int(SaveManager.profil_penciptaan.get("gaya_rambut", -1)) == GAYA_UJI_PEREMPUAN
			and SaveManager.slot_aktif == "",
		"S2: Yes menyimpan pilihan ke SaveManager dan meneruskan ke level (%s)"
		% str(SaveManager.profil_penciptaan))
	sm.queue_free()
	await _tunggu(60)

func _uji_pakai_dan_simpan() -> void:
	# Pilihan yang disahkan dipasang pada pemain baharu.
	var p := Node2D.new()
	add_child(p)
	# Laluan spawn_local sebenar: data_player kosong -> pakai profil menunggu.
	SaveManager.pakai_data_player(p)
	_semak(str(p.get_meta("nama_pemain", "")) == "Nadia"
			and EquipAuroraRef.jantina(p) == "perempuan"
			and int(p.get_meta("warna_kulit", -1)) == 3
			and int(p.get_meta("warna_rambut", -1)) == 2
			and typeof(p.get_meta("gaya_rambut", null)) == TYPE_INT
			and int(p.get_meta("gaya_rambut", -1)) == GAYA_UJI_PEREMPUAN,
		"P0: pilihan player creation dipasang pada pemain baharu")
	p.queue_free()

	# Visual cut-out guna dua lapisan berwarna profile.
	var pv := PLAYER_SCENE.instantiate() as Node2D
	pv.set_meta("local", true)
	add_child(pv)
	await _tunggu(120)
	pv.add_to_group("Player")
	var sm_node := pv.get_node_or_null("StateMachine")
	if sm_node != null:
		sm_node.set_physics_process(false)
	EquipAuroraRef.pastikan_visual(pv)
	SaveManager.pakai_profil_penciptaan(pv)
	await _tunggu(140)
	var vis := pv.get_node_or_null("AuroraVisual")
	var cut := vis.get_node_or_null("CutoutVisual") as Node2D if vis != null else null
	var kepala := cut.get_node_or_null("CutKepala") as Sprite2D if cut != null else null
	var rambut := kepala.get_node_or_null("CutRambut") as Sprite2D if kepala != null else null
	var path_k: String = kepala.texture.resource_path if kepala != null and kepala.texture != null else ""
	var path_r: String = rambut.texture.resource_path if rambut != null and rambut.texture != null else ""
	var mat_k := kepala.material as ShaderMaterial if kepala != null else null
	var mat_r := rambut.material as ShaderMaterial if rambut != null else null
	var akhiran_k: String = "lapisan/perempuan/kepala_%d_kulit.png" % GAYA_UJI_PEREMPUAN
	var akhiran_r: String = "lapisan/perempuan/kepala_%d_rambut.png" % GAYA_UJI_PEREMPUAN
	_semak(kepala != null and kepala.visible and rambut != null and rambut.visible
			and path_k.ends_with(akhiran_k) and path_r.ends_with(akhiran_r)
			and mat_k != null and int(mat_k.get_shader_parameter("mod_lapisan")) == 1
			and mat_r != null and int(mat_r.get_shader_parameter("mod_lapisan")) == 2
			and _sama_warna(mat_k.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(3))
			and _sama_warna(mat_k.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(2))
			and _sama_warna(mat_r.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(3))
			and _sama_warna(mat_r.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(2)),
		"P1: CutKepala/CutRambut guna lapisan style %d dan shader warna pilihan (%s | %s)"
		% [GAYA_UJI_PEREMPUAN, path_k, path_r])
	if mat_k != null and mat_r != null:
		pv.set_meta("warna_kulit", 0)
		pv.set_meta("warna_rambut", 0)
		await _tunggu(80)
		_semak(_sama_warna(mat_k.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(0))
				and _sama_warna(mat_k.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(0))
				and _sama_warna(mat_r.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(0))
				and _sama_warna(mat_r.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(0)),
			"P2: perubahan warna kulit/rambut nampak pada kedua-dua lapisan visual pemain")
		# Kembalikan pilihan asal untuk ujian simpan.
		SaveManager.pakai_profil_penciptaan(pv)
		await _tunggu(60)

	# Simpan ke slot: player_data mesti simpan semua pilihan.
	SaveManager.hapus_slot(SLOT_UJI)
	var simpan: bool = SaveManager.simpan_ke_slot(SLOT_UJI)
	var fail: Dictionary = SaveManager._baca_fail_slot(SaveManager._laluan_slot(SLOT_UJI))
	var pd: Dictionary = fail.get("player_data", {}) if typeof(fail.get("player_data", {})) == TYPE_DICTIONARY else {}
	_semak(simpan and str(pd.get("nama_pemain", "")) == "Nadia"
			and str(pd.get("jantina", "")) == "perempuan"
			and int(pd.get("warna_kulit", -1)) == 3
			and int(pd.get("warna_rambut", -1)) == 2
			and typeof(pd.get("gaya_rambut")) != TYPE_STRING
			and int(pd.get("gaya_rambut", -1)) == GAYA_UJI_PEREMPUAN,
		"P3: simpan SP menyimpan pilihan player creation dengan gaya_rambut nombor (%s)" % str(pd))
	pv.queue_free()
	await _tunggu(80)

	# Muat semula: pilihan kekal pada pemain.
	SaveManager.tetapkan_slot(SLOT_UJI)
	SaveManager.load_game(get_tree().current_scene)
	var p2 := Node2D.new()
	add_child(p2)
	SaveManager.pakai_data_player(p2)
	_semak(str(p2.get_meta("nama_pemain", "")) == "Nadia"
			and EquipAuroraRef.jantina(p2) == "perempuan"
			and int(p2.get_meta("warna_kulit", -1)) == 3
			and int(p2.get_meta("warna_rambut", -1)) == 2
			and typeof(p2.get_meta("gaya_rambut", null)) == TYPE_INT
			and int(p2.get_meta("gaya_rambut", -1)) == GAYA_UJI_PEREMPUAN,
		"P4: load SP memulihkan pilihan player creation pada pemain")
	p2.queue_free()

	# Keserasian save lama tanpa medan profil: visual lama dikekalkan.
	SaveManager.data_player = {"pos_x": 12.0, "pos_y": 34.0, "kepala": 88, "jantina": "perempuan"}
	var p_lama := Node2D.new()
	add_child(p_lama)
	SaveManager.pakai_data_player(p_lama)
	_semak(EquipAuroraRef.jantina(p_lama) == "perempuan" and EquipAuroraRef.kepala(p_lama) == 88
			and not p_lama.has_meta("gaya_rambut") and not p_lama.has_meta("warna_kulit"),
		"P5: save lama tanpa profil dimuat tanpa menimpa pilihan kepala lama")
	_semak(absf(p_lama.global_position.x - 12.0) <= 0.1 and absf(p_lama.global_position.y - 34.0) <= 0.1,
		"P6: posisi pemain save lama kekal")
	p_lama.queue_free()

	# Save lama dengan gaya string "ponytail" masih guna kepala satu gambar lama.
	SaveManager.data_player = {
		"pos_x": 0.0, "pos_y": 0.0, "kepala": 86, "jantina": "perempuan",
		"gaya_rambut": "ponytail", "warna_kulit": 2, "warna_rambut": 4,
	}
	var p_legacy := Node2D.new()
	add_child(p_legacy)
	SaveManager.pakai_data_player(p_legacy)
	_semak(str(p_legacy.get_meta("gaya_rambut", "")) == "ponytail"
			and EquipAuroraRef.kepala(p_legacy) == 86,
		"P7: save lama string gaya kekal guna laluan kepala satu gambar")
	p_legacy.queue_free()

	# Bersihkan fail ujian.
	SaveManager.hapus_slot(SLOT_UJI)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}
	SaveManager.profil_penciptaan = {}
	await _tunggu(40)

func _jalan() -> void:
	await get_tree().process_frame
	await _uji_skrin_cipta()
	await _uji_skrin_portrait()
	await _uji_skrin_pc()
	await _uji_menu_utama()
	await _uji_savemenu()
	await _uji_pakai_dan_simpan()
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}
	SaveManager.profil_penciptaan = {}
	NetworkManager.aktif = false
	await get_tree().process_frame
	print("MOD=SP LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
