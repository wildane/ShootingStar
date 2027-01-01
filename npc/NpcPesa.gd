extends Node

## NPC PesaTheBot dalam dunia (SP tempatan dan dunia server MP).
## NPC ialah pemain astro sebenar (scene astro2) yang digerakkan oleh
## bot_main dan modul bot sedia ada dalam mod NPC. Pergerakan guna
## CharacterBody2D/move_and_slide dan tenaga EnergyComponent yang sama
## dengan pemain. Interaksi gate dan lombong ikut peraturan SP/MP.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const BotMainScript := preload("res://bot/bot_main.gd")
const BentukLombongRef := preload("res://scene/meteorite/bentuk_lombong.gd")
const KESAN_TELEPORT := preload("res://scene/level_3/build_system/doorway/KesanTeleport.gd")

const POS_AWAL := Vector2(144.0, 20.0)
const NAMA_NPC := "PesaTheBot"
const LAJU_BASE := 120.0
const LAJU_ANGKASA := 50.0
const JIDAR_GATE := 44.0
const JARAK_GATE_KLIK := 36.0
const INSIDE_POS := Vector2(144.0, 128.0)
const OUTSIDE_POS := Vector2(144.0, 200.0)
const SELA_KETUK := 1.0
const JARAK_CAS := 30.0
const KADAR_CAS := 5.0

var id_klien: int = 0
var bot: Node = null
var pemain: CharacterBody2D = null
var _level: Node = null
var _state := "angkasa"
var _kunci_wasd: Array = []
var _arah := Vector2.ZERO
var _pos_sebelum := Vector2.ZERO
var _bergerak := false
var _rot_sprite := 0.0
var _lombong_aktif := false
var _met_lombong: Node2D = null
var _masa_ketuk := 0.0
var _cas_aktif := false
var _debug_bot := true

func hantar_debug_path(data: Dictionary) -> void:
	var server := get_tree().get_first_node_in_group("ServerUtama") if is_inside_tree() else null
	if server != null and server.has_method("terima_bot_path_npc"):
		server.call("terima_bot_path_npc", id_klien, data)

func set_debug_path_on(aktif: bool) -> void:
	if bot != null and is_instance_valid(bot) and bot.has_method("set_debug_path_on"):
		bot.call("set_debug_path_on", aktif)

func set_modul_paksa(modul: String) -> void:
	if bot != null and is_instance_valid(bot) and bot.has_method("set_modul_paksa"):
		bot.call("set_modul_paksa", modul)

func set_debug_bot(aktif: bool) -> void:
	_debug_bot = aktif
	if bot != null and is_instance_valid(bot) and bot.has_method("set_debug_bot"):
		bot.call("set_debug_bot", aktif)
	if pemain == null or not is_instance_valid(pemain):
		return
	var hc := pemain.get_node_or_null("HealthComponent")
	if hc != null:
		hc.set("kebal", aktif)
		if aktif and hc.get("max_hp") != null:
			hc.set("hp", int(hc.get("max_hp")))
		if aktif and hc.get("is_dead") != null:
			hc.set("is_dead", false)
	var ec := pemain.get_node_or_null("EnergyComponent")
	if ec != null:
		ec.set("tenaga_beku", aktif)
		if aktif and ec.get("max_energy") != null:
			ec.set("tenaga", float(ec.get("max_energy")))
	var sp := pemain.get_node_or_null("StatusPemain")
	if sp != null:
		if aktif:
			if sp.has_method("reset_penuh"):
				sp.call("reset_penuh")
			sp.set_process(false)
			sp.set_physics_process(false)
		else:
			sp.set_process(true)
			sp.set_physics_process(true)

## Teleport bot ke titik ujian; state "auto" pilih ikut kedudukan asteroid.
func debug_teleport(pos: Vector2, state: String = "auto") -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	_kunci_wasd.clear()
	_arah = Vector2.ZERO
	_lombong_aktif = false
	_met_lombong = null
	_bergerak = false
	pemain.velocity = Vector2.ZERO
	if pemain.has_method("reset_lapisan_kawasan"):
		pemain.call("reset_lapisan_kawasan")
	pemain.global_position = pos
	var state_baru := state
	if state_baru != "base" and state_baru != "angkasa":
		var dalam := false
		if _level != null:
			var ast := _level.get_node_or_null("Asteroid")
			if ast != null and ast.has_method("dalam_asteroid"):
				dalam = bool(ast.call("dalam_asteroid", pos))
		state_baru = "base" if dalam else "angkasa"
	_pakai_state(state_baru)
	_pos_sebelum = pemain.global_position
	if bot != null and is_instance_valid(bot) and bot.has_method("debug_reset_teleport"):
		bot.call("debug_reset_teleport")
	return true

func _ready() -> void:
	add_to_group("NpcPemain")
	_level = get_parent()
	var ysort := _level.get_node_or_null("Y_Sort_Container") if _level != null else null
	pemain = ASTRO_SCENE.instantiate() as CharacterBody2D
	pemain.name = NAMA_NPC
	pemain.set_meta("local", false)
	if pemain.is_in_group("Player"):
		pemain.remove_from_group("Player")
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.process_mode = Node.PROCESS_MODE_DISABLED
		sm.set_physics_process(false)
		sm.set_process(false)
	var kam := pemain.get_node_or_null("Camera2D")
	if kam != null:
		kam.queue_free()
	if ysort != null:
		ysort.add_child(pemain)
	else:
		_level.add_child(pemain)
	pemain.global_position = POS_AWAL
	_pos_sebelum = pemain.global_position
	_pakai_state("angkasa")
	_putar_visual(0.0)
	bot = BotMainScript.new()
	bot.name = "BotPesa"
	bot.set("mod_npc", true)
	bot.set("npc_host", self)
	bot.set("_level", _level)
	bot.set("_pemain", pemain)
	add_child(bot)
	set_debug_bot(_debug_bot)

func level() -> Node:
	return _level

func pemain_npc() -> CharacterBody2D:
	return pemain

func npc_nama_state() -> String:
	return "BaseState" if _state == "base" else "AngkasaState"

func npc_tenaga() -> float:
	var ec := pemain.get_node_or_null("EnergyComponent") if pemain != null else null
	return float(ec.get("tenaga")) if ec != null else 100.0

func npc_tenaga_maks() -> float:
	var ec := pemain.get_node_or_null("EnergyComponent") if pemain != null else null
	return float(ec.get("max_energy")) if ec != null else 100.0

## Mod debug: tukar state base/angkasa tanpa perlu klik gate.
func debug_set_state(state: String) -> void:
	if state != "base" and state != "angkasa":
		return
	_pakai_state(state)
	if pemain != null and is_instance_valid(pemain):
		_pos_sebelum = pemain.global_position

func _pakai_state(state: String) -> void:
	_state = state
	if pemain == null:
		return
	var angkasa := pemain.get_node_or_null("SpriteAngkasa") as Node2D
	var base := pemain.get_node_or_null("SpriteBase") as Node2D
	if angkasa != null:
		angkasa.visible = state == "angkasa"
	if base != null:
		base.visible = state == "base"

func _putar_visual(sudut: float) -> void:
	_rot_sprite = sudut
	if pemain == null:
		return
	var angkasa := pemain.get_node_or_null("SpriteAngkasa") as Node2D
	var base := pemain.get_node_or_null("SpriteBase") as Node2D
	if angkasa != null:
		angkasa.rotation = sudut
	if base != null:
		base.rotation = sudut

func npc_tekan_wasd(kunci: Array) -> void:
	_kunci_wasd = kunci.duplicate()

func npc_klik_skrin(_pos: Vector2) -> void:
	await get_tree().process_frame

func npc_klik_dunia(pos: Vector2) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var gate := _cari_gate()
	if gate != null and is_instance_valid(gate):
		var pusat_klik: Vector2 = gate.global_position + Vector2(0.0, -8.0)
		if pos.distance_to(pusat_klik) <= JARAK_GATE_KLIK \
				and pemain.global_position.distance_to(gate.global_position) <= JIDAR_GATE:
			_guna_gate(gate)
	await get_tree().process_frame

func npc_kamus_meteorit() -> Dictionary:
	var hasil := {}
	if _level == null or not is_instance_valid(_level):
		return hasil
	var bekas := _level.get_node_or_null("MeteoriteSpawnerContainer")
	if bekas == null:
		return hasil
	for spawner in bekas.get_children():
		var kandungan := spawner.get_node_or_null("Container")
		if kandungan == null:
			continue
		for m in kandungan.get_children():
			if not is_instance_valid(m) or m.is_queued_for_deletion():
				continue
			if not (m is Node2D) or not m.is_in_group("Meteorit"):
				continue
			if m.get("hp") != null and int(m.get("hp")) <= 0:
				continue
			var kunci := ""
			if m.has_meta("id_net"):
				kunci = str(int(m.get_meta("id_net")))
			else:
				kunci = "npc_%d" % m.get_instance_id()
			hasil[kunci] = m
	return hasil

func data_klien() -> Dictionary:
	var pos := pemain.global_position if pemain != null and is_instance_valid(pemain) else Vector2.ZERO
	return {
		"pos": pos, "state": _state, "rot": 0.0, "rot_visual": _rot_sprite,
		"bergerak": _bergerak, "lombong": _keadaan_lombong(),
		"aurora": 0, "dalam_kapal": false,
	}

func _keadaan_lombong() -> Dictionary:
	if not _lombong_aktif or _met_lombong == null or not is_instance_valid(_met_lombong):
		return {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": "", "meteorit": 0, "x": 0.0, "y": 0.0}
	var pos := pemain.global_position if pemain != null and is_instance_valid(pemain) else Vector2.ZERO
	return {
		"hidup": true, "menyentuh": true, "warna": "", "warna_alur": "",
		"meteorit": int(_met_lombong.get_meta("id_net", 0)),
		"x": pos.x, "y": pos.y,
	}

func _cari_gate() -> Node2D:
	var senarai := get_tree().get_nodes_in_group("Pintu")
	for g in senarai:
		if g is Node2D and is_instance_valid(g):
			return g as Node2D
	if _level != null:
		return _level.get_node_or_null("Y_Sort_Container/Doorway") as Node2D
	return null

func _pemain_lokal() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _guna_gate(gate: Node2D) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var pos_lama := pemain.global_position
	var ke_angkasa := pemain.global_position.y > gate.global_position.y
	var pos_baru := INSIDE_POS if ke_angkasa else OUTSIDE_POS
	_main_kesan(pos_lama, false)
	_main_kesan(pos_baru, true)
	pemain.global_position = pos_baru
	_pakai_state("angkasa" if ke_angkasa else "base")
	_pos_sebelum = pos_baru
	var gate_data := gate.get_script() as Script
	if gate_data != null:
		var peta: Dictionary = gate_data.get_script_constant_map()
		if peta.has("INSIDE_POS") and ke_angkasa:
			pemain.global_position = peta["INSIDE_POS"]
		elif peta.has("OUTSIDE_POS") and not ke_angkasa:
			pemain.global_position = peta["OUTSIDE_POS"]
		_pos_sebelum = pemain.global_position

func _main_kesan(pada: Vector2, muncul: bool) -> void:
	if NetworkManager.mod_server:
		return
	var ysort := _level.get_node_or_null("Y_Sort_Container") if _level != null else null
	if ysort == null:
		return
	var kesan := KESAN_TELEPORT.new() as Node2D
	if kesan == null:
		return
	kesan.set("muncul", muncul)
	ysort.add_child(kesan)
	kesan.global_position = pada

func _kira_arah() -> Vector2:
	var arah := Vector2.ZERO
	if _kunci_wasd.has(KEY_D):
		arah.x += 1.0
	if _kunci_wasd.has(KEY_A):
		arah.x -= 1.0
	if _kunci_wasd.has(KEY_S):
		arah.y += 1.0
	if _kunci_wasd.has(KEY_W):
		arah.y -= 1.0
	if arah == Vector2.ZERO:
		return Vector2.ZERO
	return arah.normalized()

func _physics_process(delta: float) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	_arah = _kira_arah()
	var ec := pemain.get_node_or_null("EnergyComponent")
	if _arah != Vector2.ZERO and ec != null and not bool(ec.call("ada_tenaga")):
		_arah = Vector2.ZERO
	var laju := LAJU_BASE if _state == "base" else LAJU_ANGKASA
	pemain.velocity = _arah * laju
	if _arah != Vector2.ZERO and ec != null:
		ec.call("guna_gerak", delta)
	pemain.move_and_slide()
	if _arah != Vector2.ZERO:
		var sudut := _arah.angle() + (PI * 0.5 if _state == "angkasa" else -PI * 0.5)
		_putar_visual(sudut)
	_bergerak = _arah != Vector2.ZERO and pemain.global_position.distance_to(_pos_sebelum) > 0.05
	_pos_sebelum = pemain.global_position
	_kemas_kini_cas(delta)
	_kemas_kini_gate()
	_kemas_kini_lombong(delta)

func _kemas_kini_cas(delta: float) -> void:
	_cas_aktif = false
	if pemain == null or not is_instance_valid(pemain):
		return
	var ec := pemain.get_node_or_null("EnergyComponent")
	if ec == null:
		return
	for st in get_tree().get_nodes_in_group("StesenCas"):
		if not (st is Node2D) or not is_instance_valid(st):
			continue
		var jarak: float = pemain.global_position.distance_to((st as Node2D).global_position)
		if jarak > float(st.get("radius_cas")) if st.get("radius_cas") != null else jarak > JARAK_CAS:
			continue
		if st.get("has_power") != null and not bool(st.get("has_power")):
			continue
		var kadar := float(st.get("kadar_cas")) if st.get("kadar_cas") != null else KADAR_CAS
		ec.set("tenaga", minf(float(ec.get("max_energy")), float(ec.get("tenaga")) + kadar * delta))
		_cas_aktif = true
		break

func _kemas_kini_gate() -> void:
	var gate := _cari_gate()
	if gate == null or not is_instance_valid(gate):
		return
	var npc_dekat: bool = pemain.global_position.distance_to(gate.global_position) <= JIDAR_GATE
	if NetworkManager.mod_server:
		gate.set("player_in_range", npc_dekat)
		return
	var lp := _pemain_lokal()
	var lp_dekat: bool = lp != null and lp.global_position.distance_to(gate.global_position) <= JIDAR_GATE
	gate.set("player_in_range", npc_dekat or lp_dekat)

func _kemas_kini_lombong(delta: float) -> void:
	if _state != "angkasa" or pemain == null or not is_instance_valid(pemain):
		_lombong_aktif = false
		_met_lombong = null
		pemain.remove_meta("batu_lombong_aktif")
		pemain.set_meta("lombong_aktif", false)
		return
	var met := _cari_met_lombong()
	if met != _met_lombong:
		_met_lombong = met
		_masa_ketuk = 0.0
	if met == null:
		_lombong_aktif = false
		pemain.remove_meta("batu_lombong_aktif")
		pemain.set_meta("lombong_aktif", false)
		return
	_lombong_aktif = true
	pemain.set_meta("batu_lombong_aktif", met)
	pemain.set_meta("lombong_aktif", true)
	_masa_ketuk -= delta
	if _masa_ketuk <= 0.0:
		_masa_ketuk = SELA_KETUK
		_ketuk_meteorit(met)

func _cari_met_lombong() -> Node2D:
	var angkasa := pemain.get_node_or_null("SpriteAngkasa") as Node2D
	if angkasa == null:
		return null
	var arah := Vector2.UP.rotated(angkasa.global_rotation)
	var km := npc_kamus_meteorit()
	var terdekat: Node2D = null
	var jarak_terdekat := INF
	for k in km.keys():
		var m = km[k]
		if not (m is Node2D) or not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		var met := m as Node2D
		if not BentukLombongRef.pemain_bersentuh_lombong(pemain, met):
			continue
		if not BentukLombongRef._mengadap_dengan_arah(pemain.global_position, arah, met):
			continue
		var d: float = pemain.global_position.distance_to(met.global_position)
		if d < jarak_terdekat:
			jarak_terdekat = d
			terdekat = met
	return terdekat

func _ketuk_meteorit(met: Node2D) -> void:
	if NetworkManager.mod_server:
		var id_net := int(met.get_meta("id_net", 0))
		if id_net <= 0 or id_klien <= 0:
			return
		var server := get_tree().get_first_node_in_group("ServerUtama")
		if server != null and server.has_method("_lombong_meteorit"):
			server.call("_lombong_meteorit", id_klien, id_net)
		return
	if met.has_method("take_damage"):
		met.call("take_damage")
