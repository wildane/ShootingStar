extends Node2D

## Ujian regresi: platform spawn bulat ~18px di titik mula base, pemain baru
## dan respawn di atas platform dengan animasi glow/beam, state BaseState.
## SP: default
## MP: --mod=mp --url=ws://127.0.0.1:8899 (fixture /tmp/platform_mp)

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var EMAIL := "platform.uji@shootingstar.test"
var lulus: bool = true
var _init := false
var _vital_init: Dictionary = {}
var _level: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _on_init(data) -> void:
	if typeof(data) == TYPE_DICTIONARY:
		if typeof(data.get("vital", null)) == TYPE_DICTIONARY:
			_vital_init = data["vital"].duplicate(true)
		_init = true

func _pemain_lokal() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _tunggu_pemain(ms: int) -> Node2D:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		var p := _pemain_lokal()
		if p != null:
			return p
		await get_tree().process_frame
	return _pemain_lokal()

func _semak_platform(level: Node, awalan: String) -> Node2D:
	var platform := level.get_node_or_null("PlatformSpawn") as Node2D
	_semak(platform != null, "%s1: node PlatformSpawn wujud" % awalan)
	if platform == null:
		return null
	_semak(platform.is_in_group("PlatformSpawn"), "%s2: PlatformSpawn dalam kumpulan" % awalan)
	_semak(platform.global_position.distance_to(PlatformSpawn.POSISI_SPAWN) <= 0.5,
		"%s3: platform di titik mula base (%.1f, %.1f)" % [awalan, platform.global_position.x, platform.global_position.y])
	var asas := platform.get_node_or_null("Asas") as Sprite2D
	_semak(asas != null and asas.texture != null
		and asas.texture.resource_path == "res://assets/ui/platform_spawn.png",
		"%s4: platform guna PNG platform_spawn.png" % awalan)
	if asas != null and asas.texture != null:
		var saiz: float = float(asas.texture.get_width()) * absf(asas.scale.x)
		_semak(saiz >= 17.5 and saiz <= 18.5,
			"%s5: saiz platform ~18px (%.2fpx)" % [awalan, saiz])
	_semak(is_equal_approx(float(platform.call("saiz_paparan")), 18.0),
		"%s6: saiz_paparan() = 18px" % awalan)
	var glow := platform.get_node_or_null("Glow") as Sprite2D
	var beam := platform.get_node_or_null("Beam") as Sprite2D
	_semak(glow != null and beam != null and glow.texture == asas.texture and beam.texture == asas.texture,
		"%s7: Glow dan Beam guna PNG platform yang sama" % awalan)
	_semak(platform.find_children("*", "CollisionObject2D", true, false).is_empty()
		and platform.find_children("*", "CollisionShape2D", true, false).is_empty(),
		"%s8: platform tiada collision tambahan" % awalan)
	_semak(glow != null and beam != null, "%s9: Glow dan Beam sedia" % awalan)
	return platform

func _pantau_kesan(platform: Node2D, tempoh_ms: int) -> Dictionary:
	var data := {
		"aktif": false, "nampak": false, "alfa_maks": 0.0, "skala_glow_maks": 0.0,
		"beam_naik_maks": 0.0, "masa_mula": 0, "masa_tamat": 0, "bilangan": int(platform.get("bilangan_kesan")),
	}
	var akhir := Time.get_ticks_msec() + tempoh_ms
	while Time.get_ticks_msec() < akhir:
		var sedang: bool = bool(platform.get("sedang_beranimasi"))
		var glow := platform.get_node_or_null("Glow") as Sprite2D
		var beam := platform.get_node_or_null("Beam") as Sprite2D
		if sedang:
			var sekarang := Time.get_ticks_msec()
			if not bool(data["aktif"]):
				data["aktif"] = true
				data["masa_mula"] = sekarang
			data["masa_tamat"] = 0
			if glow != null and glow.visible:
				data["nampak"] = true
				data["alfa_maks"] = maxf(float(data["alfa_maks"]), glow.modulate.a)
				data["skala_glow_maks"] = maxf(float(data["skala_glow_maks"]), glow.scale.x / maxf(float(platform.get("_skala_asas")), 0.0001))
			if beam != null and beam.visible:
				data["nampak"] = true
				data["beam_naik_maks"] = maxf(float(data["beam_naik_maks"]), -beam.position.y)
		elif bool(data["aktif"]) and int(data["masa_tamat"]) == 0:
			data["masa_tamat"] = Time.get_ticks_msec()
			break
		await get_tree().process_frame
	data["bilangan"] = int(platform.get("bilangan_kesan"))
	return data

func _semak_animasi(data: Dictionary, platform: Node2D, awalan: String) -> void:
	_semak(bool(data["aktif"]) and bool(data["nampak"]),
		"%sA1: animasi platform dimainkan (aktif + glow/beam kelihatan)" % awalan)
	_semak(float(data["alfa_maks"]) >= 0.25,
		"%sA2: glow biru menyala (alfa maks %.2f)" % [awalan, float(data["alfa_maks"])])
	_semak(float(data["skala_glow_maks"]) >= 1.15,
		"%sA3: glow berkembang (skala maks %.2fx)" % [awalan, float(data["skala_glow_maks"])])
	_semak(float(data["beam_naik_maks"]) >= 10.0,
		"%sA4: beam cahaya naik (%.1fpx)" % [awalan, float(data["beam_naik_maks"])])
	var tempoh: int = int(data["masa_tamat"]) - int(data["masa_mula"])
	_semak(tempoh >= 500 and tempoh <= 1400,
		"%sA5: tempoh animasi ~0.6-1s (%.2fs)" % [awalan, float(tempoh) / 1000.0])
	_semak(not bool(platform.get("sedang_beranimasi")),
		"%sA6: animasi tamat" % awalan)
	var glow := platform.get_node_or_null("Glow") as Sprite2D
	var beam := platform.get_node_or_null("Beam") as Sprite2D
	_semak(glow != null and beam != null and not glow.visible and not beam.visible,
		"%sA7: glow dan beam pudar/hilang selepas animasi" % awalan)

func _semak_state_base(pemain: Node2D, awalan: String) -> void:
	var sm = pemain.get_node_or_null("StateMachine")
	var semasa = sm.get("state_sekarang") if sm != null else null
	_semak(semasa != null and str(semasa.name) == "BaseState",
		"%sS1: pemain dalam BaseState" % awalan)

func _z_mutlak(item: CanvasItem) -> int:
	if item == null:
		return -999
	var z: int = item.z_index
	var nod: Node = item
	while nod is CanvasItem and (nod as CanvasItem).z_as_relative:
		nod = nod.get_parent()
		if nod is CanvasItem:
			z += (nod as CanvasItem).z_index
	return z

## Kepala cut-out mesti dilukis di atas platform (bukan tertimbus di bawah
## PlatformSpawn) dan berada dalam kawasan platform pada spawn/respawn.
func _semak_kepala_atas_platform(pemain: Node2D, platform: Node2D, awalan: String) -> void:
	var vis := pemain.get_node_or_null("AuroraVisual")
	var cut := vis.get_node_or_null("CutoutVisual") as Node2D if vis != null else null
	var kp := cut.get_node_or_null("CutKepala") as Sprite2D if cut != null else null
	var asas := platform.get_node_or_null("Asas") as CanvasItem
	_semak(cut != null and kp != null and kp.visible,
		"%sH1: CutKepala kelihatan pada pemain" % awalan)
	if cut == null or kp == null or asas == null:
		return
	var z_kepala: int = _z_mutlak(cut)
	var z_platform: int = _z_mutlak(asas)
	_semak(cut.top_level and not cut.z_as_relative and z_kepala > z_platform,
		"%sH2: kepala dilukis di atas platform (z %d > %d, top_level, z_as_relative=false)"
		% [awalan, z_kepala, z_platform])
	var kotak_platform := Rect2(platform.global_position - Vector2(9.0, 9.0), Vector2(18.0, 18.0))
	_semak(kotak_platform.has_point(kp.global_position),
		"%sH3: kepala berada dalam kawasan platform (%.1f, %.1f)"
		% [awalan, kp.global_position.x, kp.global_position.y])

func _tukar_angkasa(pemain: Node2D) -> void:
	var sm = pemain.get_node_or_null("StateMachine")
	if sm != null:
		var angkasa = sm.get_node_or_null("AngkasaState")
		if angkasa != null and sm.get("state_sekarang") != angkasa and sm.has_method("tukar_state"):
			sm.call("tukar_state", angkasa)

func _uji_pergerakan(pemain: Node2D, awalan: String) -> void:
	var sm = pemain.get_node_or_null("StateMachine")
	var base_state = sm.get_node_or_null("BaseState") if sm != null else null
	_semak(base_state != null, "%sG1: BaseState ada untuk ujian gerak" % awalan)
	if base_state == null:
		return
	var pos_awal: Vector2 = pemain.global_position
	base_state.set("joystick_dir", Vector2.RIGHT)
	await _tunggu(250)
	base_state.set("joystick_dir", Vector2.ZERO)
	var pos_gerak: Vector2 = pemain.global_position
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	_semak(pos_gerak.x > pos_awal.x + 1.5,
		"%sG2: pemain boleh bergerak di atas platform (%.1f -> %.1f)" % [awalan, pos_awal.x, pos_gerak.x])

func _sedia_respawn(pemain: Node2D, hc, rc) -> void:
	_tukar_angkasa(pemain)
	pemain.global_position = PlatformSpawn.POSISI_SPAWN + Vector2(24.0, -20.0)
	hc.set("hp", 0)
	hc.set("is_dead", true)
	rc.set("fade_out_duration", 0.05)
	rc.set("fade_in_duration", 0.05)
	rc.set("_cached_health_component", hc)
	rc.set("_cached_target_sprite", null)

func _uji_sp() -> void:
	_semak(StatusPemainRef.DAMAGE_BILA_KOSONG == false, "SP0: ujian platform SP")
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	var platform := _semak_platform(_level, "SP")
	if platform == null:
		return
	var data_spawn := await _pantau_kesan(platform, 3000)
	_semak_animasi(data_spawn, platform, "SPSPAWN")
	_semak(int(data_spawn["bilangan"]) >= 1, "SPSPAWN8: animasi dicetuskan semasa spawn")
	var pemain := await _tunggu_pemain(1200)
	_semak(pemain != null, "SP10: pemain lokal wujud")
	if pemain == null:
		return
	_semak(pemain.global_position.distance_to(platform.global_position) <= 0.5,
		"SP11: pemain baru spawn di atas platform (%s)" % str(pemain.global_position))
	_semak_state_base(pemain, "SP")
	_semak_kepala_atas_platform(pemain, platform, "SPSPAWN")
	var hc = pemain.get_node_or_null("HealthComponent")
	var rc = pemain.get_node_or_null("RespawnComponent")
	_semak(hc != null and rc != null, "SP12: komponen HP/Respawn wujud")
	if hc == null or rc == null:
		return
	_semak((rc.get("respawn_position") as Vector2).distance_to(platform.global_position) <= 0.5,
		"SP13: titik respawn sama dengan platform")
	var bil_awal: int = int(platform.get("bilangan_kesan"))
	_sedia_respawn(pemain, hc, rc)
	rc.call("_on_respawn_pressed")
	_semak(pemain.global_position.distance_to(platform.global_position) <= 0.5,
		"SPR1: respawn terus ke platform (%s)" % str(pemain.global_position))
	_semak_state_base(pemain, "SPR")
	_semak_kepala_atas_platform(pemain, platform, "SPRESPAWN")
	var data_respawn := await _pantau_kesan(platform, 1500)
	_semak(int(data_respawn["bilangan"]) >= bil_awal + 1,
		"SPR2: animasi dicetuskan semula selepas respawn")
	_semak_animasi(data_respawn, platform, "SPRESPAWN")
	_semak(int(hc.get("hp")) == int(hc.get("max_hp")) and not bool(hc.get("is_dead")),
		"SPR3: HP penuh dan hidup selepas respawn")
	_semak(pemain.global_position.distance_to(platform.global_position) <= 0.5,
		"SPR4: pemain kekal di platform selepas respawn")
	await _uji_pergerakan(pemain, "SP")

func _uji_mp() -> void:
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, EMAIL, "PlatformTest")
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	_semak(_init, "MP0: klien bersambung ke server ujian 8899")
	if not _init:
		return
	var pos_srv: Dictionary = NetworkManager.pos_tersimpan
	_semak(absf(float(pos_srv.get("x", 0.0)) - PlatformSpawn.POSISI_SPAWN.x) <= 0.5
		and absf(float(pos_srv.get("y", 0.0)) - PlatformSpawn.POSISI_SPAWN.y) <= 0.5
		and str(pos_srv.get("state", "")) == "base",
		"MP1: server beri posisi mula platform untuk pemain baru (%s)" % str(pos_srv))
	get_window().size = Vector2i(280, 480)
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	var platform := _semak_platform(_level, "MP")
	if platform == null:
		NetworkManager.putuskan()
		return
	if bool(NetworkManager.get("pos_spawn_pertama")):
		var data_spawn := await _pantau_kesan(platform, 3000)
		_semak_animasi(data_spawn, platform, "MPSPAWN")
		_semak(int(data_spawn["bilangan"]) >= 1, "MPSPAWN8: animasi dicetuskan semasa spawn MP")
	else:
		# Akaun sudah ada lokasi tersimpan (join semula): tiada animasi spawn.
		await _tunggu(600)
		_semak(int(platform.get("bilangan_kesan")) == 0 and not bool(platform.get("sedang_beranimasi")),
			"MPSPAWN8: join semula tiada animasi spawn")
	var pemain := await _tunggu_pemain(1200)
	_semak(pemain != null, "MP10: pemain lokal wujud")
	if pemain == null:
		NetworkManager.putuskan()
		return
	_semak(pemain.global_position.distance_to(platform.global_position) <= 0.5,
		"MP11: pemain baru MP spawn di atas platform (%s)" % str(pemain.global_position))
	_semak_state_base(pemain, "MP")
	_semak_kepala_atas_platform(pemain, platform, "MPSPAWN")
	var hc = pemain.get_node_or_null("HealthComponent")
	var rc = pemain.get_node_or_null("RespawnComponent")
	if hc == null or rc == null:
		_semak(false, "MP12: komponen HP/Respawn wujud")
		NetworkManager.putuskan()
		return
	var bil_awal: int = int(platform.get("bilangan_kesan"))
	_sedia_respawn(pemain, hc, rc)
	rc.call("_on_respawn_pressed")
	_semak(pemain.global_position.distance_to(platform.global_position) <= 0.5,
		"MPR1: respawn klien ke platform")
	_semak_state_base(pemain, "MPR")
	_semak_kepala_atas_platform(pemain, platform, "MPRESPAWN")
	var data_respawn := await _pantau_kesan(platform, 1500)
	_semak(int(data_respawn["bilangan"]) >= bil_awal + 1,
		"MPR2: animasi dicetuskan selepas respawn")
	_semak_animasi(data_respawn, platform, "MPRESPAWN")
	var akhir_respawn := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir_respawn:
		var v: Dictionary = NetworkManager.vital_tersimpan
		if int(v.get("hp", 0)) == int(v.get("max_hp", 0)) and not bool(v.get("mati", true)):
			break
		await get_tree().process_frame
	var v_akhir: Dictionary = NetworkManager.vital_tersimpan
	_semak(int(v_akhir.get("hp", 0)) == int(v_akhir.get("max_hp", 0)) and not bool(v_akhir.get("mati", true)),
		"MPR3: server sahkan HP penuh selepas respawn")
	# Respawn diarahkan server (kesan \"respawn\") juga mesti tukar BaseState &
	# papar animasi walaupun RespawnComponent tidak dipanggil.
	_tukar_angkasa(pemain)
	pemain.global_position = PlatformSpawn.POSISI_SPAWN + Vector2(22.0, 18.0)
	var bil_sebelum: int = int(platform.get("bilangan_kesan"))
	NetworkManager.send({"type": "vital_respawn"})
	var berjaya := false
	var pemerhatian := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < pemerhatian:
		var sm = pemain.get_node_or_null("StateMachine")
		var semasa = sm.get("state_sekarang") if sm != null else null
		if (semasa != null and str(semasa.name) == "BaseState"
				and pemain.global_position.distance_to(PlatformSpawn.POSISI_SPAWN) <= 0.5
				and bool(platform.get("sedang_beranimasi"))):
			berjaya = true
			break
		await get_tree().process_frame
	_semak(berjaya, "MPS1: kesan respawn server tukar ke BaseState di platform dengan animasi")
	_semak(int(platform.get("bilangan_kesan")) > bil_sebelum,
		"MPS2: bilangan animasi bertambah selepas kesan respawn server")
	if berjaya:
		_semak_kepala_atas_platform(pemain, platform, "MPSERVER")
	if berjaya:
		var data_server := await _pantau_kesan(platform, 1500)
		_semak_animasi(data_server, platform, "MPSERVER")
	await _uji_pergerakan(pemain, "MP")
	NetworkManager.putuskan()
	await _tunggu(150)

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
