extends Node2D

## Ujian orientasi transisi BaseState <-> AngkasaState:
## T1-T5: pemain tempatan, sprite baru terus ikut arah hadap lama (+180°)
##        dan tidak berpusing balik bila joystick kekal sama arah.
## T6-T9: pemain jauh MP melalui MultiplayerWorld, sprite baru dan rotation
##        yang dihantar server kekal pada arah hadap yang sama.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const MW_SCRIPT := preload("res://scene/level_3/MultiplayerWorld.gd")

var lulus: bool = true


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_proses(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame


## Arah hadap dunia yang ditunjukkan oleh sprite aktif.
func _arah_hadap_visual(astro: Node, angkasa: bool) -> Vector2:
	if angkasa:
		var sa := astro.get_node_or_null("SpriteAngkasa") as Node2D
		return Vector2.UP.rotated(sa.rotation) if sa != null else Vector2.ZERO
	var sb := astro.get_node_or_null("SpriteBase") as Node2D
	return Vector2.DOWN.rotated(sb.rotation) if sb != null else Vector2.ZERO


func _sama_arah(a: Vector2, b: Vector2) -> bool:
	return a.length() > 0.5 and b.length() > 0.5 and a.normalized().dot(b.normalized()) > 0.9999


func _ready() -> void:
	call_deferred("_jalan")


func _jalan() -> void:
	# --- Pemain tempatan ---
	var astro: Node2D = ASTRO_SCENE.instantiate()
	add_child(astro)
	await _tunggu_proses(4)
	astro.set_meta("local", true)
	var sm = astro.get_node("StateMachine")
	var spr_base := astro.get_node_or_null("SpriteBase") as Sprite2D
	var spr_angkasa := astro.get_node_or_null("SpriteAngkasa") as Sprite2D
	var state_base = sm.get_node_or_null("BaseState")
	var state_angkasa = sm.get_node_or_null("AngkasaState")
	_semak(spr_base != null and spr_angkasa != null and state_base != null and state_angkasa != null,
		"T0: komponen ujian orientasi tersedia")
	if spr_base == null or spr_angkasa == null or state_base == null or state_angkasa == null:
		_selesai()
		return
	_semak(str(sm.get("state_sekarang").name) == "BaseState" and _sama_arah(_arah_hadap_visual(astro, false), Vector2.DOWN),
		"T1: state awal Base kekal menghadap bawah (tiada pusingan semasa mula)")

	# Base -> Angkasa. SpriteAngkasa sengaja diberi rotation basi dahulu.
	spr_base.rotation = 0.0 # arah hadap bawah
	spr_angkasa.rotation = 2.1 # basi dari lawatan angkasa sebelum ini
	var arah_base := _arah_hadap_visual(astro, false)
	sm.call("tukar_state", state_angkasa)
	_semak(str(sm.get("state_sekarang").name) == "AngkasaState"
			and _sama_arah(_arah_hadap_visual(astro, true), arah_base)
			and absf(angle_difference(spr_angkasa.rotation, 0.0 + PI)) < 0.001,
		"T2: Base -> Angkasa terus ikut arah hadap lama (bukan rotation basi)")
	state_angkasa.set("joystick_dir", Vector2.DOWN)
	state_angkasa.set("joystick_active", true)
	var arah_sebelum_fizik := _arah_hadap_visual(astro, true)
	state_angkasa.call("kemas_kini_fizik", 1.0 / 60.0)
	_semak(_sama_arah(_arah_hadap_visual(astro, true), arah_sebelum_fizik)
			and _sama_arah(_arah_hadap_visual(astro, true), Vector2.DOWN),
		"T3: Angkasa dengan joystick bawah tidak berpusing balik selepas tukar")

	# Angkasa -> Base pada arah hadap berbeza (kanan).
	state_angkasa.set("joystick_active", false)
	state_angkasa.set("joystick_dir", Vector2.ZERO)
	spr_angkasa.rotation = PI * 0.5 # menghadap kanan
	spr_base.rotation = -0.9 # basi
	var arah_angkasa := _arah_hadap_visual(astro, true)
	sm.call("tukar_state", state_base)
	_semak(str(sm.get("state_sekarang").name) == "BaseState"
			and _sama_arah(_arah_hadap_visual(astro, false), arah_angkasa)
			and absf(angle_difference(spr_base.rotation, PI * 0.5 + PI)) < 0.001,
		"T4: Angkasa -> Base terus ikut arah hadap lama (bukan rotation basi)")
	state_base.set("joystick_dir", Vector2.RIGHT)
	state_base.set("joystick_active", true)
	var arah_base_sebelum_fizik := _arah_hadap_visual(astro, false)
	state_base.call("kemas_kini_fizik", 1.0 / 60.0)
	_semak(_sama_arah(_arah_hadap_visual(astro, false), arah_base_sebelum_fizik)
			and _sama_arah(_arah_hadap_visual(astro, false), Vector2.RIGHT),
		"T5: Base dengan joystick kanan tidak berpusing balik selepas tukar")

	# --- Pemain jauh MP (laluan MultiplayerWorld yang sama) ---
	var remote: Node2D = ASTRO_SCENE.instantiate()
	remote.set_meta("local", false)
	add_child(remote)
	await _tunggu_proses(4)
	var mw = MW_SCRIPT.new()
	var rsm = remote.get_node("StateMachine")
	var rspr_base := remote.get_node_or_null("SpriteBase") as Sprite2D
	var rspr_angkasa := remote.get_node_or_null("SpriteAngkasa") as Sprite2D
	mw.set("_state_jauh", {"2": "base"})
	mw.set("_putaran_jauh", {"2": {"rot": 0.0, "rot_visual": 0.0}})
	mw.call("_kemas_kini_state_jauh", "2", remote)
	mw.call("_putar_pemain_jauh", "2", remote)
	rspr_base.rotation = 0.0 # jauh di base menghadap bawah
	rspr_angkasa.rotation = 2.0 # rotation basi
	mw.set("_state_jauh", {"2": "angkasa"})
	mw.call("_kemas_kini_state_jauh", "2", remote)
	_semak(rspr_angkasa.visible and not rspr_base.visible
			and _sama_arah(_arah_hadap_visual(remote, true), Vector2.DOWN),
		"T6: MP jauh Base -> Angkasa terus ikut arah hadap (tiada pusingan sementara)")
	mw.set("_putaran_jauh", {"2": {"rot": 0.0, "rot_visual": PI}})
	mw.call("_putar_pemain_jauh", "2", remote)
	_semak(_sama_arah(_arah_hadap_visual(remote, true), Vector2.DOWN),
		"T7: MP jauh rotation server Angkasa sama arah hadap")

	rspr_angkasa.rotation = PI * 0.5 # jauh di angkasa menghadap kanan
	rspr_base.rotation = 1.7 # rotation basi
	mw.set("_state_jauh", {"2": "base"})
	mw.set("_putaran_jauh", {"2": {"rot": 0.0, "rot_visual": -PI * 0.5}})
	mw.call("_kemas_kini_state_jauh", "2", remote)
	_semak(rspr_base.visible and not rspr_angkasa.visible
			and _sama_arah(_arah_hadap_visual(remote, false), Vector2.RIGHT),
		"T8: MP jauh Angkasa -> Base terus ikut arah hadap (tiada pusingan sementara)")
	mw.call("_putar_pemain_jauh", "2", remote)
	_semak(_sama_arah(_arah_hadap_visual(remote, false), Vector2.RIGHT)
			and str(rsm.get("state_sekarang").name) == "BaseState",
		"T9: MP jauh rotation server Base sama arah hadap")

	mw.free()
	remote.queue_free()
	astro.queue_free()
	await _tunggu_proses(2)
	_selesai()


func _selesai() -> void:
	print("LULUS=%s" % str(lulus))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
