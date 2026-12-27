extends Node2D

## Ujian regresi SP player creation (New Game):
## - Tekan New Game membuka skrin creation dahulu (menu utama + SaveMenu).
## - Tiada panel/border belakang: kawalan terus atas latar starfield.
## - Teks pembuka dua baris di atas, butang Back/Confirm di bawah skrin.
## - Input nama berhad, jender, 6 swatch kulit (1 baris) dan 24 swatch rambut
##   (3 baris x 8) bulat, tiada scrollbar; popup Confirm English kekal.
## - Anak panah kiri/kanan ikut jantina semasa: 36 lelaki / 43 perempuan,
##   wrap dalam jantina sama dan tidak tukar jantina.
## - Preview dua lapisan (kulit bawah, rambut atas) nisbah 300:340 penuh,
##   ditint shader; swatch override. Aset telinga baharu + muka Style 26 kulit.
## - Style baharu reset warna asal jender (biru/pink + kulit default).
## - Confirm membuka popup Confirm Character; No tutup tanpa ubah, Yes sahkan
##   dan teruskan aliran SaveManager/level seperti sebelum ini.
## - Pilihan dipakai pada pemain dan kekal selepas simpan/muat.
## - Save lama tanpa medan profil kekal guna tingkah laku lama.

const PlayerCreationRef := preload("res://scene/ui/PlayerCreation.gd")
const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")
const SafeAreaRef := preload("res://scene/ui/SafeArea.gd")
const SaveMenuRef := preload("res://scene/ui/SaveMenu.gd")
const MENU_SCENE := preload("res://scene/main_menu/main_menu.tscn")
const PLAYER_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

const TEKS_BARIS_1 := "You have been transferred to another world."
const TEKS_BARIS_2 := "Please state your name and your look."
const TEKS_BUKA := TEKS_BARIS_1 + "\n" + TEKS_BARIS_2
const JIDAR_KIRI_UJI := 16.0
const JIDAR_ATAS_UJI := 14.0
const JIDAR_BAWAH_UJI := 14.0
const INSET_ATAS_UJI := 33.75
const INSET_BAWAH_UJI := 23.0
const SAIZ_PRATONTON_UJI := 140.0
const NISBAH_KEPALA_UJI := 300.0 / 340.0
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

func _semak_kitaran_jantina(skrin: Control, label: String) -> void:
	# Lelaki: 36 style sahaja, wrap 100 -> 1 dan 1 -> 100, jantina kekal.
	_tekan_tombol(skrin, "ButangLelaki")
	await _tunggu(40)
	var awal_l: int = _gaya_semasa(skrin)
	var senarai_l: Array[int] = ProfilRef.senarai_gaya("lelaki")
	var dilalui_l: Array[int] = []
	var jantina_ok: bool = true
	var label_ok: bool = true
	for i in senarai_l.size():
		var semasa: int = _gaya_semasa(skrin)
		dilalui_l.append(semasa)
		jantina_ok = jantina_ok and str(skrin.get("_jantina")) == "lelaki"
		if _label_gaya(skrin) != "Style %d / 79" % (ProfilRef.indeks_gaya(semasa) + 1):
			label_ok = false
		_tekan_tombol(skrin, "ButangGayaKanan")
	var set_l: Array[int] = dilalui_l.duplicate()
	set_l.sort()
	var harap_l: Array[int] = senarai_l.duplicate()
	harap_l.sort()
	var wrap_l: bool = _gaya_semasa(skrin) == awal_l
	# Pergi ke style lelaki pertama (1) dan uji kiri wrap ke 100, kanan balik ke 1.
	for i in senarai_l.size():
		if _gaya_semasa(skrin) == 1:
			break
		_tekan_tombol(skrin, "ButangGayaKanan")
	_tekan_tombol(skrin, "ButangGayaKiri")
	var wrap_kiri_l: bool = _gaya_semasa(skrin) == 100 and str(skrin.get("_jantina")) == "lelaki"
	_tekan_tombol(skrin, "ButangGayaKanan")
	var balik_1: bool = _gaya_semasa(skrin) == 1 and str(skrin.get("_jantina")) == "lelaki"
	_semak(senarai_l.size() == 36 and set_l == harap_l and dilalui_l.size() == 36
			and dilalui_l[0] == awal_l and wrap_l and wrap_kiri_l and balik_1
			and jantina_ok and label_ok,
		label + "a: Male cycle 36 style lelaki sahaja, wrap 100->1 / 1->100, jantina kekal (%d)"
		% dilalui_l.size())

	# Perempuan: 43 style sahaja, wrap 97 -> 6 dan 6 -> 97, jantina kekal.
	_tekan_tombol(skrin, "ButangPerempuan")
	await _tunggu(40)
	var awal_p: int = _gaya_semasa(skrin)
	var senarai_p: Array[int] = ProfilRef.senarai_gaya("perempuan")
	var dilalui_p: Array[int] = []
	var jantina_p_ok: bool = true
	var label_p_ok: bool = true
	for i in senarai_p.size():
		var semasa: int = _gaya_semasa(skrin)
		dilalui_p.append(semasa)
		jantina_p_ok = jantina_p_ok and str(skrin.get("_jantina")) == "perempuan"
		if _label_gaya(skrin) != "Style %d / 79" % (ProfilRef.indeks_gaya(semasa) + 1):
			label_p_ok = false
		_tekan_tombol(skrin, "ButangGayaKanan")
	var set_p: Array[int] = dilalui_p.duplicate()
	set_p.sort()
	var harap_p: Array[int] = senarai_p.duplicate()
	harap_p.sort()
	var wrap_p: bool = _gaya_semasa(skrin) == awal_p
	# Pergi ke style perempuan pertama (6) dan uji kiri wrap ke 97, kanan balik ke 6.
	for i in senarai_p.size():
		if _gaya_semasa(skrin) == 6:
			break
		_tekan_tombol(skrin, "ButangGayaKanan")
	_tekan_tombol(skrin, "ButangGayaKiri")
	var wrap_kiri_p: bool = _gaya_semasa(skrin) == 97 and str(skrin.get("_jantina")) == "perempuan"
	_tekan_tombol(skrin, "ButangGayaKanan")
	var balik_6: bool = _gaya_semasa(skrin) == 6 and str(skrin.get("_jantina")) == "perempuan"
	_semak(senarai_p.size() == 43 and set_p == harap_p and dilalui_p.size() == 43
			and dilalui_p[0] == awal_p and wrap_p and wrap_kiri_p and balik_6
			and jantina_p_ok and label_p_ok,
		label + "b: Female cycle 43 style perempuan sahaja, wrap 97->6 / 6->97, jantina kekal (%d)"
		% dilalui_p.size())
	_tekan_tombol(skrin, "ButangLelaki")
	await _tunggu(40)

func _popup_terbuka(skrin: Control) -> bool:
	var p := skrin.find_child("PopupSahkan", true, false) as Control
	return p != null and p.visible

func _semak_geometri_cipta(skrin: Control, label: String, saiz_skrin: Vector2) -> void:
	var jidar := skrin.find_child("JidarSkrin", true, false) as Control
	var susun := skrin.find_child("Susun", true, false) as VBoxContainer
	var mesej := skrin.find_child("MesejPembuka", true, false) as Label
	var dim := skrin.find_child("LatarGelap", true, false) as ColorRect
	var daftar_skrol := skrin.find_children("*", "ScrollContainer", true, false)
	var ada_panel := skrin.find_child("Panel", true, false) != null \
		or not skrin.find_children("*", "NinePatchRect", true, false).is_empty()
	var ada: bool = jidar != null and susun != null and mesej != null and dim != null
	_semak(ada and not ada_panel and daftar_skrol.is_empty()
			and skrin.find_child("SkrolGaya", true, false) == null
			and skrin.find_child("GridGaya", true, false) == null
			and not _ada_label_teks(skrin, "Hair Style"),
		label + "a: tiada panel/border belakang; kawalan atas latar; tiada grid Hair Style/ScrollContainer")
	if not ada:
		return
	var sr: Rect2 = skrin.get_global_rect()
	var jr: Rect2 = jidar.get_global_rect()
	_semak(dim.get_global_rect().is_equal_approx(sr) and jr.is_equal_approx(sr)
			and dim.color.a >= 0.99,
		label + "b: latar gelap penuh opaque dan jidar skrin memenuhi viewport %.0f x %.0f" % [sr.size.x, sr.size.y])
	var mr: Rect2 = mesej.get_global_rect()
	var prat := skrin.find_child("Pratonton", true, false) as Control
	_semak(mr.position.y >= JIDAR_ATAS_UJI - 0.5 and mr.position.y <= 20.0
			and mr.position.y - sr.position.y <= 20.0
			and mr.position.x >= JIDAR_KIRI_UJI - 0.5
			and sr.end.x - mr.end.x >= JIDAR_KIRI_UJI - 0.5
			and prat != null and mr.end.y <= prat.get_global_rect().position.y + 0.5,
		label + "c: teks pembuka dua baris di bahagian atas skrin (atas %.1f)" % mr.position.y)
	var font := mesej.get_theme_font("font")
	var saiz_font := mesej.get_theme_font_size("font_size")
	var lebar_ok: bool = true
	for baris in mesej.text.split("\n"):
		var lw: float = font.get_string_size(baris, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz_font).x
		if lw > mr.size.x + 0.5:
			lebar_ok = false
	_semak(mesej.text == TEKS_BUKA and mesej.get_line_count() == 2 and lebar_ok,
		label + "d: ayat pembuka dua baris penuh (%d baris, tinggi %.1f)"
		% [mesej.get_line_count(), mr.size.y])
	# Semua kawalan dalam jidar dan tiada pertindihan.
	var had_kiri: float = sr.position.x + JIDAR_KIRI_UJI - 0.5
	var had_kanan: float = sr.end.x - JIDAR_KIRI_UJI + 0.5
	var had_atas: float = sr.position.y + JIDAR_ATAS_UJI - 0.5
	var had_bawah: float = sr.end.y - JIDAR_BAWAH_UJI + 0.5
	var susun_ok: bool = true
	var sebelum: Rect2 = Rect2()
	var ada_sebelum: bool = false
	for anak in susun.get_children():
		if not (anak is Control) or not (anak as Control).visible:
			continue
		var cr: Rect2 = (anak as Control).get_global_rect()
		if cr.position.x < had_kiri or cr.end.x > had_kanan \
				or cr.position.y < had_atas or cr.end.y > had_bawah:
			susun_ok = false
		if ada_sebelum and cr.position.y < sebelum.end.y - 0.5:
			susun_ok = false
		if cr.size.y > 0.0:
			sebelum = cr
			ada_sebelum = true
	_semak(susun_ok, label + "e: semua kumpulan muat dalam jidar skrin tanpa bertindih")
	var dalam_skrin: bool = true
	var kawalan: Array = []
	for nod in skrin.find_children("*", "Control", true, false):
		var c := nod as Control
		if c == null or not c.is_visible_in_tree():
			continue
		if c == mesej or c == prat or c == jidar or c == susun or c == dim:
			continue
		if c is Label or c is Button or c is LineEdit or c is GridContainer or c is HBoxContainer \
				or c is VBoxContainer or c is MarginContainer:
			var r: Rect2 = c.get_global_rect()
			if r.position.x < had_kiri or r.end.x > had_kanan \
					or r.position.y < had_atas or r.end.y > had_bawah:
				dalam_skrin = false
		if c is Button or c is LineEdit or c is GridContainer:
			kawalan.append(c)
	_semak(dalam_skrin, label + "f: semua label, butang, input dan swatch berada dalam skrin (tiada terpotong)")
	# Swatch kulit: 6 bulat, satu baris sahaja.
	var kulit_y: Array = []
	var kulit_x: Array = []
	for i in ProfilRef.WARNA_KULIT.size():
		var sw := skrin.find_child("Kulit%d" % i, true, false) as Button
		if sw != null:
			kulit_y.append(sw.get_global_rect().get_center().y)
			kulit_x.append(sw.get_global_rect().position.x)
	var kulit_1_baris: bool = kulit_y.size() == 6 and kulit_x.size() == 6
	for v in kulit_y:
		if absf(float(v) - float(kulit_y[0])) > 0.6:
			kulit_1_baris = false
	var kulit_kanan: bool = true
	for i in ProfilRef.WARNA_KULIT.size():
		var sw := skrin.find_child("Kulit%d" % i, true, false) as Button
		if sw != null and sw.get_global_rect().end.x > had_kanan:
			kulit_kanan = false
	_semak(kulit_1_baris and kulit_kanan,
		label + "g: 6 swatch Skin Tone dalam 1 baris sahaja dan muat skrin")
	# Swatch rambut: 24 bulat, grid 8 lajur = 3 baris, tiada scrollbar.
	var grid := skrin.find_child("GridRambut", true, false) as GridContainer
	var baris_y: Array = []
	var rambut_kanan: bool = true
	for i in ProfilRef.WARNA_RAMBUT.size():
		var sw := skrin.find_child("Rambut%d" % i, true, false) as Button
		if sw == null:
			continue
		rambut_kanan = rambut_kanan and sw.get_global_rect().end.x <= had_kanan
		var cy: float = sw.get_global_rect().get_center().y
		var wujud: bool = false
		for y in baris_y:
			if absf(float(y) - cy) <= 0.6:
				wujud = true
		if not wujud:
			baris_y.append(cy)
	_semak(grid != null and grid.columns == 8 and ProfilRef.WARNA_RAMBUT.size() == 24
			and baris_y.size() == 3 and rambut_kanan,
		label + "h: 24 swatch Hair Color dalam 3 baris x 8 bulatan, muat skrin tanpa scrollbar (%d baris)"
		% baris_y.size())
	# Butang Back/Confirm di bahagian bawah skrin; tiada pertindihan antara kawalan.
	var aksi := skrin.find_child("BarisAksi", true, false) as Control
	var ar: Rect2 = aksi.get_global_rect() if aksi != null else Rect2()
	var aksi_ok: bool = aksi != null and ar.position.y > mr.end.y \
		and sr.end.y - ar.end.y <= JIDAR_BAWAH_UJI + 1.5 \
		and sr.end.y - ar.end.y >= 0.0 and ar.end.x <= had_kanan and ar.position.x >= had_kiri
	var medan_bawah: float = 0.0
	for c in kawalan:
		var r: Rect2 = (c as Control).get_global_rect()
		if aksi != null and (c == aksi or aksi.is_ancestor_of(c)):
			continue
		if not (c is GridContainer):
			medan_bawah = maxf(medan_bawah, r.end.y)
	_semak(aksi_ok and ar.position.y >= medan_bawah - 0.5,
		label + "i: Back dan Confirm turun di bawah skrin, masih dalam skrin (bawah %.1f px)"
		% (sr.end.y - ar.end.y))
	var bertindih: bool = false
	for i in kawalan.size():
		var a := kawalan[i] as Control
		var ra: Rect2 = a.get_global_rect()
		for j in range(i + 1, kawalan.size()):
			var b := kawalan[j] as Control
			var rb: Rect2 = b.get_global_rect()
			if ra.intersects(rb) and ra.intersection(rb).get_area() > 1.0:
				# GridContainer dan anak-anaknya memang bertindih secara sah.
				if a is GridContainer or b is GridContainer:
					continue
				# Preview dan anak lapisan juga sah; bukan dalam kawalan interaktif.
				bertindih = true
	_semak(not bertindih, label + "j: tiada butang/input/swatch bertindih")
	var kiri := skrin.find_child("ButangGayaKiri", true, false) as Button
	var kanan := skrin.find_child("ButangGayaKanan", true, false) as Button
	var panah_ok: bool = kiri != null and kanan != null and prat != null \
		and kiri.get_global_rect().end.x <= prat.get_global_rect().position.x \
		and kanan.get_global_rect().position.x >= prat.get_global_rect().end.x \
		and absf(kiri.get_global_rect().get_center().y - prat.get_global_rect().get_center().y) <= 1.0 \
		and absf(kanan.get_global_rect().get_center().y - prat.get_global_rect().get_center().y) <= 1.0
	var sb_kiri := kiri.get_theme_stylebox("normal") as StyleBoxFlat if kiri != null else null
	var bulat_ok: bool = sb_kiri != null and sb_kiri.corner_radius_top_left >= int(kiri.size.x * 0.5) - 1
	var label_gaya := skrin.find_child("LabelGaya", true, false) as Label
	var label_bawah: bool = label_gaya != null and prat != null \
		and label_gaya.get_global_rect().position.y >= prat.get_global_rect().end.y - 0.5
	_semak(panah_ok and bulat_ok and label_bawah,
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
	var nisbah: float = pratonton.size.x / maxf(pratonton.size.y, 1.0)
	var tiada_clip: bool = pratonton != null and not pratonton.clip_contents
	var induk: Node = pratonton.get_parent() if pratonton != null else null
	while induk != null:
		if induk is Control and (induk as Control).clip_contents:
			tiada_clip = false
		induk = induk.get_parent()
	var susunan_ok: bool = saiz_ok and pratonton.get_child_count() == 2 \
		and pratonton.get_child(0) == lap_k and pratonton.get_child(1) == lap_r \
		and absf(nisbah - NISBAH_KEPALA_UJI) <= 0.01 \
		and absf(pratonton.size.y - SAIZ_PRATONTON_UJI) <= 0.6 \
		and lap_k.texture != null and lap_r.texture != null \
		and lap_k.texture.get_size() == Vector2(300.0, 340.0) \
		and lap_r.texture.get_size() == Vector2(300.0, 340.0) \
		and lap_k.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED \
		and lap_r.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED \
		and not lap_k.clip_contents and not lap_r.clip_contents and tiada_clip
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

func _warna_shader_lapisan(c: Color, kulit: bool, sasaran: Color, mod_lapisan: int) -> Color:
	var lum: float = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
	var lapisan_rambut: bool = (not kulit) and mod_lapisan == 2
	var asas: float = 0.82 if kulit else (0.58 if lapisan_rambut else 0.50)
	var skala: float
	if lapisan_rambut:
		skala = clampf(lum / asas, 0.38, 1.12)
	else:
		skala = clampf(lum / asas, 0.45, 1.35)
	var w: Color = sasaran * skala
	var sorot: float
	if lapisan_rambut:
		sorot = smoothstep(0.72, 0.97, lum) * 0.10
	else:
		sorot = smoothstep(0.68, 0.95, lum) * (0.06 if kulit else 0.18)
	w = w.lerp(Color.WHITE, sorot)
	return Color(clampf(w.r, 0.0, 1.0), clampf(w.g, 0.0, 1.0), clampf(w.b, 0.0, 1.0), 1.0)

func _semak_aset_kepala() -> void:
	# Semua 79 style: PNG 300x340, telinga baharu pada lapisan kulit (bbox lebih
	# lebar dari rambut), muka Style 26 (fail 65) lut sinar pada lapisan rambut.
	# Hujung atas rambut mesti ada margin (tidak terpotong rata) dan asset rambut
	# bergaris (Style 7 fail 16, Style 72 fail 85) mesti ada isi untuk ditint.
	var semua: Array[int] = ProfilRef.senarai_semua_gaya()
	var saiz_ok: bool = true
	var telinga_ok: bool = true
	var kulit_ada: bool = true
	var atas_ok: bool = true
	for st in semua:
		var g: String = ProfilRef.jantina_untuk_gaya(st)
		var kp: String = "res://assets/aurora/cutout/kepala_variasi/lapisan/%s/kepala_%d_kulit.png" % [g, st]
		var rp: String = "res://assets/aurora/cutout/kepala_variasi/lapisan/%s/kepala_%d_rambut.png" % [g, st]
		var ik := Image.new()
		var ir := Image.new()
		if ik.load(ProjectSettings.globalize_path(kp)) != OK or ir.load(ProjectSettings.globalize_path(rp)) != OK:
			saiz_ok = false
			continue
		if ik.get_size() != Vector2i(300, 340) or ir.get_size() != Vector2i(300, 340):
			saiz_ok = false
		# Hujung atas PNG rambut tidak boleh menyentuh baris 0 (terpotong rata).
		for x in range(300):
			if ir.get_pixel(x, 0).a > 0.12:
				atas_ok = false
				break
		# Telinga baharu: lapisan kulit melebar sampai x <= 12 dan x >= 288
		# (aset lama hanya 22..278); ada kawasan kulit terlihat di luar rambut.
		var min_k: int = 300
		var max_k: int = -1
		var terlihat: int = 0
		for y in range(0, 340, 2):
			for x in range(0, 300, 2):
				var ak: bool = ik.get_pixel(x, y).a > 0.12
				var ar: bool = ir.get_pixel(x, y).a > 0.12
				if ak:
					min_k = mini(min_k, x)
					max_k = maxi(max_k, x)
				if ak and not ar:
					terlihat += 1
		if min_k > 12 or max_k < 288:
			telinga_ok = false
		if terlihat < 150:
			kulit_ada = false
	_semak(semua.size() == 79 and saiz_ok,
		"C6a: semua 79 style ada lapisan kulit+rambut PNG 300x340")
	_semak(telinga_ok and kulit_ada,
		"C6b: telinga baharu pada lapisan kulit semua style; kawasan kulit terlihat cukup")
	_semak(atas_ok,
		"C6d: semua 79 style rambut ada margin atas (tiada hujung terpotong rata pada baris 0)")
	var k65 := Image.new()
	var r65 := Image.new()
	k65.load(ProjectSettings.globalize_path("res://assets/aurora/cutout/kepala_variasi/lapisan/lelaki/kepala_65_kulit.png"))
	r65.load(ProjectSettings.globalize_path("res://assets/aurora/cutout/kepala_variasi/lapisan/lelaki/kepala_65_rambut.png"))
	var r83 := Image.new()
	r83.load(ProjectSettings.globalize_path("res://assets/aurora/cutout/kepala_variasi/lapisan/lelaki/kepala_83_rambut.png"))
	var muka65: bool = k65.get_size() == Vector2i(300, 340) \
		and k65.get_pixel(150, 200).a > 0.9 and r65.get_pixel(150, 200).a < 0.05 \
		and k65.get_pixel(100, 200).a > 0.9 and r65.get_pixel(100, 200).a < 0.05 \
		and r65.get_pixel(35, 200).a > 0.9 and r83.get_pixel(150, 200).a < 0.05
	_semak(muka65, "C6c: Style 26 (fail 65) bukaan muka ikut Skin Tone; rambut hanya cincin rambut")
	var k16 := Image.new()
	var r16 := Image.new()
	k16.load(ProjectSettings.globalize_path("res://assets/aurora/cutout/kepala_variasi/lapisan/lelaki/kepala_16_kulit.png"))
	r16.load(ProjectSettings.globalize_path("res://assets/aurora/cutout/kepala_variasi/lapisan/lelaki/kepala_16_rambut.png"))
	var r85 := Image.new()
	r85.load(ProjectSettings.globalize_path("res://assets/aurora/cutout/kepala_variasi/lapisan/perempuan/kepala_85_rambut.png"))
	var isi_rambut: bool = r16.get_pixel(37, 150).a > 0.9 and r16.get_pixel(37, 150).r < 0.5 \
		and r16.get_pixel(100, 200).a < 0.05 and r85.get_pixel(85, 100).a > 0.9 \
		and r85.get_pixel(150, 190).a < 0.05
	_semak(isi_rambut, "C6e: Style 7 (fail 16) dan Style 72 (fail 85) ada isi rambut untuk ditint, bukaan muka kekal lut sinar")
	# Kontras tint rambut cerah (kuning, putih, kelabu) vs kulit cerah Style 7.
	var kontras_ok: bool = true
	var kulit_cerah: Color = _warna_shader_lapisan(k16.get_pixel(150, 200), true, ProfilRef.warna_kulit_ke(0), 1)
	var lum_kulit: float = 0.299 * kulit_cerah.r + 0.587 * kulit_cerah.g + 0.114 * kulit_cerah.b
	for idx: int in [12, 11, 7]:
		var rambut_hasil: Color = _warna_shader_lapisan(r16.get_pixel(37, 150), false, ProfilRef.warna_rambut_ke(idx), 2)
		var lum_rambut: float = 0.299 * rambut_hasil.r + 0.587 * rambut_hasil.g + 0.114 * rambut_hasil.b
		if absf(lum_rambut - lum_kulit) < 0.30:
			kontras_ok = false
	_semak(kontras_ok, "C6f: tint rambut kuning/putih/kelabu Style 7 kontras jelas dengan kulit cerah")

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

func _semak_safe_area_cipta(skrin: Control, label: String, inset_atas: float,
		inset_bawah: float, jidar_penuh: bool) -> void:
	var sr: Rect2 = skrin.get_global_rect()
	var mesej := skrin.find_child("MesejPembuka", true, false) as Label
	var prat := skrin.find_child("Pratonton", true, false) as Control
	var aksi := skrin.find_child("BarisAksi", true, false) as Control
	var jidar := skrin.find_child("JidarSkrin", true, false) as Control
	var susun := skrin.find_child("Susun", true, false) as Control
	var dim := skrin.find_child("LatarGelap", true, false) as Control
	var had_atas: float = sr.position.y + inset_atas
	var had_bawah: float = sr.end.y - inset_bawah
	var dalam: bool = true
	for nod in skrin.find_children("*", "Control", true, false):
		var c := nod as Control
		if c == null or not c.is_visible_in_tree():
			continue
		if c == mesej or c == prat or c == jidar or c == susun or c == dim:
			continue
		if c is Label or c is Button or c is LineEdit or c is GridContainer \
				or c is HBoxContainer or c is VBoxContainer or c is MarginContainer \
				or c is TextureRect:
			var r: Rect2 = c.get_global_rect()
			if r.position.y < had_atas - 0.5 or r.end.y > had_bawah + 0.5:
				dalam = false
	var bawah_ok: bool = aksi != null and aksi.get_global_rect().end.y <= had_bawah + 0.5 \
		and aksi.get_global_rect().end.y >= sr.end.y - inset_bawah - JIDAR_BAWAH_UJI - 1.5
	var atas_ok: bool = mesej != null and prat != null \
		and mesej.get_global_rect().position.y >= had_atas - 0.5 \
		and prat.get_global_rect().position.y >= had_atas - 0.5 \
		and prat.get_global_rect().position.y >= mesej.get_global_rect().end.y - 0.5
	if jidar_penuh:
		atas_ok = atas_ok and mesej.get_global_rect().position.y \
			>= sr.position.y + JIDAR_ATAS_UJI + inset_atas - 1.0
	_semak(atas_ok,
		label + "a: teks pembuka dan kepala turun di bawah safe area atas (atas %.1f)"
		% (mesej.get_global_rect().position.y if mesej != null else -1.0))
	_semak(dalam and bawah_ok,
		label + "b: semua kandungan muat dalam safe area atas/bawah tanpa terpotong")
	var input_nama := skrin.find_child("InputNama", true, false) as LineEdit
	var kembali := skrin.find_child("ButangKembali", true, false) as Button
	_semak(prat != null and absf(prat.size.y - SAIZ_PRATONTON_UJI) <= 0.6 \
			and input_nama != null and absf(input_nama.size.y - 28.0) <= 0.6 \
			and kembali != null and absf(kembali.size.y - 32.0) <= 0.6,
		label + "c: saiz elemen kekal sama selepas turun ikut safe area")

func _uji_skrin_safe_area() -> void:
	# iPhone ber-notch/Dynamic Island: kandungan turun ikut inset atas/bawah.
	var sv := SubViewport.new()
	sv.name = "SubNotch"
	sv.size = Vector2i(280, 606)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sv)
	SafeAreaRef.inset_paksa = INSET_ATAS_UJI
	SafeAreaRef.inset_bawah_paksa = INSET_BAWAH_UJI
	var skrin := PlayerCreationRef.new()
	sv.add_child(skrin)
	await _tunggu(120)
	_semak(skrin.size.distance_to(Vector2(280.0, 606.0)) <= 1.0,
		"C19: skrin creation portrait ber-notch (%.1f x %.1f)" % [skrin.size.x, skrin.size.y])
	_semak_safe_area_cipta(skrin, "C19", INSET_ATAS_UJI, INSET_BAWAH_UJI, true)
	var susun := skrin.find_child("Susun", true, false) as VBoxContainer
	_semak(susun != null and susun.get_theme_constant("separation") == 4,
		"C19d: jarak menegak asal dikekalkan pada skrin tinggi ber-notch")
	# Perubahan inset semasa berjalan (contoh keluar notch) kembali ke kedudukan asal.
	SafeAreaRef.inset_paksa = 0.0
	SafeAreaRef.inset_bawah_paksa = 0.0
	skrin.call("_terapkan_safe_area")
	await get_tree().process_frame
	var mesej := skrin.find_child("MesejPembuka", true, false) as Label
	var aksi := skrin.find_child("BarisAksi", true, false) as Control
	_semak(mesej != null and absf(mesej.get_global_rect().position.y - JIDAR_ATAS_UJI) <= 1.0 \
			and aksi != null and absf(aksi.get_global_rect().end.y
				- (606.0 - JIDAR_BAWAH_UJI)) <= 1.0,
		"C19e: inset sifar pulihkan kedudukan asal (atas %.1f, bawah %.1f)"
		% [mesej.get_global_rect().position.y if mesej != null else -1.0,
			aksi.get_global_rect().end.y if aksi != null else -1.0])
	sv.queue_free()
	await _tunggu(40)
	# Skrin pendek ber-notch: kandungan masih muat tanpa terpotong di bawah.
	var sv_pendek := SubViewport.new()
	sv_pendek.name = "SubNotchPendek"
	sv_pendek.size = Vector2i(280, 480)
	sv_pendek.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sv_pendek)
	SafeAreaRef.inset_paksa = INSET_ATAS_UJI
	SafeAreaRef.inset_bawah_paksa = 0.0
	var skrin_pendek := PlayerCreationRef.new()
	sv_pendek.add_child(skrin_pendek)
	await _tunggu(120)
	_semak_safe_area_cipta(skrin_pendek, "C20", INSET_ATAS_UJI, 0.0, false)
	sv_pendek.queue_free()
	await _tunggu(40)
	SafeAreaRef.inset_paksa = -1.0
	SafeAreaRef.inset_bawah_paksa = -1.0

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
	_semak(jumlah_kulit == 6 and jumlah_rambut == 24
			and ProfilRef.WARNA_KULIT.size() == 6 and ProfilRef.WARNA_RAMBUT.size() == 24
			and ProfilRef.NAMA_KULIT.size() == 6 and ProfilRef.NAMA_RAMBUT.size() == 24,
		"C4: 6 swatch warna kulit (%d) dan 24 swatch warna rambut (%d) wujud" % [jumlah_kulit, jumlah_rambut])
	# Semua jenis warna asas berbeza; tiada warna pendua rapat.
	var warna_unik: bool = true
	for i in ProfilRef.WARNA_RAMBUT.size():
		for j in range(i + 1, ProfilRef.WARNA_RAMBUT.size()):
			var ca: Color = ProfilRef.WARNA_RAMBUT[i]
			var cb: Color = ProfilRef.WARNA_RAMBUT[j]
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) < 0.16:
				warna_unik = false
	var hitam: Color = ProfilRef.WARNA_KULIT[5]
	var terang: float = hitam.r * 0.299 + hitam.g * 0.587 + hitam.b * 0.114
	_semak(warna_unik and terang <= 0.16
			and ProfilRef.NAMA_RAMBUT.has("Green") and ProfilRef.NAMA_RAMBUT.has("Grey")
			and ProfilRef.NAMA_RAMBUT.has("Orange") and ProfilRef.NAMA_RAMBUT.has("Purple")
			and ProfilRef.NAMA_RAMBUT.has("Teal") and ProfilRef.NAMA_RAMBUT.has("Yellow")
			and ProfilRef.NAMA_RAMBUT.has("White") and ProfilRef.NAMA_RAMBUT.has("Red"),
		"C4b: warna rambut pelbagai jenis/contrast tanpa pendua rapat; Skin Tone ada hitam (%.2f)" % terang)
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
	await _semak_kitaran_jantina(skrin, "C5a")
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
	_tekan_tombol(skrin, "Kulit5")
	_tekan_tombol(skrin, "Rambut23")
	await get_tree().process_frame
	_semak_preview(skrin, "lelaki", 87, 5, 23,
		"C9a: swatch baharu Skin Tone hitam dan Hair Color ke-24 dipakai serta-merta")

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
	# Style 32 / 79 (fail 91): hujung atas PNG tidak terpotong dalam preview.
	_tekan_tombol(skrin, "ButangLelaki")
	await _tunggu(40)
	_pilih_gaya_anak_panah(skrin, 91)
	_tekan_tombol(skrin, "Rambut12")
	await get_tree().process_frame
	_semak(_label_gaya(skrin) == "Style 32 / 79",
		"C12b: Style 32 / 79 boleh dipilih untuk semakan preview")
	_semak_preview(skrin, "lelaki", 91, 0, 12,
		"C12c: Style 32 / 79 (fail 91) rambut kuning papar PNG penuh tanpa clip")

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
	var dim := skrin.find_child("LatarGelap", true, false) as ColorRect if skrin != null else null
	_semak(skrin != null and skrin.is_visible_in_tree() and dim != null
			and dim.color.a >= 0.99 and dim.get_global_rect().is_equal_approx(skrin.get_global_rect()),
		"M1: tekan New Game membuka skrin creation dengan latar gelap opaque penuh skrin")
	if skrin != null:
		_tekan_tombol(skrin, "ButangKembali")
		await _tunggu(80)
	var halaman_menu := menu.find_child("HalamanMenu", true, false) as Control
	_semak(menu.find_child("PlayerCreation", true, false) == null
			and btn_baru.is_visible_in_tree() and not btn_baru.disabled
			and (halaman_menu == null or halaman_menu.visible),
		"M2: Back menutup skrin creation dan menu utama kelihatan semula seperti biasa")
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
	_semak_aset_kepala()
	await _uji_skrin_cipta()
	await _uji_skrin_portrait()
	await _uji_skrin_safe_area()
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
