extends Node2D

## Ujian headless revamp perabot Shooting Star:
## - footprint grid 16px untuk 11 perabot (preview + siap)
## - snap tengah footprint, rotate 90° ikut jam (0/90/180/270)
## - preview merah bila keluar kawasan bina / bertindih
## - panel placement (ikon, nama, Rotate, Cancel balik senarai), kekunci R
## - rotate perabot siap: berjaya, halangan, luar zon, zon larangan, sedang proses
## - save/load rotation (save lama guna lalai 0)
## - MP: snapshot server ada rot, handler putar server dan klien

const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")
const PutaranPerabot := preload("res://scene/level_3/build_system/PutaranPerabot.gd")
const RancanganPerabotRef := preload("res://scene/level_3/build_system/RancanganPerabot.gd")
const BuildSystemRef := preload("res://scene/level_3/build_system/BuildSystem.gd")
const BuildButtonRef := preload("res://scene/level_3/build_system/BuildButton.gd")
const MultiplayerWorldRef := preload("res://scene/level_3/MultiplayerWorld.gd")
const ServerSnapshotRef := preload("res://server/server_snapshot.gd")

const JARAK := 0.6

class WS_Palsu extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		mesej.append(teks)
		return OK

class RancanganPalsu extends Node2D:
	var area_penderia: Area2D

var lulus: bool = true
var _ysort: Node2D
var _pemain: CharacterBody2D
var _bs: Control
var _bs_btn: Button

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu_frame(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func _tunggu_fizik(n: int = 2) -> void:
	for i in n:
		await get_tree().physics_frame

func _dekat(a: float, b: float) -> bool:
	return absf(a - b) <= JARAK

func _bina_dunia() -> void:
	_ysort = Node2D.new()
	_ysort.name = "Y_Sort_Container"
	add_child(_ysort)
	var zon := Area2D.new()
	zon.name = "ZonLantaiUji"
	zon.collision_layer = 4
	zon.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(1200.0, 1200.0)
	cs.shape = rs
	zon.add_child(cs)
	add_child(zon)
	_pemain = CharacterBody2D.new()
	_pemain.name = "PemainUji"
	_pemain.add_to_group("Player")
	_pemain.set_meta("local", true)
	var pc := CollisionShape2D.new()
	var pr := RectangleShape2D.new()
	pr.size = Vector2(8.0, 8.0)
	pc.shape = pr
	_pemain.add_child(pc)
	add_child(_pemain)
	_pemain.global_position = Vector2(-540.0, -540.0)
	await _tunggu_frame(2)
	await _tunggu_fizik(3)

# ----------------------------------------------------------
# 1) Jadual saiz
# ----------------------------------------------------------
func _uji_jadual() -> void:
	var jangka := {
		"smelter": [Vector2(32, 16), Vector2i(2, 1), "horizontal"],
		"fabricator": [Vector2(32, 16), Vector2i(2, 1), "horizontal"],
		"kitchen": [Vector2(32, 16), Vector2i(2, 1), "horizontal"],
		"upgrade": [Vector2(32, 16), Vector2i(2, 1), "horizontal"],
		"research": [Vector2(32, 16), Vector2i(2, 1), "horizontal"],
		"charging": [Vector2(16, 32), Vector2i(2, 1), "vertical"],
		"inverter": [Vector2(16, 32), Vector2i(2, 1), "vertical"],
		"solar": [Vector2(16, 32), Vector2i(2, 1), "vertical"],
		"storage": [Vector2(32, 32), Vector2i(2, 2), "kekal"],
		"turret": [Vector2(16, 16), Vector2i(1, 1), "kekal"],
		"factory": [Vector2(128, 128), Vector2i(8, 8), "kekal"],
	}
	_semak(JADUAL.DATA.size() == 11, "J1: jadual ada 11 perabot (%d)" % JADUAL.DATA.size())
	for kunci in jangka.keys():
		var j = jangka[kunci]
		var d: Dictionary = JADUAL.data(str(kunci))
		_semak(d.get("px", Vector2.ZERO) == j[0] and d.get("grid", Vector2i.ZERO) == j[1]
			and str(d.get("orientasi", "")) == j[2],
			"J2-%s: px=%s grid=%s orientasi=%s" % [str(kunci), str(d.get("px")), str(d.get("grid")), str(d.get("orientasi"))])

# ----------------------------------------------------------
# 2) Kolektor bentuk
# ----------------------------------------------------------
func _kolider_dalam(nod: Node, hanya_rect: bool = true) -> Array:
	var senarai: Array = []
	for anak in nod.get_children():
		if anak is CollisionShape2D:
			if hanya_rect and not (anak.shape is RectangleShape2D):
				continue
			senarai.append(anak)
		elif anak is Area2D:
			for cucu in anak.get_children():
				if cucu is CollisionShape2D:
					if hanya_rect and not (cucu.shape is RectangleShape2D):
						continue
					senarai.append(cucu)
	return senarai

func _bentuk_kolider(nod: Node) -> Vector2:
	var hasil := Vector2.ZERO
	var ada := false
	for k in _kolider_dalam(nod):
		var s: Vector2 = (k.shape as RectangleShape2D).size
		if not ada:
			hasil = s
			ada = true
		else:
			hasil = Vector2(maxf(hasil.x, s.x), maxf(hasil.y, s.y))
	return hasil

func _semak_kolider(nod: Node, px: Vector2, label: String) -> void:
	var area = nod.get("area_penderia")
	_semak(area is Area2D, label + ": Area2D ada")
	if not (area is Area2D):
		return
	var area_node := area as Area2D
	_semak(area_node.position.length() <= 0.01 and absf(area_node.rotation) <= 0.001,
		label + ": Area2D offset (0,0) rot 0")
	var sah := true
	var bilangan := 0
	for anak in area_node.get_children():
		if anak is CollisionShape2D and anak.shape is RectangleShape2D:
			bilangan += 1
			if (anak.shape as RectangleShape2D).size != px or anak.position.length() > 0.01:
				sah = false
	_semak(bilangan >= 1 and sah, label + ": semua bentuk Area2D = %s offset 0" % str(px))
	var badan_sah := true
	var badan_bil := 0
	for anak in nod.get_children():
		if anak is CollisionShape2D and anak.shape is RectangleShape2D:
			badan_bil += 1
			if (anak.shape as RectangleShape2D).size != px or anak.position.length() > 0.01:
				badan_sah = false
	_semak(badan_bil >= 1 and badan_sah, label + ": semua bentuk body = %s offset 0" % str(px))

func _cari_sprite(nod: Node) -> Sprite2D:
	var spr = nod.get("sprite")
	if spr is Sprite2D:
		return spr as Sprite2D
	var anak := nod.get_node_or_null("Sprite2D")
	if anak is Sprite2D:
		return anak as Sprite2D
	return null

func _muat_sprite(spr: Sprite2D, px: Vector2) -> bool:
	if spr == null or spr.texture == null:
		return false
	var ts: Vector2 = spr.texture.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0:
		return false
	var sx := absf(spr.scale.x)
	var sy := absf(spr.scale.y)
	if absf(sx - sy) > 0.001:
		return false
	if ts.x * sx > px.x + JARAK or ts.y * sy > px.y + JARAK:
		return false
	# Nisbah sama dengan tekstur asal (tidak potong/melentur).
	return true

func _saiz_tapak(nod: Node) -> Vector2:
	return RancanganPerabotRef.tapak_dunia(nod).size

func _tengah_grid(pos: Vector2, saiz: Vector2) -> bool:
	var kiri := pos - saiz * 0.5
	return absf(kiri.x - roundf(kiri.x / 16.0) * 16.0) <= 0.05 \
		and absf(kiri.y - roundf(kiri.y / 16.0) * 16.0) <= 0.05

# ----------------------------------------------------------
# 3) Preview + perabot siap: bentuk, sprite, rotate, snap
# ----------------------------------------------------------
func _uji_aset() -> void:
	for kunci in JADUAL.DATA.keys():
		var data: Dictionary = JADUAL.DATA[kunci]
		var px: Vector2 = data["px"]
		# Preview
		var p := (load(str(data["preview"])) as PackedScene).instantiate() as Node2D
		_ysort.add_child(p)
		await _tunggu_frame(2)
		_semak(str(p.get_meta("perabot_kunci", "")) == str(kunci) and not p.has_meta("perabot_actual"),
			"P1-%s: preview dikenali, bukan actual" % str(kunci))
		var area_p = p.get("area_penderia")
		_semak(area_p is Area2D and _dekat(_bentuk_kolider(p).x, px.x) and _dekat(_bentuk_kolider(p).y, px.y),
			"P2-%s-preview: area klik = %s" % [str(kunci), str(px)])
		if area_p is Area2D:
			var area_pn := area_p as Area2D
			_semak(area_pn.position.length() <= 0.01 and absf(area_pn.rotation) <= 0.001,
				"P2-%s-preview: Area2D offset (0,0)" % str(kunci))
		var spr := _cari_sprite(p)
		_semak(_muat_sprite(spr, px), "P3-%s: sprite preview muat dalam %s tanpa potong" % [str(kunci), str(px)])
		# Kitar putaran preview 0->90->180->270->0, tapak bertukar 2x1 <-> 1x2.
		var pusing_ok := true
		for langkah in range(1, 5):
			JADUAL.putar_preview(p)
			await _tunggu_frame(1)
			var jangka_rot: int = (langkah * 90) % 360
			if JADUAL.rotasi_preview(p) != jangka_rot:
				pusing_ok = false
			var saiz_jangka: Vector2 = JADUAL.saiz_dunia(str(kunci), jangka_rot)
			if not _dekat(_saiz_tapak(p).x, saiz_jangka.x) or not _dekat(_saiz_tapak(p).y, saiz_jangka.y):
				pusing_ok = false
			if absf(p.rotation - deg_to_rad(float(jangka_rot))) > 0.001:
				pusing_ok = false
		_semak(pusing_ok, "P4-%s: rotate preview 0/90/180/270 ikut jam, tapak pusing sekali" % str(kunci))
		# Snap grid: tengah footprint sejajar 16px untuk rotasi 0 dan 90.
		var snap_ok := true
		for rot in [0, 90]:
			JADUAL.guna_putaran(p, rot)
			p.global_position = Vector2(37.3 + float(rot), 51.7 - float(rot))
			JADUAL.snap_preview(p)
			var saiz: Vector2 = JADUAL.saiz_dunia(str(kunci), rot)
			if not _tengah_grid(p.global_position, saiz):
				snap_ok = false
			if absf((p.global_position - saiz * 0.5).x - roundf((p.global_position - saiz * 0.5).x / 16.0) * 16.0) > 0.05:
				snap_ok = false
		_semak(snap_ok, "P5-%s: snap ke tengah footprint grid 16px (0° dan 90°)" % str(kunci))
		p.queue_free()
		await _tunggu_frame(1)
		# Actual
		var a := (load(str(data["actual"])) as PackedScene).instantiate() as Node2D
		_ysort.add_child(a)
		a.global_position = Vector2(64.0, 64.0)
		await _tunggu_frame(3)
		_semak(JADUAL.kunci_actual_daripada_nod(a) == str(kunci), "A1-%s: perabot siap dikenali" % str(kunci))
		if str(kunci) != "factory":
			_semak_kolider(a, px, "A2-%s" % str(kunci))
		else:
			# Space Factory: dinding perimeter dewan 128x128 kekal, dalaman boleh dilalui.
			var extent := Vector2.ZERO
			for k in _kolider_dalam(a):
				var s: Vector2 = (k.shape as RectangleShape2D).size
				var pos: Vector2 = (k as CollisionShape2D).position
				extent.x = maxf(extent.x, absf(pos.x) + s.x * 0.5)
				extent.y = maxf(extent.y, absf(pos.y) + s.y * 0.5)
			_semak(_dekat(extent.x, 64.0) and _dekat(extent.y, 64.0),
				"A2-factory: dinding perimeter Space Factory 128x128 px (extent %s)" % str(extent))
		var spr_a := _cari_sprite(a)
		_semak(_muat_sprite(spr_a, px), "A3-%s: sprite siap muat dalam %s tanpa potong" % [str(kunci), str(px)])
		var btn := a.find_child("ButtonRotate", true, false)
		if btn == null and a.get("_menu") != null:
			btn = (a.get("_menu") as Node).find_child("ButtonRotate", true, false)
		_semak(btn is Button and (btn as Button).text == "Rotate",
			"A4-%s: kad maklumat ada butang Rotate" % str(kunci))
		_semak(JADUAL.rotasi_nod(a) == 0 and absf(a.rotation) <= 0.001,
			"A5-%s: orientasi lalai 0°" % str(kunci))
		a.queue_free()
		await _tunggu_frame(1)

# ----------------------------------------------------------
# 4) Preview merah: luar kawasan bina + bertindih
# ----------------------------------------------------------
func _uji_preview_merah() -> void:
	var data: Dictionary = JADUAL.data("inverter")
	var p := (load(str(data["preview"])) as PackedScene).instantiate() as Node2D
	_ysort.add_child(p)
	await _tunggu_frame(2)
	var spr := _cari_sprite(p)
	p.global_position = Vector2(200.0, 0.0)
	await _tunggu_fizik(3)
	p.imbas_menggunakan_skala_inspector()
	_semak(bool(p.boleh_pasang) and spr != null and spr.modulate.g > spr.modulate.r,
		"M1: preview hijau/boleh diletak dalam zon bina")
	# Rotate 90°: tapak 32x16 masih sah dalam zon.
	JADUAL.putar_preview(p)
	p.global_position = JADUAL.posisi_snap(p.global_position, Vector2(32.0, 16.0))
	await _tunggu_fizik(3)
	p.imbas_menggunakan_skala_inspector()
	_semak(bool(p.boleh_pasang), "M2: preview berputar 90° masih boleh diletak dalam zon")
	# Luar kawasan bina -> merah, tak boleh letak.
	p.global_position = Vector2(700.0, 0.0)
	await _tunggu_fizik(3)
	p.imbas_menggunakan_skala_inspector()
	_semak(not bool(p.boleh_pasang) and spr != null
		and spr.modulate.r > spr.modulate.g and spr.modulate.r > 0.5,
		"M3: preview merah dan tak boleh letak bila keluar kawasan bina")
	# Kembali dalam zon.
	p.global_position = Vector2(200.0, 0.0)
	JADUAL.guna_putaran(p, 0)
	p.global_position = JADUAL.posisi_snap(p.global_position, Vector2(16.0, 32.0))
	await _tunggu_fizik(3)
	p.imbas_menggunakan_skala_inspector()
	_semak(bool(p.boleh_pasang), "M4: preview semula sah selepas kembali ke zon")
	# Rancangan lain bertindih -> merah, tak boleh letak.
	var plan := RancanganPalsu.new()
	plan.add_to_group("RancanganPerabotDiletak")
	var ar := Area2D.new()
	ar.name = "Area2D"
	var pcs := CollisionShape2D.new()
	var prs := RectangleShape2D.new()
	prs.size = Vector2(16.0, 32.0)
	pcs.shape = prs
	ar.add_child(pcs)
	plan.add_child(ar)
	plan.area_penderia = ar
	plan.global_position = Vector2(200.0, 0.0)
	_ysort.add_child(plan)
	await _tunggu_fizik(3)
	p.imbas_menggunakan_skala_inspector()
	_semak(not bool(p.boleh_pasang) and spr != null
		and spr.modulate.r > spr.modulate.g and spr.modulate.r > 0.5,
		"M5: preview merah dan tak boleh letak bila bertindih rancangan lain")
	plan.queue_free()
	p.queue_free()
	await _tunggu_frame(2)

# ----------------------------------------------------------
# 5) UI placement: senarai -> panel -> Rotate -> Cancel -> senarai
# ----------------------------------------------------------
func _uji_panel() -> void:
	_bs = BuildSystemRef.new()
	_bs.name = "BuildSystemUji"
	var hbox := HBoxContainer.new()
	hbox.name = "HBoxContainer"
	_bs.add_child(hbox)
	var tombol_buka := Button.new()
	tombol_buka.name = "BuildButton"
	hbox.add_child(tombol_buka)
	var items := PanelContainer.new()
	items.name = "ItemsPanel"
	hbox.add_child(items)
	_bs_btn = BuildButtonRef.new()
	_bs_btn.name = "PowerInverterButton"
	_bs_btn.set("PREVIEW", "res://scene/level_3/build_system/PowerInverter/PowerInverterPreview.tscn")
	_bs_btn.set("ACTUAL", "res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn")
	items.add_child(_bs_btn)
	add_child(_bs)
	await _tunggu_frame(2)
	await _tunggu_frame(2)

	_bs.call("_on_build_button_pressed")
	await _tunggu_frame(2)
	_semak(bool(_bs.get("menu_terbuka")) and items.visible,
		"U1: tekan Build Perabot -> senarai perabot keluar")

	_bs_btn.call("_pressed")
	await _tunggu_frame(2)
	var bm: Node = get_node("/root/BuildManager")
	var panel = bm.get("panel_penempatan")
	var h = bm.get("hologram_aktif")
	_semak(bool(bm.get("mod_pembinaan")) and is_instance_valid(h),
		"U2: pilih Power Inverter -> mula mod placement")
	_semak(not bool(_bs.get("menu_terbuka")) and not items.visible,
		"U3: senarai tutup selepas pilih perabot")
	_semak(panel != null and is_instance_valid(panel) and bool(panel.get("visible")),
		"U4: panel placement terbuka")
	if panel != null:
		var lbl := panel.find_child("LabelNama", true, false) as Label
		var ikon := panel.find_child("IkonPerabot", true, false) as TextureRect
		var btn_rot := panel.find_child("ButtonRotate", true, false) as Button
		var btn_cancel := panel.find_child("ButtonCancel", true, false) as Button
		_semak(lbl != null and lbl.text.contains("Inverter"),
			"U5: panel papar nama perabot (%s)" % (lbl.text if lbl != null else "-"))
		_semak(ikon != null and ikon.texture != null, "U6: panel papar ikon perabot")
		_semak(btn_rot != null and btn_rot.text == "Rotate"
			and btn_cancel != null and btn_cancel.text == "Cancel",
			"U7: panel ada butang Rotate dan Cancel")
		var pusing_awal := JADUAL.rotasi_preview(h)
		if btn_rot != null:
			btn_rot.emit_signal("pressed")
			await _tunggu_frame(1)
		_semak(JADUAL.rotasi_preview(h) == JADUAL.rotasi_normal(pusing_awal + 90),
			"U8: butang Rotate pusing preview 90° ikut jam (%d°)" % JADUAL.rotasi_preview(h))
		_semak(_dekat(_saiz_tapak(h).x, 32.0) and _dekat(_saiz_tapak(h).y, 16.0),
			"U9: tapak preview bertukar 16x32 -> 32x16 selepas rotate")
		# PC: kekunci R pusing 90° lagi.
		var rot_sebelum := JADUAL.rotasi_preview(h)
		var ev := InputEventKey.new()
		ev.keycode = KEY_R
		ev.physical_keycode = KEY_R
		ev.pressed = true
		bm.call("_input", ev)
		await _tunggu_frame(1)
		_semak(JADUAL.rotasi_preview(h) == JADUAL.rotasi_normal(rot_sebelum + 90),
			"U10: kekunci R pusing preview 90° lagi (%d°)" % JADUAL.rotasi_preview(h))
		if btn_cancel != null:
			btn_cancel.emit_signal("pressed")
			await _tunggu_frame(2)
		_semak(not bool(bm.get("mod_pembinaan")) and not bool(panel.get("visible")),
			"U11: Cancel tutup placement")
		_semak(bool(_bs.get("menu_terbuka")) and items.visible,
			"U12: Cancel balik ke senarai perabot")
	_bs.queue_free()
	await _tunggu_frame(2)

# ----------------------------------------------------------
# 6) Rotate perabot siap + popup + peraturan
# ----------------------------------------------------------
func _ada_notis_english(nod: Node) -> bool:
	var lapis := nod.get_node_or_null("NotisPutaranPerabot")
	if lapis == null:
		return false
	var lbl := lapis.find_child("Teks", true, false) as Label
	if lbl == null:
		return false
	return lbl.text.begins_with("Can't rotate") and not lbl.text.contains("tidak")

func _uji_putar_siap() -> void:
	var scene := load("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn") as PackedScene
	var inv := scene.instantiate() as Node2D
	_ysort.add_child(inv)
	inv.global_position = Vector2(72.0, 48.0)
	await _tunggu_frame(3)
	await _tunggu_fizik(3)

	# Player mesti sentuh area/footprint untuk dekat.
	_pemain.global_position = Vector2(-300.0, -300.0)
	await _tunggu_fizik(3)
	_semak(not bool(inv.get("player_dekat")), "S1: pemain jauh -> player_dekat false")
	_pemain.global_position = inv.global_position
	await _tunggu_fizik(4)
	_semak(bool(inv.get("player_dekat")), "S2: pemain sentuh area/footprint -> player_dekat true")
	_pemain.global_position = Vector2(-300.0, -300.0)
	await _tunggu_fizik(3)
	_semak(not bool(inv.get("player_dekat")), "S3: pemain keluar area -> player_dekat false")

	# Rotate berjaya 90° ikut jam, tapak dan sprite/body/area pusing sekali.
	var ok := PutaranPerabot.cuba_putar(inv)
	await _tunggu_frame(2)
	_semak(ok and JADUAL.rotasi_nod(inv) == 90
		and absf(inv.rotation - deg_to_rad(90.0)) <= 0.001,
		"S4: rotate perabot siap 0° -> 90°")
	_semak(_dekat(inv.global_position.x, 80.0) and _dekat(inv.global_position.y, 40.0),
		"S5: posisi center ikut footprint baharu (%s)" % str(inv.global_position))
	var tapak := _saiz_tapak(inv)
	_semak(_dekat(tapak.x, 32.0) and _dekat(tapak.y, 16.0),
		"S6: tapak dunia bertukar 32x16 (%s)" % str(tapak))
	_semak(_tengah_grid(inv.global_position, tapak), "S7: pusat sejajar grid 16px")
	var area_node = inv.get("area_penderia") as Area2D
	var pusat_area: Vector2 = area_node.global_position
	_semak(_dekat(pusat_area.x, inv.global_position.x) and _dekat(pusat_area.y, inv.global_position.y),
		"S8: area klik pusing sekali dengan pusat sama")

	# Kitar 180/270/0, kembali ke posisi asal.
	PutaranPerabot.cuba_putar(inv)
	PutaranPerabot.cuba_putar(inv)
	PutaranPerabot.cuba_putar(inv)
	await _tunggu_frame(2)
	_semak(JADUAL.rotasi_nod(inv) == 0 and _dekat(inv.global_position.x, 72.0)
		and _dekat(inv.global_position.y, 48.0),
		"S9: kitar 90/180/270/0 kembali ke posisi asal")
	PutaranPerabot.cuba_putar(inv)
	await _tunggu_frame(2)

	# Save component simpan rotation 90 dan save lama lalai 0.
	var sc := inv.get_node_or_null("SaveComponent")
	_semak(sc != null and int((sc.call("get_data") as Dictionary).get("rotation", -1)) == 90,
		"S10: SaveComponent simpan rotation 90")
	var inv_baru := scene.instantiate() as Node2D
	_ysort.add_child(inv_baru)
	inv_baru.global_position = Vector2(300.0, 0.0)
	await _tunggu_frame(2)
	var sc2 := inv_baru.get_node_or_null("SaveComponent")
	_semak(sc2 != null and int((sc2.call("get_data") as Dictionary).get("rotation", -1)) == 0,
		"S11: perabot lalai simpan rotation 0")
	inv_baru.queue_free()
	await _tunggu_frame(1)

	# Halangan -> gagal, popup English, tak berubah.
	var halang := StaticBody2D.new()
	halang.collision_layer = 2
	var hcs := CollisionShape2D.new()
	var hrs := RectangleShape2D.new()
	hrs.size = Vector2(16.0, 32.0)
	hcs.shape = hrs
	halang.add_child(hcs)
	_ysort.add_child(halang)
	halang.global_position = Vector2(72.0, 48.0)
	await _tunggu_fizik(3)
	var berjaya_halang := PutaranPerabot.cuba_putar(inv)
	await _tunggu_frame(1)
	_semak(not berjaya_halang and JADUAL.rotasi_nod(inv) == 90
		and _ada_notis_english(inv),
		"S12: halangan -> rotate ditolak, popup English keluar")
	halang.queue_free()
	await _tunggu_fizik(2)

	# Luar kawasan bina -> gagal + popup English.
	var inv_luar := scene.instantiate() as Node2D
	_ysort.add_child(inv_luar)
	inv_luar.global_position = Vector2(640.0, 0.0)
	await _tunggu_frame(2)
	var semak_luar: Dictionary = JADUAL.semak_putaran(inv_luar, 90)
	var cuba_luar := PutaranPerabot.cuba_putar(inv_luar)
	await _tunggu_frame(1)
	_semak(not bool(semak_luar.get("boleh", true))
		and str(semak_luar.get("sebab", "")).contains("outside build area")
		and not cuba_luar and _ada_notis_english(inv_luar),
		"S13: luar kawasan bina -> ditolak dengan popup English (%s)" % str(semak_luar.get("sebab", "")))
	inv_luar.queue_free()
	await _tunggu_frame(1)

	# Zon larangan -> gagal + popup English.
	var zon_larang := ZonBinaan.cipta_segi(self, "ZonLaranganUji", Vector2(64.0, 64.0), Vector2(72.0, 48.0))
	await _tunggu_fizik(3)
	var semak_larang: Dictionary = JADUAL.semak_putaran(inv, 180)
	var cuba_larang := PutaranPerabot.cuba_putar(inv)
	await _tunggu_frame(1)
	_semak(not bool(semak_larang.get("boleh", true))
		and str(semak_larang.get("sebab", "")).contains("restricted area")
		and not cuba_larang and _ada_notis_english(inv),
		"S14: zon larangan -> ditolak dengan popup English (%s)" % str(semak_larang.get("sebab", "")))
	zon_larang.queue_free()
	await _tunggu_fizik(2)

	# Sedang proses -> gagal + popup English (contoh Smelter sedang lebur).
	var smelter := (load("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn") as PackedScene).instantiate() as Node2D
	_ysort.add_child(smelter)
	smelter.global_position = Vector2(200.0, 0.0)
	await _tunggu_frame(3)
	smelter.set("sedang_lebur", true)
	await _tunggu_frame(1)
	var semak_proses: Dictionary = JADUAL.semak_putaran(smelter, 90)
	var cuba_proses := PutaranPerabot.cuba_putar(smelter)
	await _tunggu_frame(1)
	_semak(not bool(semak_proses.get("boleh", true))
		and str(semak_proses.get("sebab", "")).contains("processing")
		and not cuba_proses and _ada_notis_english(smelter),
		"S15: sedang proses -> ditolak dengan popup English (%s)" % str(semak_proses.get("sebab", "")))
	smelter.set("sedang_lebur", false)
	smelter.queue_free()
	await _tunggu_frame(1)

	# Load rancangan: rotation 90 dipulihkan; save lama tiada rotation -> 0.
	var pelan: Array = [
		{"scene_path": "res://scene/level_3/build_system/PowerInverter/PowerInverterPreview.tscn",
			"pos_x": 420.0, "pos_y": 0.0, "rotation": 90},
		{"scene_path": "res://scene/level_3/build_system/PowerInverter/PowerInverterPreview.tscn",
			"pos_x": 480.0, "pos_y": 0.0},
	]
	get_node("/root/SaveManager").call("_pulihkan_rancangan", _ysort, pelan)
	await _tunggu_frame(3)
	var plan_90: Node2D = null
	var plan_0: Node2D = null
	for n in _ysort.get_children():
		if n is Node2D and not n.is_queued_for_deletion() and n.has_meta("perabot_kunci"):
			if JADUAL.rotasi_preview(n) == 90 and _dekat(n.global_position.x, 420.0):
				plan_90 = n as Node2D
			if JADUAL.rotasi_preview(n) == 0 and _dekat(n.global_position.x, 480.0):
				plan_0 = n as Node2D
	_semak(plan_90 != null, "S16: load rancangan rotation 90 dipulihkan")
	_semak(plan_0 != null, "S17: save lama tanpa rotation guna orientasi lalai 0°")
	if plan_90 != null:
		plan_90.queue_free()
	if plan_0 != null:
		plan_0.queue_free()
	inv.queue_free()
	await _tunggu_frame(2)

# ----------------------------------------------------------
# 7) MP: snapshot server + handler putar + handler klien
# ----------------------------------------------------------
func _uji_mp() -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.is_ready = true
	NetworkManager.user_id = "1"
	var ws := WS_Palsu.new()
	var srv = ServerSnapshotRef.new()
	add_child(srv)
	srv.set("_dunia", self)
	srv.set("_klien", {1: {
		"email": "uji.mputar@shootingstar.test", "pos": Vector2(80.0, 56.0),
		"dalam_kapal": false, "siap": true, "putus": false,
		"jenis_sambungan": "ws", "ws": ws,
	}})
	srv.set("_solar", [{"x": 11.0, "y": 22.0, "hp": 2, "rot": 90}])
	srv.set("_smelter_pemain", [{"x": 33.0, "y": 44.0, "hp": 2, "craft": {}, "rot": 180}])
	srv.set("_charging_station", [{"x": 55.0, "y": 66.0, "hp": 2, "rot": 270}])
	srv.set("_fabricator_pemain", [{"x": 77.0, "y": 88.0, "hp": 2, "craft": {}, "rot": 90}])
	srv.set("_kitchen_pemain", [{"x": 99.0, "y": 110.0, "hp": 2, "craft": {}, "rot": 180}])
	srv.set("_storage", [{"x": 121.0, "y": 132.0, "hp": 2, "simpanan": [], "rot": 270}])
	srv.set("_turret", [{"x": 143.0, "y": 154.0, "hp": 15, "rot": 90}])
	srv.set("_research_meja", [{"x": 165.0, "y": 176.0, "hp": 2, "rot": 180}])
	srv.set("_factory", [{"x": 187.0, "y": 198.0, "hp": 2, "rot": 270, "hologram": {}}])
	srv.set("_upgrade_station", [{"x": 209.0, "y": 220.0, "hp": 2, "rot": 90}])

	var inv := (load("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn") as PackedScene).instantiate() as Node2D
	_ysort.add_child(inv)
	inv.global_position = Vector2(72.0, 48.0)
	inv.set_meta("server_spawned", true)
	await _tunggu_frame(3)
	await _tunggu_fizik(3)

	srv.call("_hantar_snapshot_binaan", 1)
	await _tunggu_frame(2)
	var snap: Dictionary = {}
	for teks in ws.mesej:
		var d = JSON.parse_string(str(teks))
		if typeof(d) == TYPE_DICTIONARY and str(d.get("type", "")) == "snapshot_binaan":
			snap = d
	_semak(not snap.is_empty(), "MP1: server hantar snapshot_binaan")
	var semak_snap := true
	var jangka_snap := {
		"inverter": 0, "solar": 90, "smelter_pemain": 180,
		"charging_station": 270, "fabricator_pemain": 90, "kitchen_pemain": 180,
		"storage": 270, "turret": 90, "research": 180, "factory": 270,
		"upgrade_station": 90,
	}
	for kunci in jangka_snap.keys():
		var arr = snap.get(kunci, [])
		if not (arr is Array) or arr.is_empty():
			semak_snap = false
			continue
		var entri: Dictionary = arr[0]
		if not entri.has("rot") or int(entri.get("rot", -1)) != int(jangka_snap[kunci]):
			semak_snap = false
	_semak(semak_snap, "MP2: snapshot_binaan bawa rotation setiap perabot (11 jenis)")

	# Server rotate perabot siap: sahkan, tukar posisi/rot, siar kesan.
	ws.mesej.clear()
	srv.call("_perabot_putar", 1, {"x": inv.global_position.x, "y": inv.global_position.y, "rot": 90})
	await _tunggu_frame(2)
	var kesan_putar: Dictionary = {}
	for teks in ws.mesej:
		var d = JSON.parse_string(str(teks))
		if typeof(d) == TYPE_DICTIONARY and str(d.get("kesan", "")) == "perabot_putar":
			kesan_putar = d
	_semak(JADUAL.rotasi_nod(inv) == 90 and _dekat(inv.global_position.x, 80.0)
		and _dekat(inv.global_position.y, 40.0),
		"MP3: server _perabot_putar pusing perabot 90° dan posisi baharu")
	_semak(not kesan_putar.is_empty() and int(kesan_putar.get("rot", -1)) == 90
		and _dekat(float(kesan_putar.get("x_lama", 0.0)), 72.0)
		and _dekat(float(kesan_putar.get("x", 0.0)), 80.0),
		"MP4: server siar kesan perabot_putar dengan rot dan posisi lama/baharu")
	inv.queue_free()
	await _tunggu_frame(2)
	srv.queue_free()
	await _tunggu_frame(1)

	# Klien: _main_kesan_*_bina guna rot, _main_kesan_perabot_putar pusing.
	var mw := Node2D.new()
	mw.set_script(MultiplayerWorldRef)
	add_child(mw)
	mw.set_process(false)
	mw.set_physics_process(false)
	await _tunggu_frame(2)
	mw.call("_main_kesan_solar_bina", {"x": 300.0, "y": 120.0, "hp": 2, "rot": 90})
	mw.call("_main_kesan_turret_bina", {"x": 360.0, "y": 120.0, "hp": 15, "hp_maks": 15, "rotasi": 90})
	await _tunggu_frame(3)
	var klien_solar: Node2D = null
	var klien_turret: Node2D = null
	for n in _ysort.get_children():
		if n is Node2D and not n.is_queued_for_deletion():
			if _dekat((n as Node2D).global_position.x, 300.0):
				klien_solar = n as Node2D
			if _dekat((n as Node2D).global_position.x, 360.0):
				klien_turret = n as Node2D
	_semak(klien_solar != null and JADUAL.rotasi_nod(klien_solar) == 90,
		"MP5: klien _main_kesan_solar_bina guna rot 90")
	_semak(klien_turret != null and JADUAL.rotasi_nod(klien_turret) == 90,
		"MP6: klien _main_kesan_turret_bina guna rotasi 90")
	if klien_solar != null:
		mw.call("_main_kesan_perabot_putar", {"x_lama": 300.0, "y_lama": 120.0,
			"x": 312.0, "y": 112.0, "rot": 180})
		await _tunggu_frame(2)
		_semak(JADUAL.rotasi_nod(klien_solar) == 180
			and _dekat(klien_solar.global_position.x, 312.0)
			and _dekat(klien_solar.global_position.y, 112.0),
			"MP7: klien _main_kesan_perabot_putar guna posisi dan rot 180")
		klien_solar.queue_free()
	if klien_turret != null:
		klien_turret.queue_free()
	mw.queue_free()
	await _tunggu_frame(2)
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.user_id = ""

func _jalan() -> void:
	_bina_dunia()
	await _tunggu_fizik(2)
	_uji_jadual()
	await _uji_aset()
	await _uji_preview_merah()
	await _uji_panel()
	await _uji_putar_siap()
	await _uji_mp()
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
