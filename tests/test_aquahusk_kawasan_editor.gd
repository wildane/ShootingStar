extends Node2D

## Ujian headless kawasan editor TheAquaHusk:
## - TheAquaHusk.tscn ada nod Area2D KawasanPenuh (810x1440 di -128,-512) dan
##   KawasanGelap (648x1086 di -48,-330), masing-masing dengan CollisionShape2D
##   RectangleShape2D dan tidak aktif sebagai sensor fizik.
## - Skrip membaca kawasan daripada nod ini; nilai lalai sama tepat seperti asal.
## - Menggerak/ubah saiz nod dalam editor mengubah trigger gelap dan topeng
##   penutup luar (shader kawasan_lokal).
## - Panduan editor (PanduanKawasan) wujud, berwarna, di atas bumbung, dan
##   tidak berjalan semasa permainan.

const AQUA := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const POS_AREA := Vector2(250.0, -300.0)
const KAWASAN_PENUH := Rect2(-128.0, -512.0, 810.0, 1440.0)
const KAWASAN_GELAP := Rect2(-48.0, -330.0, 648.0, 1086.0)

var lulus: bool = true


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _rect_skrip(luas: Node2D, nama: String) -> Rect2:
	var area := luas.get_node_or_null(nama)
	if area == null:
		return Rect2()
	var hasil = luas.call("_rect_dari_area", area)
	return hasil if hasil is Rect2 else Rect2()


func _jalan() -> void:
	var luas := AQUA.instantiate() as Node2D
	luas.position = POS_AREA
	add_child(luas)
	await get_tree().process_frame
	luas.set_process(false)

	var penuh := luas.get_node_or_null("KawasanPenuh") as Area2D
	var gelap := luas.get_node_or_null("KawasanGelap") as Area2D
	var bentuk_penuh := luas.get_node_or_null("KawasanPenuh/Bentuk") as CollisionShape2D
	var bentuk_gelap := luas.get_node_or_null("KawasanGelap/Bentuk") as CollisionShape2D
	_semak(penuh != null and gelap != null and bentuk_penuh != null and bentuk_gelap != null,
		"K1: Nod KawasanPenuh/KawasanGelap dan CollisionShape2D wujud dalam TheAquaHusk.tscn")
	if penuh == null or gelap == null or bentuk_penuh == null or bentuk_gelap == null:
		print("LULUS=%s" % lulus)
		get_tree().quit(1)
		return
	_semak(penuh.position == Vector2(-128.0, -512.0) and gelap.position == Vector2(-48.0, -330.0)
			and bentuk_penuh.position == Vector2(405.0, 720.0)
			and bentuk_gelap.position == Vector2(324.0, 543.0),
		"K2: Kedudukan nod kawasan penuh (-128,-512) dan gelap (-48,-330), pusat (405,720)/(324,543)")
	var segi_penuh = bentuk_penuh.shape
	var segi_gelap = bentuk_gelap.shape
	_semak(segi_penuh is RectangleShape2D and segi_gelap is RectangleShape2D
			and (segi_penuh as RectangleShape2D).size == Vector2(810.0, 1440.0)
			and (segi_gelap as RectangleShape2D).size == Vector2(648.0, 1086.0),
		"K3: Bentuk RectangleShape2D penuh 810x1440 dan gelap 648x1086")
	_semak(penuh.collision_layer == 0 and penuh.collision_mask == 0
			and gelap.collision_layer == 0 and gelap.collision_mask == 0
			and not penuh.monitoring and not penuh.monitorable
			and not gelap.monitoring and not gelap.monitorable
			and not penuh.input_pickable and not gelap.input_pickable,
		"K4: Area2D kawasan tidak aktif sebagai sensor fizik/input (logik gelap kekal skrip)")

	var kawasan_penuh_skrip = luas.get("kawasan_lokal")
	var kawasan_gelap_skrip = luas.get("kawasan_gelap_lokal")
	_semak(kawasan_penuh_skrip is Rect2 and (kawasan_penuh_skrip as Rect2).is_equal_approx(KAWASAN_PENUH)
			and kawasan_gelap_skrip is Rect2 and (kawasan_gelap_skrip as Rect2).is_equal_approx(KAWASAN_GELAP),
		"K5: Skrip baca kawasan penuh 810x1440 dan gelap 648x1086 di (-48,-330) daripada nod")
	var m := (luas.get("penutup_luar") as ColorRect).material as ShaderMaterial
	var shader_k = m.get_shader_parameter("kawasan_lokal") if m != null else null
	_semak(shader_k is Vector4 and (shader_k as Vector4).is_equal_approx(Vector4(-128.0, -512.0, 810.0, 1440.0)),
		"K6: Parameter shader kawasan_lokal sama dengan kawasan penuh asal")

	# Trigger gelap ikut sempadan baharu: mula di mulut pintu masuk (bawah 756),
	# tepi kiri/kanan ikut lantai bawah bumbung (-48..600), atas -330.
	_semak(bool(luas.call("dalam_kawasan", POS_AREA + Vector2(277.0, 755.0)))
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(277.0, 757.0)))
			and bool(luas.call("dalam_kawasan", POS_AREA + Vector2(-47.0, 100.0)))
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(-49.0, 100.0)))
			and bool(luas.call("dalam_kawasan", POS_AREA + Vector2(599.0, 100.0)))
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(601.0, 100.0)))
			and bool(luas.call("dalam_kawasan", POS_AREA + Vector2(276.0, -329.0)))
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(276.0, -331.0))),
		"K7: Trigger gelap mula di mulut pintu masuk (bawah 756) dan tepi ikut lantai bawah bumbung")

	# Ubah saiz/kedudukan KawasanGelap seperti dalam editor.
	var pos_gelap_asal := gelap.position
	var pos_bentuk_gelap_asal := bentuk_gelap.position
	var saiz_gelap_asal := (segi_gelap as RectangleShape2D).size
	gelap.position = Vector2(-100.0, -500.0)
	bentuk_gelap.position = Vector2(250.0, 200.0)
	(segi_gelap as RectangleShape2D).size = Vector2(500.0, 400.0)
	luas.call("_kemas_kawasan")
	var gelap_baru = luas.get("kawasan_gelap_lokal")
	_semak(gelap_baru is Rect2 and (gelap_baru as Rect2).is_equal_approx(Rect2(-100.0, -500.0, 500.0, 400.0))
			and bool(luas.call("dalam_kawasan", POS_AREA + Vector2(10.0, -400.0)))
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(277.0, 208.0))),
		"K8: Gerak/ubah saiz KawasanGelap terus mengubah kawasan dan trigger gelap")
	_semak(_rect_skrip(luas, "KawasanGelap").is_equal_approx(Rect2(-100.0, -500.0, 500.0, 400.0)),
		"K9: Rect2 kawasan gelap dikira daripada transform nod dengan tepat")

	# Ubah saiz KawasanPenuh -> parameter shader penutup luar ikut berubah.
	var saiz_penuh_asal := (segi_penuh as RectangleShape2D).size
	(segi_penuh as RectangleShape2D).size = Vector2(600.0, 900.0)
	luas.call("_kemas_kawasan")
	luas.call("_kemas_penutup")
	var shader_baru = m.get_shader_parameter("kawasan_lokal") if m != null else null
	# Pusat CollisionShape2D kekal di (277,208) ruang lokal root, jadi saiz
	# 600x900 bermula di (-23,-242), bukan (-128,-512).
	_semak(shader_baru is Vector4 and (shader_baru as Vector4).is_equal_approx(Vector4(-23.0, -242.0, 600.0, 900.0)),
		"K10: Ubah saiz KawasanPenuh mengemas kini topeng penutup luar (shader kawasan_lokal)")

	# Pulihkan nilai asal dan pastikan logik kembali sama.
	(segi_penuh as RectangleShape2D).size = saiz_penuh_asal
	gelap.position = pos_gelap_asal
	bentuk_gelap.position = pos_bentuk_gelap_asal
	(segi_gelap as RectangleShape2D).size = saiz_gelap_asal
	luas.call("_kemas_kawasan")
	luas.call("_kemas_penutup")
	var gelap_pulih = luas.get("kawasan_gelap_lokal")
	var shader_pulih = m.get_shader_parameter("kawasan_lokal") if m != null else null
	_semak(gelap_pulih is Rect2 and (gelap_pulih as Rect2).is_equal_approx(KAWASAN_GELAP)
			and shader_pulih is Vector4 and (shader_pulih as Vector4).is_equal_approx(Vector4(-128.0, -512.0, 810.0, 1440.0)),
		"K11: Nilai asal dipulihkan; kawasan dan shader kembali tepat")

	# Panduan editor wujud, berwarna, di atas bumbung, dan berhenti semasa main.
	var panduan := luas.get_node_or_null("PanduanKawasan") as Node2D
	var bumbung := luas.get_node_or_null("Bumbung") as Sprite2D
	var skrip_panduan = panduan.get_script() if panduan != null else null
	_semak(panduan != null and bumbung != null and panduan.z_index > bumbung.z_index
			and skrip_panduan != null and str(skrip_panduan.resource_path).ends_with("PanduanKawasanAquaHusk.gd"),
		"K12: PanduanKawasan wujud di atas bumbung dan guna skrip panduan editor")
	_semak(panduan != null and not panduan.is_processing(),
		"K13: PanduanKawasan tidak berjalan semasa permainan")
	if panduan != null:
		var kotak_penuh = panduan.call("_rect_dari_area", penuh)
		var kotak_gelap = panduan.call("_rect_dari_area", gelap)
		var skrip: Script = panduan.get_script()
		var konstan: Dictionary = skrip.get_script_constant_map() if skrip != null else {}
		_semak(kotak_penuh is Rect2 and (kotak_penuh as Rect2).is_equal_approx(KAWASAN_PENUH)
				and kotak_gelap is Rect2 and (kotak_gelap as Rect2).is_equal_approx(KAWASAN_GELAP)
				and str(konstan.get("WARNA_PENUH_GARIS", "")) != ""
				and str(konstan.get("WARNA_GELAP_GARIS", "")) != "",
			"K14: Panduan melukis dua kawasan tepat dengan warna panduan berbeza")

	luas.queue_free()
	await get_tree().process_frame
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
