extends "res://server/server_npc.gd"

## Server multiplayer SHOOTINGSTAR: WebSocket/WSS (TCP) dan ENet (UDP).
## Jalankan: godot --headless --path . res://server/server.tscn -- --port=8765 [--enet-port=7777] [--seed=N]
## Server ialah pemilik dunia: ia menjalankan simulasi dunia (level_3) dan
## menyiarkan benih dunia, meteorit dan posisi pemain kepada semua klien.

func _ready() -> void:
	add_to_group("ServerUtama")
	var port := PORT_LALAI
	var port_enet := -1
	var seed_arg := 0
	var npc_enabled := false
	var uji_mob_gun := false
	var uji_los_gun := false
	for arg in OS.get_cmdline_user_args():
		if arg == "--npc" or arg == "--npc=1":
			npc_enabled = true
		elif arg == "--uji-mob-gun":
			uji_mob_gun = true
		elif arg == "--uji-los-gun":
			uji_los_gun = true
		elif arg.begins_with("--port="):
			port = int(arg.trim_prefix("--port="))
		elif arg.begins_with("--enet-port="):
			port_enet = int(arg.trim_prefix("--enet-port="))
		elif arg.begins_with("--seed="):
			seed_arg = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--grace-putus="):
			_masa_grace_putus = maxf(0.1, float(arg.trim_prefix("--grace-putus=")))
	if port_enet < 0:
		# Port lalai 7777. Untuk port ujian berasingan (contoh 8899), guna 8898
		# supaya tidak bertembung dengan server hidup di UDP 7777.
		port_enet = PORT_ENET_LALAI if port == PORT_LALAI else maxi(1, port - 1)
	if seed_arg != 0:
		_seed_dunia = seed_arg
	else:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		_seed_dunia = (int(rng.randi()) & 0x7fffffff) + 1
	var ralat := _tcp.listen(port, "*")
	if ralat != OK:
		push_error("[Server] Gagal listen di port %d (ralat %d)" % [port, ralat])
		get_tree().quit(1)
		return
	print("[Server] Mendengar di ws://0.0.0.0:%d" % port)
	_enet = ENetMultiplayerPeer.new()
	_enet.set_bind_ip("*")
	var ralat_enet := _enet.create_server(port_enet, 64)
	if ralat_enet != OK:
		push_error("[Server] Gagal listen ENet di port UDP %d (ralat %d)" % [port_enet, ralat_enet])
		_tcp.stop()
		get_tree().quit(1)
		return
	_enet.peer_connected.connect(_on_enet_peer_connected)
	_enet.peer_disconnected.connect(_on_enet_peer_disconnected)
	print("[Server] Mendengar ENet di udp://0.0.0.0:%d" % port_enet)
	_muat_nama_server()
	_muat_lokasi()
	_muat_karakter()
	_muat_inventori()
	_muat_vital()
	_muat_radar()
	_muat_smelter()
	# Mulakan simulasi dunia sebagai pemilik.
	NetworkManager.mod_server = true
	NetworkManager.seed_dunia = _seed_dunia
	seed(_seed_dunia)
	var scene_dunia := load(SCENE_DUNIA) as PackedScene
	if scene_dunia == null:
		push_error("[Server] Gagal muat %s" % SCENE_DUNIA)
		get_tree().quit(1)
		return
	_dunia = scene_dunia.instantiate()
	_dunia.name = "Dunia"
	add_child(_dunia)
	# Server memacu kerja grid melalui _process (grid_pacu) dengan inventori
	# pemain yang betul; matikan _physics_process single player BuildGrid supaya
	# kerja tidak berjalan dua kali dan tidak memakai proksi sebagai pemain.
	var _grid_awal := _grid_nod()
	if _grid_awal != null:
		_grid_awal.set_physics_process(false)
	_muat_grid()
	var _g0 := _grid_nod()
	if _g0 != null:
		_grid_cetak_terakhir = JSON.stringify(_g0.call("dapatkan_data_save"))
	_muat_inverter()
	_muat_plan()
	_muat_diffuser()
	_muat_diffuser_plan()
	_muat_solar()
	_muat_solar_plan()
	_muat_smelter_pemain()
	_muat_smelter_plan()
	_muat_charging_station()
	_muat_charging_station_plan()
	_muat_fabricator_pemain()
	_muat_fabricator_neutral()
	_muat_fabricator_plan()
	_muat_kitchen_pemain()
	_muat_kitchen_neutral()
	_muat_kitchen_plan()
	_muat_storage()
	_muat_storage_plan()
	_muat_turret()
	_muat_turret_plan()
	_muat_research()
	_muat_research_plan()
	_muat_bee_hive()
	_muat_bee_hive_plan()
	_muat_factory()
	_muat_factory_plan()
	_muat_upgrade_station_pemain()
	_muat_upgrade_station_plan()
	_muat_kapal()
	_muat_beg()
	_muat_identiti_server()
	_muat_biome()
	_muat_habitat()
	_data_server_dimuat = true
	# NPC PesaTheBot dimatikan lalai dalam MP supaya tiada bunyi/kesan lombong
	# hantu tanpa pemain. Hidupkan hanya secara eksplisit dengan --npc=1.
	if npc_enabled:
		_mula_npc_dunia()
	print("[Server] Dunia dimulakan dengan benih %d" % _seed_dunia)
	if uji_mob_gun:
		call_deferred("_spawn_mob_uji_gun", uji_los_gun)

## Mob ujian untuk ujian headless MP Gun (hanya dengan argumen --uji-mob-gun).
## Dengan --uji-los-gun, tambah dinding dan mob kedua di belakangnya.
func _spawn_mob_uji_gun(tambah_los: bool = false) -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var packed := load("res://scene/Mob/HuskLurker/HuskLurker.tscn") as PackedScene
	if packed == null:
		return
	var mob := packed.instantiate() as Node2D
	if mob == null:
		return
	mob.name = "MusuhUjiGun"
	mob.set("max_hp", 20)
	mob.set("jenis_asal", JenisMob.Jenis.AGGRESSIVE)
	_dunia.add_child(mob)
	mob.set("hp", 20)
	mob.global_position = PlatformSpawnRef.POSISI_SPAWN + Vector2(0.0, 15.0)
	mob.set_meta("id_net", 900001)
	# Mob ujian kekal di depannya; AI tidak boleh bergerak ke sebalik dinding Gate.
	mob.set_physics_process(false)
	mob.set_process(false)
	if tambah_los:
		# Dinding ujian antara pemain dan mob kedua (id 900002); mob utama
		# (id 900001) kekal terbuka untuk ujian tembakan biasa.
		var dinding := StaticBody2D.new()
		dinding.name = "DindingUjiGun"
		dinding.collision_layer = 2
		dinding.collision_mask = 0
		var bentuk := CollisionShape2D.new()
		var segi := RectangleShape2D.new()
		segi.size = Vector2(30.0, 14.0)
		bentuk.shape = segi
		dinding.add_child(bentuk)
		_dunia.add_child(dinding)
		dinding.global_position = PlatformSpawnRef.POSISI_SPAWN + Vector2(25.0, 8.0)
		var mob_los := packed.instantiate() as Node2D
		if mob_los != null:
			mob_los.name = "MusuhUjiGunLOS"
			mob_los.set("max_hp", 20)
			mob_los.set("jenis_asal", JenisMob.Jenis.AGGRESSIVE)
			_dunia.add_child(mob_los)
			mob_los.set("hp", 20)
			mob_los.global_position = PlatformSpawnRef.POSISI_SPAWN + Vector2(50.0, 15.0)
			mob_los.set_meta("id_net", 900002)
			mob_los.set_physics_process(false)
			mob_los.set_process(false)

## Titik mula akaun baharu: dekat kawasan binaan server (contoh inverter),
## bukan base neutral singleplayer yang jauh daripada objek dikongsi.
func _pos_awal_pemain_baru() -> Dictionary:
	return {"x": PlatformSpawnRef.POSISI_SPAWN.x, "y": PlatformSpawnRef.POSISI_SPAWN.y, "state": "base",
		"aurora": 0, "peralatan": {}, "tool_weapon": {},
		"peralatan_dura": {}, "tool_weapon_dura": {}, "tool_weapon_upgrade": {},
		"jantina": "lelaki", "kepala": 87}

## Cipta rekod klien baharu untuk satu pengangkutan (ws atau enet).
func _cipta_klien(jenis: String, ws = null, enet_id: int = 0) -> int:
	var id := _id_seterusnya
	_id_seterusnya += 1
	_klien[id] = {
		"jenis_sambungan": jenis, "ws": ws, "enet_id": enet_id,
		"bot_path": false, "debug_bot": _debug_bot_aktif,
		"pos": Vector2.ZERO, "pos_dihantar": false,
		"lokasi": Vector2.ZERO, "nama": "", "state": "base",
		"rot": 0.0, "rot_visual": 0.0, "bergerak": false, "siap": false,
		"putus": false, "putus_masa": 0,
		"email": "", "masa_mula": Time.get_ticks_msec(),
		"masa_aktiviti": Time.get_ticks_msec(), "menunggu_pong": false,
		"lombong": {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": "", "alat": false},
		"vital_masa": 0.0,
		"drone": -1,
		"drone_cooldown": 0.0,
		"dalam_kapal": false,
		"jantina": "lelaki",
		"kepala": 87,
		"aurora": 0,
		"peralatan": {},
		"tool_weapon": {},
		"peralatan_dura": {},
		"tool_weapon_dura": {},
		"tool_weapon_upgrade": {},
		"equip_rev": 0,
		"mayat_id": 0,
		"mayat_masa": 0.0,
		"sarang_id": 0,
		"sarang_masa": 0.0,
		"konsol_id": 0,
		"konsol_masa": 0.0,
		"ship_cooldown": 0.0,
		"kapal_id": 0,
		"id_lapisan_kawasan": 0,
	}
	if jenis == "enet" and enet_id > 0:
		_enet_id_ke_klien[enet_id] = id
	print("[Server] Sambungan baharu id=%d (%s)" % [id, jenis])
	return id

func _on_enet_peer_connected(peer_id: int) -> void:
	if not _enet_id_ke_klien.has(peer_id):
		_cipta_klien("enet", null, peer_id)

func _on_enet_peer_disconnected(peer_id: int) -> void:
	var id := int(_enet_id_ke_klien.get(peer_id, 0))
	_enet_id_ke_klien.erase(peer_id)
	if id > 0 and _klien.has(id):
		print("[Server] Klien ENet keluar id=%d" % id)
		_putus_dengan_grace(id, "sambungan tertutup", false)

## Sambungan putus: kekalkan rekod char dalam grace period supaya dunia terus
## memproses mob/HP/tenaga/kematian. Hanya lepaskan soket lama.
func _putus_dengan_grace(id: int, sebab: String, tutup_soket: bool = true) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	if bool(klien.get("putus", false)):
		return
	if _email_klien(id) == "":
		_buang_klien(id, sebab, tutup_soket)
		return
	print("[Server] Klien id=%d putus (%s); grace %.1fs" % [id, sebab, _masa_grace_putus])
	if bool(klien.get("pos_dihantar", false)):
		klien["lokasi"] = klien.get("pos", Vector2.ZERO)
		_simpan_lokasi_klien(id)
	_simpan_vital_klien(id)
	if _radar_kotor:
		_simpan_radar()
	var jenis := str(klien.get("jenis_sambungan", "ws"))
	if jenis == "enet":
		var peer_id := int(klien.get("enet_id", 0))
		_enet_id_ke_klien.erase(peer_id)
		if tutup_soket and _enet != null and peer_id > 0:
			_enet.disconnect_peer(peer_id)
		klien["enet_id"] = 0
		klien["ws"] = null
	else:
		var ws = klien.get("ws", null)
		if tutup_soket and ws != null:
			var keadaan: int = ws.get_ready_state()
			if keadaan == WebSocketPeer.STATE_OPEN or keadaan == WebSocketPeer.STATE_CONNECTING:
				ws.close(4001, sebab)
		klien["ws"] = null
	klien["putus"] = true
	klien["putus_masa"] = Time.get_ticks_msec()
	klien["menunggu_pong"] = false
	_snap_pending.erase(id)
	_snap_masa_akhir.erase(id)
	_radar_hantar.erase(id)
	_grid_hantar.erase(id)
	if not _klien_ialah_bot(id):
		_debug_kemas_path_aktif()

## Tutup soket satu klien (WS atau ENet) dengan kod/sebab yang sesuai.
func _tutup_soket_klien(id: int, kod: int, sebab: String) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	if str(klien.get("jenis_sambungan", "ws")) == "enet":
		var peer_id := int(klien.get("enet_id", 0))
		if _enet != null and peer_id > 0:
			_enet.disconnect_peer(peer_id)
		return
	var ws = klien.get("ws", null)
	if ws != null:
		ws.close(kod, sebab)

func _process(delta: float) -> void:
	_kemas_kini_bunyi_tertunda(delta)
	_kemas_kini_ikan_mati()
	_kemas_kini_drop_musuh(delta)
	_kemas_kini_mayat_server()
	_kemas_kini_luput_mayat()
	# Poll soket yang ditutup supaya mesej tendang dan close frame sampai ke klien.
	var it := _klien_tutup.size() - 1
	while it >= 0:
		var entri: Dictionary = _klien_tutup[it]
		if str(entri.get("jenis_sambungan", "ws")) == "enet":
			if not bool(entri.get("ditutup", false)) and Time.get_ticks_msec() >= int(entri.get("tutup_pada", 0)):
				entri["ditutup"] = true
				if _enet != null:
					var peer_id := int(entri.get("enet_id", 0))
					if peer_id > 0:
						_enet.disconnect_peer(peer_id)
			if bool(entri.get("ditutup", false)) or Time.get_ticks_msec() - int(entri.get("masa", 0)) > 3000:
				_klien_tutup.remove_at(it)
		else:
			var w = entri.get("ws", null)
			if w == null:
				_klien_tutup.remove_at(it)
			else:
				w.poll()
				if w.get_ready_state() == WebSocketPeer.STATE_CLOSED or Time.get_ticks_msec() - int(entri.get("masa", 0)) > 3000:
					_klien_tutup.remove_at(it)
				elif not bool(entri.get("ditutup", false)) and Time.get_ticks_msec() >= int(entri.get("tutup_pada", 0)):
					entri["ditutup"] = true
					w.close(4001, str(entri.get("sebab", "Disconnect")))
		it -= 1
	while _tcp.is_connection_available():
		var strim := _tcp.take_connection()
		if strim == null:
			continue
		var ws := WebSocketPeer.new()
		ws.inbound_buffer_size = WS_BUFFER_BAIT
		ws.outbound_buffer_size = WS_BUFFER_BAIT
		if ws.accept_stream(strim) != OK:
			continue
		_cipta_klien("ws", ws, 0)
	# Grace period: char kekal hidup sehingga tamat tempoh sebelum despawn.
	var kini_grace := Time.get_ticks_msec()
	for id_g in _klien.keys().duplicate():
		if not _klien.has(id_g):
			continue
		var kg: Dictionary = _klien[id_g]
		if bool(kg.get("putus", false)) and kini_grace - int(kg.get("putus_masa", kini_grace)) >= int(_masa_grace_putus * 1000.0):
			print("[Server] Grace tamat id=%d; despawn char" % int(id_g))
			_buang_klien(int(id_g), "grace tamat")
	# ENet: poll sekali setiap bingkai; peer_connected/peer_disconnected isi _klien.
	if _enet != null:
		_enet.poll()
		while _enet.get_available_packet_count() > 0:
			var peer_id := _enet.get_packet_peer()
			var pakej := _enet.get_packet()
			var id_enet := int(_enet_id_ke_klien.get(peer_id, 0))
			if id_enet > 0 and _klien.has(id_enet):
				_klien[id_enet]["masa_aktiviti"] = Time.get_ticks_msec()
				_klien[id_enet]["menunggu_pong"] = false
				_mesej_masuk(id_enet, pakej.get_string_from_utf8())

	for id in _klien.keys():
		if not _klien.has(id):
			continue
		var klien: Dictionary = _klien[id]
		if bool(klien.get("putus", false)):
			continue
		var jenis := str(klien.get("jenis_sambungan", "ws"))
		if jenis == "ws":
			var ws: WebSocketPeer = klien["ws"]
			ws.poll()
			var keadaan := ws.get_ready_state()
			if keadaan == WebSocketPeer.STATE_OPEN:
				while ws.get_available_packet_count() > 0:
					# Join semula dalam grace memadam id sementara dan pakai id lama.
					if not _klien.has(id):
						break
					_klien[id]["masa_aktiviti"] = Time.get_ticks_msec()
					_klien[id]["menunggu_pong"] = false
					_mesej_masuk(id, ws.get_packet().get_string_from_utf8())
			elif keadaan == WebSocketPeer.STATE_CLOSED:
				if _klien.has(id):
					print("[Server] Klien keluar id=%d" % id)
					_putus_dengan_grace(id, "sambungan tertutup")
				continue
			else:
				continue
		if not _klien.has(id):
			continue
		# Semak had masa senyap: heartbeat / timeout (sama untuk WS dan ENet).
		var senyap_ms := Time.get_ticks_msec() - int(_klien[id].get("masa_aktiviti", _klien[id].get("masa_mula", 0)))
		if senyap_ms > MASA_TIMEOUT_MS:
			print("[Server] Klien timeout id=%d" % id)
			_putus_dengan_grace(id, "heartbeat timeout")
			continue
		if senyap_ms > MASA_HEARTBEAT_MS and not bool(_klien[id].get("menunggu_pong", false)):
			_hantar(id, {"type": "ping"})
			_klien[id]["menunggu_pong"] = true
		if not _klien.has(id):
			continue
		klien = _klien[id]
		if not klien["siap"]:
			if str(klien.get("email", "")) != "":
				klien["siap"] = true
				_debug_kemas_path_aktif()
				# Init hanya medan kecil supaya klien cepat masuk game. Data besar
				# dihantar dalam mesej berasingan sejurus selepas init.
				var init := {"type": "init", "id": str(id), "seed": _seed_dunia, "masa_grace": _masa_grace_putus, "nama_server": _nama_server}
				_hantar(id, init)
				var email := str(klien.get("email", ""))
				var pos_awal: Dictionary
				var pertama_kali := not _lokasi_klien.has(email)
				if not pertama_kali:
					pos_awal = (_lokasi_klien[email] as Dictionary).duplicate(true)
				else:
					# Akaun baharu: mula di kawasan binaan server supaya terus nampak
					# semua objek dikongsi tanpa perlu berjalan jauh atau relog.
					pos_awal = _pos_awal_pemain_baru()
				# Relog/restart: pulangkan pemain ke kapal tersimpan jika masih sah.
				# Ini guna laluan yang sama dengan naik kapal (penunggang kapal +
				# snapshot kapal), bukan teleport baharu.
				var mahu_dalam := bool(pos_awal.get("dalam_kapal", false))
				var kid_pulih := 0
				if has_method("_kapal_pulihkan_penunggang"):
					kid_pulih = int(call("_kapal_pulihkan_penunggang", id, pos_awal))
				if kid_pulih > 0 and _lokasi_klien.has(email):
					pos_awal = (_lokasi_klien[email] as Dictionary).duplicate(true)
				elif mahu_dalam:
					# Kapal sudah tiada/rosak: spawn normal di lokasi selamat (platform).
					var pos_selamat := PlatformSpawnRef.POSISI_SPAWN
					_klien[id]["pos"] = pos_selamat
					_klien[id]["pos_dihantar"] = true
					_klien[id]["lokasi"] = pos_selamat
					_klien[id]["state"] = "base"
					_klien[id]["dalam_kapal"] = false
					_klien[id]["kapal_id"] = 0
					_lokasi_klien[email] = _rekod_lokasi_dari_klien(_klien[id])
					_kotor = true
					_simpan_lokasi()
					pos_awal = (_lokasi_klien[email] as Dictionary).duplicate(true)
				_hantar(id, {"type": "pos_tersimpan", "pos_tersimpan": pos_awal,
					"spawn_pertama": pertama_kali})
				_hantar_inventori(id)
				# HP dan tenaga tersimpan (nilai rasmi server) untuk email ini.
				var vv: Dictionary = _vital_email(email)
				_klien[id]["vital_masa"] = Time.get_ticks_msec()
				_klien[id]["vital_tenaga"] = float(vv["tenaga"])
				_klien[id]["vital_hp"] = int(vv["hp"])
				_hantar(id, {"type": "vital", "vital": _vital_untuk(email)})
				_hantar_skill(id)
				# Grid dihantar selepas klien sedia (mesej minta_grid_awal dari dunia).
				# Radar dihantar berasingan dan berkeping selepas init.
				_mula_hantar_radar(id, email)
				_hantar_snapshot_kepada(id, _data_dunia(), true)
				_hantar_world()
				_hantar_kapal_kepada(id, true)
				_hantar_beg_kepada(id)
				_hantar_smelter_kepada(id, true)
				_hantar_power_kepada(id, true)
				_hantar_semua_drone_state(id)
				# Snapshot penuh dihantar terus masa join supaya semua objek server
				# (inverter, solar, plan, kilang, perabot) wujud pada klien baharu.
				_hantar_snapshot_binaan(id)
			elif Time.get_ticks_msec() - int(klien.get("masa_mula", 0)) > MASA_JOIN_MS:
				_tutup_soket_klien(id, 1008, "Valid email required")
				_buang_klien(id, "tiada email")

	# Selesaikan reload pistol tertunda selepas semua mesej klien dalam tick ini
	# diproses, supaya dua tembakan serentak dua tangan diterima bersama.
	_gun_finalize_reload_semua()
	# Siar kematian mob selepas mesej klien diproses dan sebelum snapshot musuh
	# seterusnya, supaya kesan tiba dahulu sebelum cermin mob dibuang.
	_kemas_kini_musuh_mati()
	_kemas_kini_lendir()
	_kemas_kini_sengat()
	_simpan_karakter_kotor(delta)

	_masa_hantar += delta
	if _masa_hantar >= JARAK_HANTAR:
		_masa_hantar = 0.0
		_hantar_world()

	_masa_dunia += delta
	if _masa_dunia >= JARAK_DUNIA:
		_masa_dunia = 0.0
		_hantar_dunia()

	_masa_musuh += delta
	if _masa_musuh >= JARAK_MUSUH:
		_masa_musuh = 0.0
		_hantar_musuh()
	_masa_musuh_laju += delta
	if _masa_musuh_laju >= JARAK_MUSUH_LAJU:
		_masa_musuh_laju = 0.0
		_hantar_musuh_lari()

	_tick_kapal(delta)
	_tick_beg(delta)
	_masa_kapal += delta
	if _masa_kapal >= JARAK_KAPAL:
		_masa_kapal = 0.0
		_hantar_kapal()

	_tick_smelter(delta)
	_tick_smelter_pemain(delta)
	_tick_fabricator_pemain(delta)
	_tick_kitchen_pemain(delta)
	_tick_drone_peluru(delta)
	_tick_ship_peluru(delta)
	_tick_turret(delta)
	_tick_research(delta)
	_tick_factory(delta)
	_tick_habitat(delta)
	_masa_smelter += delta
	if _smelter_kotor and _masa_smelter >= JARAK_SMELTER:
		_masa_smelter = 0.0
		_smelter_kotor = false
		_hantar_smelter()

	_masa_power += delta
	if _masa_power >= JARAK_POWER:
		_masa_power = 0.0
		if _dunia != null and is_instance_valid(_dunia):
			PowerGrid.proses(_dunia.get_tree())
		_hantar_power()

	_masa_simpan += delta
	if _kotor and _masa_simpan >= SELANG_SIMPAN_LOKASI:
		_masa_simpan = 0.0
		_simpan_lokasi()
	_tick_vital(delta)
	_kemas_kini_npc()
	_kemas_kini_proksi_pemain()
	_tick_tamat_makanan()
	_masa_simpan_vital += delta
	if _vital_kotor and _masa_simpan_vital >= SELANG_SIMPAN_VITAL:
		_masa_simpan_vital = 0.0
		_simpan_vital()
	_masa_simpan_radar += delta
	if _radar_kotor and _masa_simpan_radar >= SELANG_SIMPAN_RADAR:
		_simpan_radar()

	# Grid binaan: pacu pembinaan/nyahbina/baiki ikut pemain terdekat.
	# Hanya jalan bila ada kerja; ini elak tulis/sync grid setiap frame bila kosong.
	var grid_pacu := _grid_nod()
	if grid_pacu != null and not _klien.is_empty():
		var pending: Array = []
		var rancang = grid_pacu.get("_rancang")
		if typeof(rancang) == TYPE_DICTIONARY:
			for g in rancang.keys():
				pending.append(g)
		var padam = grid_pacu.get("_padam_tanda")
		if typeof(padam) == TYPE_DICTIONARY:
			for g in padam.keys():
				pending.append(g)
		var baiki = grid_pacu.get("_baiki_tanda")
		if typeof(baiki) == TYPE_DICTIONARY:
			for g in baiki.keys():
				pending.append(g)
		var bina_kemajuan = grid_pacu.get("_bina_kemajuan")
		var padam_kemajuan = grid_pacu.get("_padam_kemajuan")
		var baiki_kemajuan = grid_pacu.get("_baiki_kemajuan")
		var ada_kerja_grid: bool = not pending.is_empty() \
			or (typeof(bina_kemajuan) == TYPE_DICTIONARY and not bina_kemajuan.is_empty()) \
			or (typeof(padam_kemajuan) == TYPE_DICTIONARY and not padam_kemajuan.is_empty()) \
			or (typeof(baiki_kemajuan) == TYPE_DICTIONARY and not baiki_kemajuan.is_empty())
		if ada_kerja_grid:
			# Pilih klien yang paling dekat dengan mana-mana rancangan/tanda.
			var pilih_id := -1
			var pilih_pos := Vector2.ZERO
			var pilih_email := ""
			var best := INF
			for id in _klien.keys():
				if not _klien[id].get("siap", false):
					continue
				# Pemain dalam kapal tidak boleh memacu binaan grid.
				if has_method("_kapal_klien_dalam_kapal") and bool(call("_kapal_klien_dalam_kapal", int(id))):
					continue
				var pos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
				var dmin := INF
				for g in pending:
					var gc: Vector2 = grid_pacu.to_global(grid_pacu.call("_tengah_sel", g))
					dmin = minf(dmin, pos.distance_to(gc))
				if pending.is_empty():
					dmin = 0.0
				if dmin < best:
					best = dmin
					pilih_id = int(id)
					pilih_pos = pos
					pilih_email = str(_klien[id].get("email", ""))
			if pilih_id == -1:
				for id in _klien.keys():
					if not _klien[id].get("siap", false):
						continue
					if has_method("_kapal_klien_dalam_kapal") and bool(call("_kapal_klien_dalam_kapal", int(id))):
						continue
					pilih_id = int(id)
					pilih_pos = _klien[id].get("pos", Vector2.ZERO)
					pilih_email = str(_klien[id].get("email", ""))
					break
			if pilih_id != -1:
				var inv := get_node_or_null("/root/InventoryManager")
				var inv_sebelum := ""
				if inv != null and SkripNetwork.email_sah(pilih_email):
					inv.set("senarai_barang", _konteks_inventori_email(pilih_email).duplicate(true))
					inv.set("_memulihkan", true)
					inv_sebelum = JSON.stringify(inv.get("senarai_barang"))
				grid_pacu.set("faktor_ketahanan_skill", _skill_darab_email(pilih_email, "construction_durability"))
				grid_pacu.set("faktor_baiki_skill", clampf(
					_skill_darab_email(pilih_email, "construction_repair_cost") / maxf(1.0, _skill_darab_email(pilih_email, "mechanic_repair")), 0.1, 1.0))
				grid_pacu.call("_kemas_kini_pembinaan", delta, pilih_pos)
				grid_pacu.call("_kemas_kini_nyahbina", delta, pilih_pos)
				grid_pacu.call("_kemas_kini_baiki", delta, pilih_pos)
				if inv != null and SkripNetwork.email_sah(pilih_email):
					var senarai: Variant = inv.get("senarai_barang")
					var inv_selepas := JSON.stringify(senarai)
					if inv_selepas != inv_sebelum:
						_inventori_klien[pilih_email] = senarai.duplicate(true) if typeof(senarai) == TYPE_ARRAY else _inventori_klien.get(pilih_email, [])
						_inventori_kotor = true
						_simpan_inventori()
						for id2 in _klien.keys():
							if str(_klien[id2].get("email", "")) == pilih_email and _klien[id2].get("siap", false):
								_hantar_inventori(id2)
				if inv != null:
					inv.set("_memulihkan", false)

	_masa_grid += delta
	if not _klien.is_empty() and _masa_grid >= 0.2:
		_masa_grid = 0.0
		_hantar_grid_semua_jika_berubah()

	# Bug 002-2: hantar snapshot pending terbaru ikut kadar terkawal.
	_sedut_snapshot()
	# Hantar keping grid dan radar yang masih tertunggak (berperingkat).
	_sedut_grid_chunk()
	_sedut_radar()

## Pakai profil karakter akaun pada rekod klien (nama, jantina, gaya, warna).
func _kenakan_karakter_klien(id: int, profil: Dictionary) -> void:
	if not _klien.has(id):
		return
	_klien[id]["nama"] = SkripNetwork.nama_sah(str(profil.get("nama_pemain", "")))
	_klien[id]["jantina"] = "perempuan" if str(profil.get("jantina", "lelaki")).to_lower() == "perempuan" else "lelaki"
	_klien[id]["gaya_rambut"] = int(profil.get("gaya_rambut", 0))
	_klien[id]["warna_kulit"] = clampi(int(profil.get("warna_kulit", 0)), 0, 5)
	_klien[id]["warna_rambut"] = clampi(int(profil.get("warna_rambut", 0)), 0, 23)

func _mesej_masuk(id: int, teks: String) -> void:
	var data = JSON.parse_string(teks)
	if typeof(data) != TYPE_DICTIONARY:
		return
	# Pemain dalam kapal tidak boleh merancang atau memulakan/meneruskan
	# pembinaan apa-apa bangunan (semua jenis kapal, semua jenis binaan).
	var jenis_mesej := str(data.get("type", ""))
	if has_method("_kapal_klien_dalam_kapal") and has_method("_mesej_bina_disekat_kapal") \
			and bool(call("_kapal_klien_dalam_kapal", id)) \
			and bool(call("_mesej_bina_disekat_kapal", jenis_mesej)):
		return
	match jenis_mesej:
		"lapisan_kawasan":
			_lapisan_kawasan_mesej(id, data)
		"debug_set":
			if _klien.has(id) and bool(_klien[id].get("siap", false)):
				if data.has("bot_path"):
					_klien[id]["bot_path"] = bool(data.get("bot_path", false))
					if not _klien_ialah_bot(id):
						_debug_kemas_path_aktif()
				if data.has("bot_debug"):
					_debug_set_bot_aktif(bool(data.get("bot_debug", false)))
				if data.has("bot_modul"):
					_debug_set_modul_aktif(str(data.get("bot_modul", "auto")))
		"debug_minta":
			if _klien.has(id):
				_hantar(id, {"type": "debug_state",
					"bot_path": bool(_klien[id].get("bot_path", false)),
					"bot_debug": _debug_bot_aktif,
					"bot_modul": _debug_modul_aktif})
		"bot_path":
			_debug_terima_bot_path(id, data.get("data", data))
		"debug_teleport_bot":
			if _klien.has(id) and bool(_klien[id].get("siap", false)):
				var tx = data.get("x", null)
				var ty = data.get("y", null)
				if (typeof(tx) == TYPE_FLOAT or typeof(tx) == TYPE_INT) and (typeof(ty) == TYPE_FLOAT or typeof(ty) == TYPE_INT):
					var fx := float(tx)
					var fy := float(ty)
					if is_finite(fx) and is_finite(fy):
						_debug_teleport_bot(Vector2(clampf(fx, -100000.0, 100000.0), clampf(fy, -100000.0, 100000.0)), str(data.get("state", "auto")))
		"identiti_minta":
			if _klien.has(id):
				var email_sedia := str(_klien[id].get("email", ""))
				if email_sedia == "":
					var pasangan := _jana_pasangan_identiti()
					_identiti_terpakai.append(pasangan)
					_simpan_identiti_server()
					_hantar(id, {"type": "identiti", "email": str(pasangan.get("email", "")), "nama": str(pasangan.get("nama", ""))})
				else:
					_hantar(id, {"type": "identiti", "email": email_sedia, "nama": str(_klien[id].get("nama", ""))})
		"join":
			if _klien.has(id):
				var email := str(data.get("email", "")).strip_edges()
				var nama_masuk := str(data.get("name", data.get("nama", "")))
				# Bila klien tidak isi email, server bagi satu pasangan nama/email
				# rawak yang belum pernah diberi. Ini benarkan tekan Connect terus.
				if email == "":
					var pasangan := _jana_pasangan_identiti()
					_identiti_terpakai.append(pasangan)
					_simpan_identiti_server()
					email = str(pasangan.get("email", ""))
					# Email kosong bermaksud pemain minta identiti rawak penuh.
					nama_masuk = str(pasangan.get("nama", ""))
					_hantar(id, {"type": "identiti", "email": email, "nama": nama_masuk})
				elif not SkripNetwork.email_sah(email):
					_hantar(id, {"type": "ralat", "mesej": "Valid email is required"})
					_tutup_soket_klien(id, 1008, "Valid email is required")
					return
				if SkripNetwork.email_sah(email):
					# Buang klien lama yang memakai email sama (hanya satu watak per email).
					# Rekod yang sedang dalam grace dihidupkan semula dengan id asal.
					var ids_lama: Array = []
					var id_grace := -1
					for id_lain in _klien.keys():
						if int(id_lain) == id:
							continue
						if str(_klien[id_lain].get("email", "")) == email:
							if bool(_klien[id_lain].get("putus", false)):
								id_grace = int(id_lain)
							else:
								ids_lama.append(id_lain)
					for id_lain in ids_lama:
						_buang_klien(int(id_lain), "email sama")
					if id_grace > 0 and _klien.has(id_grace):
						var lama: Dictionary = _klien[id_grace]
						var baru: Dictionary = _klien[id]
						var jenis_baru := str(baru.get("jenis_sambungan", "ws"))
						var enet_baru := int(baru.get("enet_id", 0))
						lama["jenis_sambungan"] = jenis_baru
						lama["ws"] = baru.get("ws", null)
						lama["enet_id"] = enet_baru
						lama["putus"] = false
						lama.erase("putus_masa")
						lama["masa_aktiviti"] = Time.get_ticks_msec()
						lama["menunggu_pong"] = false
						lama["siap"] = false
						if jenis_baru == "enet" and enet_baru > 0:
							_enet_id_ke_klien[enet_baru] = id_grace
						_klien.erase(id)
						_snap_pending.erase(id)
						_snap_masa_akhir.erase(id)
						_snap_pending.erase(id_grace)
						_snap_masa_akhir.erase(id_grace)
						_grid_hantar.erase(id_grace)
						id = id_grace
						print("[Server] Sambung semula dalam grace id=%d" % id)
					_klien[id]["email"] = email
					_klien[id]["masa_aktiviti"] = Time.get_ticks_msec()
					# Nama dan profil MP ikut karakter akaun ini (satu email satu karakter).
					var profil_join = _karakter_untuk_email(email)
					var nama := ""
					if typeof(profil_join) == TYPE_DICTIONARY:
						_kenakan_karakter_klien(id, profil_join)
						nama = str(_klien[id]["nama"])
					else:
						# Nama dibersihkan; kosong atau terlalu panjang jadi "Player".
						nama = SkripNetwork.nama_sah(nama_masuk)
						_klien[id]["nama"] = nama
					print("[Server] Klien id=%d email=%s nama=%s" % [id, email, nama])
					# Lokasi terakhir ikut email: pemain masuk semula di tempat sama.
					if _lokasi_klien.has(email):
						var rekod: Dictionary = _lokasi_klien[email]
						_klien[id]["lokasi"] = Vector2(float(rekod.get("x", 0.0)), float(rekod.get("y", 0.0)))
						_klien[id]["state"] = "angkasa" if str(rekod.get("state", "base")) == "angkasa" else "base"
						# Pulihkan equipment yang dipakai semasa relog supaya tidak
						# masuk balik ke bag dan visual kekal sama.
						_migrasi_equip_lama_mp(email, rekod)
						_klien[id]["aurora"] = int(rekod.get("aurora", 0))
						_klien[id]["peralatan"] = _normalis_peralatan_mp(rekod.get("peralatan", {}))
						_klien[id]["tool_weapon"] = _normalis_tool_weapon_mp(rekod.get("tool_weapon", {}))
						_klien[id]["peralatan_dura"] = rekod.get("peralatan_dura", {}) if typeof(rekod.get("peralatan_dura", {})) == TYPE_DICTIONARY else {}
						_klien[id]["tool_weapon_dura"] = rekod.get("tool_weapon_dura", {}) if typeof(rekod.get("tool_weapon_dura", {})) == TYPE_DICTIONARY else {}
						_klien[id]["peralatan_uid"] = rekod.get("peralatan_uid", {}) if typeof(rekod.get("peralatan_uid", {})) == TYPE_DICTIONARY else {}
						_klien[id]["tool_weapon_uid"] = rekod.get("tool_weapon_uid", {}) if typeof(rekod.get("tool_weapon_uid", {})) == TYPE_DICTIONARY else {}
						_klien[id]["tool_weapon_upgrade"] = rekod.get("tool_weapon_upgrade", {}) if typeof(rekod.get("tool_weapon_upgrade", {})) == TYPE_DICTIONARY else {}
						_klien[id]["jantina"] = "perempuan" if str(rekod.get("jantina", "lelaki")).to_lower() == "perempuan" else "lelaki"
						var kp_rekod := int(rekod.get("kepala", 87))
						_klien[id]["kepala"] = kp_rekod if kp_rekod >= 81 and kp_rekod <= 90 else 87
						if rekod.has("gaya_rambut"):
							var gaya_rekod := int(rekod.get("gaya_rambut", 0))
							if gaya_rekod >= 1 and gaya_rekod <= 100:
								_klien[id]["gaya_rambut"] = gaya_rekod
						if rekod.has("warna_kulit"):
							_klien[id]["warna_kulit"] = clampi(int(rekod.get("warna_kulit", 0)), 0, 5)
						if rekod.has("warna_rambut"):
							_klien[id]["warna_rambut"] = clampi(int(rekod.get("warna_rambut", 0)), 0, 23)
				else:
					_hantar(id, {"type": "ralat", "mesej": "Valid email is required"})
					_tutup_soket_klien(id, 1008, "Valid email is required")
		"minta_karakter":
			if _klien.has(id):
				var email_k := str(_klien[id].get("email", "")).strip_edges()
				if not SkripNetwork.email_sah(email_k):
					_hantar(id, {"type": "karakter_ralat", "mesej": "Valid email is required"})
					return
				var profil_k = _karakter_untuk_email(email_k)
				if typeof(profil_k) != TYPE_DICTIONARY:
					_hantar(id, {"type": "karakter_kosong"})
					return
				_kenakan_karakter_klien(id, profil_k)
				_hantar(id, {"type": "karakter_dipilih", "profil": (profil_k as Dictionary).duplicate(true)})
		"cipta_karakter":
			if _klien.has(id):
				var email_c := str(_klien[id].get("email", "")).strip_edges()
				if not SkripNetwork.email_sah(email_c):
					_hantar(id, {"type": "karakter_ralat", "mesej": "Valid email is required"})
					return
				if typeof(_karakter_untuk_email(email_c)) == TYPE_DICTIONARY:
					_hantar(id, {"type": "karakter_ralat",
						"mesej": "This email already has a character",
						"kod": "email_ada_karakter"})
					return
				var mentah_c = data.get("profil", {})
				if typeof(mentah_c) != TYPE_DICTIONARY:
					_hantar(id, {"type": "karakter_ralat", "mesej": "Invalid character data"})
					return
				var nama_mentah := str((mentah_c as Dictionary).get("nama_pemain", (mentah_c as Dictionary).get("nama", ""))).strip_edges()
				if nama_mentah == "":
					_hantar(id, {"type": "karakter_ralat", "mesej": "Character name cannot be empty"})
					return
				var profil_c = _normalis_karakter(mentah_c)
				if typeof(profil_c) != TYPE_DICTIONARY:
					_hantar(id, {"type": "karakter_ralat", "mesej": "Invalid character data"})
					return
				var nama_kunci := str((profil_c as Dictionary).get("nama_pemain", "")).strip_edges().to_lower()
				if _nama_karakter_wujud(nama_kunci):
					_hantar(id, {"type": "karakter_ralat",
						"mesej": "Character name already exists. Please enter another name.",
						"kod": "nama_wujud"})
					return
				var kunci_c := _kunci_email_karakter(email_c)
				_karakter_klien[kunci_c] = (profil_c as Dictionary).duplicate(true)
				if not _simpan_karakter():
					# Jangan biar karakter yang gagal disimpan hilang bila restart.
					_karakter_klien.erase(kunci_c)
					_hantar(id, {"type": "karakter_ralat",
						"mesej": "Cannot save character on server",
						"kod": "simpan_gagal"})
					return
				_kenakan_karakter_klien(id, profil_c)
				print("[Server] Karakter dicipta id=%d email=%s nama=%s" % [id, email_c, str((profil_c as Dictionary).get("nama_pemain", ""))])
				_hantar(id, {"type": "karakter_dicipta",
					"profil": (profil_c as Dictionary).duplicate(true)})
		"ping":
			if _klien.has(id):
				_klien[id]["masa_aktiviti"] = Time.get_ticks_msec()
				_klien[id]["menunggu_pong"] = false
				_hantar(id, {"type": "pong"})
		"pong":
			if _klien.has(id):
				_klien[id]["masa_aktiviti"] = Time.get_ticks_msec()
				_klien[id]["menunggu_pong"] = false
		"pos":
			if _klien.has(id):
				var pos_baru := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
				var pos_lama: Vector2 = _klien[id].get("pos", pos_baru)
				var dalam := bool(_klien[id].get("dalam_kapal", false))
				if data.has("dalam_kapal"):
					dalam = bool(data.get("dalam_kapal", false))
					# Tolak bendera dalam_kapal(true) jika tiada kapal yang benar-benar
					# menunggang (contoh: mesej pos lewat selepas respawn).
					if dalam and has_method("_kapal_klien_sedang_memandu") \
							and not bool(call("_kapal_klien_sedang_memandu", id)):
						dalam = false
					_klien[id]["dalam_kapal"] = dalam
				# Multiplayer: pemain di luar kapal tidak boleh bertindih dengan
				# pemain lain atau kapal. Mob tidak menghalang kerana pemain boleh
				# menembusi semua mob (sama seperti SP). Tolak posisi baharu yang
				# bertindih dan kekalkan posisi lama. Teleport jauh (gate/respawn)
				# dikecualikan.
				if not dalam and pos_baru.distance_to(pos_lama) <= 200.0 \
						and _pemain_pos_bertindih(pos_baru, id) \
						and not _pemain_pos_bertindih(pos_lama, id):
					pos_baru = pos_lama
				# Berat pemain >100% had: tidak boleh bergerak (logik sama SP).
				# Teleport jauh (>200) dan gerakan kapal (dalam kapal) dikecualikan.
				if not dalam and pos_baru.distance_to(pos_lama) <= 200.0:
					var email_berat := _email_klien(id)
					if email_berat != "":
						var berat_p: float = StatusPemainRef.berat_senarai(_konteks_inventori_email(email_berat))
						if StatusPemainRef.faktor_kelajuan(berat_p, StatusPemainRef.HAD_BERAT_PEMAIN) <= 0.0:
							pos_baru = pos_lama
				# Selepas tukar lapisan tangga, abaikan pos lama klien seketika.
				if Time.get_ticks_msec() < int(_klien[id].get("lapisan_kunci_pos_hingga", 0)):
					pos_baru = pos_lama
				_klien[id]["pos"] = pos_baru
				_klien[id]["pos_dihantar"] = true
				# Bot/NPC: segerakkan ID lapisan kawasan ikut pemain semasa supaya
				# semakan gelap tidak guna rekod lapisan basi. Pemain sebenar kekal
				# ikut kuasa server (mesej lapisan_kawasan tangga).
				if _klien_ialah_bot(id) and data.has("id_lapisan_kawasan"):
					var lap_baru: int = clampi(int(data.get("id_lapisan_kawasan", 0)), 0, 4)
					if lap_baru != int(_klien[id].get("id_lapisan_kawasan", 0)):
						_klien[id]["id_lapisan_kawasan"] = lap_baru
						_kotor = true
				_reset_mayat_jika_jauh(id)
				_reset_sarang_jika_jauh(id)
				# Simpan lokasi terakhir pemain (ikut email).
				var lokasi_lama: Vector2 = _klien[id]["lokasi"]
				if pos_baru.distance_to(lokasi_lama) >= JARAK_SIMPAN_LOKASI:
					_klien[id]["lokasi"] = pos_baru
					_kotor = true
				if data.has("state"):
					var state_baru := str(data.get("state", "base"))
					var state_bersih := "angkasa" if state_baru == "angkasa" else "base"
					if state_bersih != str(_klien[id]["state"]):
						_klien[id]["state"] = state_bersih
						_kotor = true
				if data.has("rot"):
					_klien[id]["rot"] = float(data.get("rot", 0.0))
				if data.has("rot_visual"):
					_klien[id]["rot_visual"] = float(data.get("rot_visual", 0.0))
				if data.has("bergerak"):
					_klien[id]["bergerak"] = bool(data.get("bergerak", false))
				if data.has("jantina"):
					var jn: String = "perempuan" if str(data.get("jantina", "lelaki")).to_lower() == "perempuan" else "lelaki"
					if jn != str(_klien[id].get("jantina", "lelaki")):
						_kotor = true
					_klien[id]["jantina"] = jn
				if data.has("kepala"):
					var kp: int = int(data.get("kepala", 0))
					var kp_baru: int = kp if kp >= 81 and kp <= 90 else 87
					if kp_baru != int(_klien[id].get("kepala", 87)):
						_kotor = true
					_klien[id]["kepala"] = kp_baru
				if data.has("gaya_rambut"):
					var gaya_baru := int(data.get("gaya_rambut", 0))
					if gaya_baru >= 1 and gaya_baru <= 100:
						if gaya_baru != int(_klien[id].get("gaya_rambut", 0)):
							_kotor = true
						_klien[id]["gaya_rambut"] = gaya_baru
				if data.has("warna_kulit"):
					var kulit_baru := clampi(int(data.get("warna_kulit", 0)), 0, 5)
					if kulit_baru != int(_klien[id].get("warna_kulit", -1)):
						_kotor = true
					_klien[id]["warna_kulit"] = kulit_baru
				if data.has("warna_rambut"):
					var rambut_baru := clampi(int(data.get("warna_rambut", 0)), 0, 23)
					if rambut_baru != int(_klien[id].get("warna_rambut", -1)):
						_kotor = true
					_klien[id]["warna_rambut"] = rambut_baru
				# Equipment/durability ialah autoriti server. Terima kemas kini pos
				# hanya jika rev klien sama dengan rev server; mesej pos lama tidak
				# boleh menimpa durability yang sudah diturunkan atau item rosak.
				var rev_klien: int = int(data.get("equip_rev", 0))
				var rev_srv: int = int(_klien[id].get("equip_rev", 0))
				var boleh_equip: bool = rev_klien == rev_srv
				var equip_ubah: bool = false
				if data.has("aurora") and boleh_equip:
					var aurora_baru := int(data.get("aurora", 0))
					if aurora_baru != int(_klien[id].get("aurora", 0)):
						_kotor = true
						_klien[id]["aurora"] = aurora_baru
						equip_ubah = true
				if data.has("peralatan") and typeof(data.get("peralatan")) == TYPE_DICTIONARY and boleh_equip:
					var p_eq: Dictionary = _normalis_peralatan_mp(data.get("peralatan", {}))
					if p_eq != _normalis_peralatan_mp(_klien[id].get("peralatan", {})):
						_kotor = true
						_klien[id]["peralatan"] = p_eq
						equip_ubah = true
				if data.has("tool_weapon") and typeof(data.get("tool_weapon")) == TYPE_DICTIONARY and boleh_equip:
					var p_tw: Dictionary = _normalis_tool_weapon_mp(data.get("tool_weapon", {}))
					if p_tw != _normalis_tool_weapon_mp(_klien[id].get("tool_weapon", {})):
						_kotor = true
						_klien[id]["tool_weapon"] = p_tw
						equip_ubah = true
				if equip_ubah:
					_klien[id]["equip_rev"] = rev_srv + 1
					_hantar_equip_dura(id)
				elif not boleh_equip and (data.has("tool_weapon") or data.has("peralatan") or data.has("aurora")):
					# Klien masih guna state lama: hantar snapshot server untuk pulihkan UI.
					_hantar_equip_dura(id)
				if data.has("tool_weapon") or data.has("senjata_aktif"):
					# Pistol automatik aktif bila Gun berada dalam Left Hand atau
					# Right Hand; tiada toggle on/off. Server terbitkan state sendiri.
					var tw_semasa = _klien[id].get("tool_weapon", {})
					var pistol_di_tangan: bool = typeof(tw_semasa) == TYPE_DICTIONARY \
						and (str((tw_semasa as Dictionary).get("left_hand", "")) == "item_0043" \
							or str((tw_semasa as Dictionary).get("right_hand", "")) == "item_0043")
					var sa_lama := str(_klien[id].get("senjata_aktif", ""))
					var sa_baru: String = "item_0043" if pistol_di_tangan else ""
					_set_senjata_aktif_klien(id, sa_lama, sa_baru)
					_klien[id]["senjata_aktif"] = sa_baru
				if data.has("lombong") and typeof(data["lombong"]) == TYPE_DICTIONARY:
					var l: Dictionary = data["lombong"]
					_klien[id]["lombong"] = {
						"hidup": bool(l.get("hidup", false)),
						"menyentuh": bool(l.get("menyentuh", false)),
						"warna": str(l.get("warna", "")),
						"warna_alur": str(l.get("warna_alur", "")),
						"meteorit": int(l.get("meteorit", 0)),
						"x": float(l.get("x", 0.0)),
						"y": float(l.get("y", 0.0)),
						"alat": bool(l.get("alat", true)),
					}
		"nama":
			if _klien.has(id):
				_klien[id]["nama"] = SkripNetwork.nama_sah(str(data.get("nama", "")))
		"kesan":
			if str(data.get("kesan", "")) == "gate":
				_hantar_kesan_gate(id, data)
		"lombong":
			_lombong_meteorit(id, int(data.get("id", 0)))
		"musuh":
			_lombong_musuh(id, int(data.get("id", 0)), float(data.get("damage", 1.0)))
		"mayat_harvest":
			_lombong_mayat(id, int(data.get("id", 0)))
		"skill_minta":
			_hantar_skill(id)
		"sarang_harvest":
			_lombong_sarang(id, int(data.get("id", 0)))
		"konsol_harvest":
			_lombong_konsol(id, int(data.get("id", 0)))
		"ship_shot":
			_ship_shot(id, data)
		"serangan_ready":
			_serangan_ready(id)
		"drone_toggle":
			_drone_toggle(id, int(data.get("index", -1)))
		"drone_shot":
			_drone_shot(id, data)
		"gun_shot":
			_gun_shot(id, data)
		"inventori_buang":
			_inventori_buang(id, data)
		"equip_aksi":
			_equip_aksi(id, data)
		"dur_guna":
			_dur_guna(id, data)
		"dur_sync":
			_dur_sync(id, data)
		"dur_patah":
			_dur_patah(id, data)
		"repair_item":
			_dur_repair_scrap(id, data, "repair")
		"scrap_item":
			_dur_repair_scrap(id, data, "scrap")
		"inventori_pindah":
			_inventori_pindah(id, data)
		"inventori_belah":
			_inventori_belah(id, data)
		"inventori_gabung":
			_inventori_gabung(id, data)
		"item_guna":
			_item_guna(id, data)
		"beg_guna":
			_beg_guna(id, data)
		"beg_ambil":
			_beg_ambil(id, data)
		"beg_simpan":
			_beg_simpan(id, data)
		"beg_belah":
			_beg_belah(id, data)
		"beg_tutup":
			_beg_tutup(id, data)
		"kapal_bina":
			_kapal_bina(id, data)
		"kapal_naik":
			_kapal_naik(id, data)
		"kapal_keluar":
			_kapal_keluar(id, data)
		"kapal_input":
			_kapal_input(id, data)
		"kapal_pos":
			_kapal_pos(id, data)
		"kapal_alat":
			_kapal_alat(id, data)
		"kapal_railgun":
			_kapal_railgun(id, data)
		"kapal_pindah":
			_kapal_pindah(id, data)
		"kapal_belah":
			_kapal_belah(id, data)
		"kapal_guna":
			_kapal_guna(id, data)
		"kapal_nama":
			_kapal_nama(id, data)
		"kapal_upgrade":
			_kapal_upgrade(id, data)
		"kapal_baiki":
			_kapal_baiki(id, data)
		"kapal_scrap":
			_kapal_scrap(id, data)
		"inventori_minta":
			_hantar_inventori(id)
		"smelter_aksi":
			_smelter_aksi(id, data)
		"smelter_minta":
			_hantar_smelter_kepada(id)
		"vital_gerak":
			_vital_aksi(id, data)
		"vital_respawn":
			_vital_respawn(id, data)
		"build_tap":
			_build_tap(id, data)
		"build_cancel_padam":
			_build_cancel_padam(id)
		"build_cancel_rancang":
			_build_cancel_rancang(id)
		"build_cancel_baiki":
			_build_cancel_baiki(id)
		"bina_mula":
			_bina_mula(id, data)
		"perabot_putar":
			_perabot_putar(id, data)
		"oxygen_diffuser_plan":
			_oxygen_diffuser_plan(id, data)
		"oxygen_diffuser_plan_hapus":
			_oxygen_diffuser_plan_hapus(id, data)
		"oxygen_diffuser_bina":
			_oxygen_diffuser_bina(id, data)
		"oxygen_diffuser_demolish":
			_oxygen_diffuser_demolish(id, data)
		"bee_hive_plan":
			_bee_hive_plan(id, data)
		"bee_hive_plan_hapus":
			_bee_hive_plan_hapus(id, data)
		"bee_hive_bina":
			_bee_hive_bina(id, data)
		"bee_hive_demolish":
			_bee_hive_demolish(id, data)
		"bee_hive_tugas":
			_bee_hive_tugas(id, data)
		"inverter_demolish":
			_inverter_demolish(id, data)
		"inverter_bina":
			_inverter_bina(id, data)
		"inverter_plan":
			_inverter_plan(id, data)
		"solar_bina":
			_solar_bina(id, data)
		"solar_plan":
			_solar_plan(id, data)
		"smelter_plan":
			_smelter_plan(id, data)
		"solar_plan_hapus":
			_solar_plan_hapus(id, data)
		"smelter_plan_hapus":
			_smelter_plan_hapus(id, data)
		"smelter_bina":
			_smelter_bina(id, data)
		"charging_station_plan":
			_charging_station_plan(id, data)
		"charging_station_plan_hapus":
			_charging_station_plan_hapus(id, data)
		"charging_station_bina":
			_charging_station_bina(id, data)
		"fabricator_plan":
			_fabricator_plan(id, data)
		"fabricator_plan_hapus":
			_fabricator_plan_hapus(id, data)
		"fabricator_bina":
			_fabricator_bina(id, data)
		"fabricator_repair":
			_fabricator_repair(id, data)
		"fabricator_demolish":
			_fabricator_demolish(id, data)
		"fabricator_aksi":
			_fabricator_aksi(id, data)
		"kitchen_plan":
			_kitchen_plan(id, data)
		"kitchen_plan_hapus":
			_kitchen_plan_hapus(id, data)
		"kitchen_bina":
			_kitchen_bina(id, data)
		"kitchen_repair":
			_kitchen_repair(id, data)
		"kitchen_demolish":
			_kitchen_demolish(id, data)
		"kitchen_aksi":
			_kitchen_aksi(id, data)
		"upgrade_station_plan":
			_upgrade_station_plan(id, data)
		"upgrade_station_plan_hapus":
			_upgrade_station_plan_hapus(id, data)
		"upgrade_station_bina":
			_upgrade_station_bina(id, data)
		"upgrade_station_repair":
			_upgrade_station_repair(id, data)
		"upgrade_station_demolish":
			_upgrade_station_demolish(id, data)
		"upgrade_station_aksi":
			_upgrade_station_aksi(id, data)
		"storage_plan":
			_storage_plan(id, data)
		"storage_plan_hapus":
			_storage_plan_hapus(id, data)
		"storage_bina":
			_storage_bina(id, data)
		"storage_repair":
			_storage_repair(id, data)
		"storage_demolish":
			_storage_demolish(id, data)
		"storage_aksi":
			_storage_aksi(id, data)
		"inventori_drop":
			_inventori_drop(id, data)
		"turret_plan":
			_turret_plan(id, data)
		"turret_plan_hapus":
			_turret_plan_hapus(id, data)
		"turret_bina":
			_turret_bina(id, data)
		"turret_repair":
			_turret_repair(id, data)
		"turret_demolish":
			_turret_demolish(id, data)
		"research_plan":
			_research_plan(id, data)
		"research_plan_hapus":
			_research_plan_hapus(id, data)
		"research_bina":
			_research_bina(id, data)
		"research_repair":
			_research_repair(id, data)
		"research_demolish":
			_research_demolish(id, data)
		"research_aksi":
			_research_aksi(id, data)
		"research_buka":
			_research_buka(id, data)
		"research_mula":
			_research_mula_bayar(id, data, "mula")
		"research_bayar":
			_research_mula_bayar(id, data, "bayar")
		"research_minta":
			_hantar_research_state_kepada(id)
		"research_storage_mula":
			_research_storage_mula(id, data)
		"research_storage_aksi":
			_research_storage_aksi(id, data)
		"research_storage_minta":
			_research_storage_minta(id)
		"factory_plan":
			_factory_plan(id, data)
		"factory_plan_hapus":
			_factory_plan_hapus(id, data)
		"factory_bina":
			_factory_bina(id, data)
		"factory_repair":
			_factory_repair(id, data)
		"factory_demolish":
			_factory_demolish(id, data)
		"factory_craft":
			_factory_craft(id, data)
		"factory_hologram_batal":
			_factory_hologram_batal(id, data)
		"factory_hologram_bina":
			_factory_hologram_bina(id, data)
		"charging_station_repair":
			_charging_station_repair(id, data)
		"charging_station_demolish":
			_charging_station_demolish(id, data)
		"smelter_demolish":
			_smelter_demolish(id, data)
		"smelter_repair":
			_smelter_repair(id, data)
		"solar_demolish":
			_solar_demolish(id, data)
		"solar_repair":
			_solar_repair(id, data)
		"inverter_plan_hapus":
			_inverter_plan_hapus(id, data)
		"inverter_repair":
			_inverter_repair(id, data)
		"minta_snapshot_binaan":
			_hantar_snapshot_binaan(id)
		"minta_grid_awal":
			if _klien.has(id) and bool(_klien[id].get("siap", false)) and not bool(_klien[id].get("putus", false)):
				_mula_hantar_grid_awal(id)
		"radar_simpan":
			if _klien.has(id):
				var email_radar := _email_klien(id)
				if email_radar != "":
					_radar_klien[_kunci_radar(email_radar)] = _normalis_radar(data.get("sel", []))
					_radar_kotor = true

## Buang klien: simpan lokasi/vital, tutup soket, keluarkan dari senarai,
## siar world baharu supaya tidak kekal dalam snapshot.
func _buang_klien(id: int, sebab: String = "", tutup_soket: bool = true) -> void:
	if not _klien.has(id):
		return
	if sebab != "":
		print("[Server] Buang klien id=%d (%s)" % [id, sebab])
	_simpan_lokasi_klien(id)
	_simpan_vital_klien(id)
	if _karakter_kotor:
		_simpan_karakter()
	_kapal_klien_keluar(id)
	var klien: Dictionary = _klien[id]
	var sedang_putus := bool(klien.get("putus", false))
	if str(klien.get("jenis_sambungan", "ws")) == "enet":
		var peer_id := int(klien.get("enet_id", 0))
		_enet_id_ke_klien.erase(peer_id)
		if tutup_soket and not sedang_putus and peer_id > 0:
			_hantar(id, {"type": "sesi_ditendang", "mesej": sebab})
			_klien_tutup.append({"jenis_sambungan": "enet", "enet_id": peer_id,
				"masa": Time.get_ticks_msec(), "tutup_pada": Time.get_ticks_msec() + 100,
				"ditutup": false, "sebab": sebab if sebab != "" else "Disconnect"})
	else:
		var ws = klien.get("ws", null)
		if ws != null and not sedang_putus:
			if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
				if tutup_soket:
					ws.send_text(JSON.stringify({"type": "sesi_ditendang", "mesej": sebab}))
					_klien_tutup.append({"jenis_sambungan": "ws", "ws": ws, "masa": Time.get_ticks_msec(), "tutup_pada": Time.get_ticks_msec() + 100, "ditutup": false, "sebab": sebab if sebab != "" else "Disconnect"})
			elif ws.get_ready_state() != WebSocketPeer.STATE_CLOSED and tutup_soket:
				ws.close(4001, sebab if sebab != "" else "Disconnect")
				_klien_tutup.append({"jenis_sambungan": "ws", "ws": ws, "masa": Time.get_ticks_msec(), "tutup_pada": Time.get_ticks_msec(), "ditutup": true, "sebab": sebab})
	_klien.erase(id)
	_snap_pending.erase(id)
	_snap_masa_akhir.erase(id)
	_radar_hantar.erase(id)
	_grid_hantar.erase(id)
	_hantar_world()
	if _kotor:
		_simpan_lokasi()
	if _vital_kotor:
		_simpan_vital()
	if _radar_kotor:
		_simpan_radar()
	_simpan_smelter_pemain()
	_simpan_fabricator_pemain()
	_simpan_kitchen_pemain()

# ==========================================================
# KITCHEN DIKONGSI (server-authoritative)
# ==========================================================
# Part 13: Drop / Drop All daripada inventori pemain, kapal atau storage.
# Server authoritatif: sahkan stok & jarak, tolak stok, gabung beg berdekatan.
func _inventori_drop(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "" or not _klien.has(id):
		return
	var sumber := str(data.get("sumber", "pemain"))
	var id_item := str(data.get("id", ""))
	var jumlah_raw := int(data.get("jumlah", 1))
	if id_item == "" or id_item == "<null>" or jumlah_raw == 0 or jumlah_raw < -1:
		return
	var semua := jumlah_raw == -1
	var dura_req := int(data.get("durability", -1))
	var uid_req := str(data.get("uid", ""))
	var pos_pemain: Vector2 = _klien[id].get("pos", Vector2.ZERO)
	var pos_beg: Vector2 = pos_pemain
	var salinan: Dictionary = {}
	var ambil := 0
	var masa_pindah: Array = []
	if sumber == "kapal":
		var kid := int(data.get("kapal", data.get("kapal_id", 0)))
		if not _kapal.has(kid):
			return
		var k: Dictionary = _kapal[kid]
		var pos_kapal := Vector2(float(k.get("x", 0.0)), float(k.get("y", 0.0)))
		if int(k.get("penunggang", 0)) != id:
			# Kapal rosak: pemain dekat boleh drop sisa. Kapal sihat: panel
			# Ship Inventory boleh dibuka dari luar bila pemain berdekatan.
			var rosak := bool(k.get("rosak", false))
			var dalam_kapal := bool(_klien[id].get("dalam_kapal", false))
			var had := JARAK_BEG if rosak else JARAK_DEKAT_KAPAL
			if dalam_kapal or pos_pemain.distance_to(pos_kapal) > had:
				_hantar_kapal_kepada(id)
				return
		var simpanan_k: Array = k["simpanan"]
		DurabilityRef.pastikan_uid_senarai(simpanan_k)
		var indeks_k: int = -1
		if uid_req != "":
			indeks_k = DurabilityRef.cari_indeks_uid(simpanan_k, uid_req)
			if indeks_k >= 0 and str((simpanan_k as Array)[indeks_k].get("id", "")) != id_item:
				indeks_k = -1
		else:
			for i in simpanan_k.size():
				var e_k = simpanan_k[i]
				if typeof(e_k) != TYPE_DICTIONARY or str(e_k.get("id", "")) != id_item:
					continue
				if DurabilityRef.ada(id_item) and dura_req >= 0 and DurabilityRef.nilai(e_k) != dura_req:
					continue
				indeks_k = i
				break
		if indeks_k < 0:
			_hantar_kapal_kepada(id)
			return
		var entri: Dictionary = simpanan_k[indeks_k]
		var ada_k := int(entri.get("kuantiti", 0))
		ambil = ada_k if semua else mini(jumlah_raw, ada_k)
		if ambil <= 0:
			_hantar_kapal_kepada(id)
			return
		masa_pindah = StatusPemainRef.salin_tamat(entri, ambil)
		salinan = DurabilityRef.salin_dura(entri, {
			"id": id_item, "nama": str(entri.get("nama", "Item")),
			"ikon_path": _laluan_ikon_item(entri),
			"scene_path": str(entri.get("scene_path", "")),
		})
		if ambil >= ada_k:
			simpanan_k.remove_at(indeks_k)
		else:
			entri["kuantiti"] = ada_k - ambil
			StatusPemainRef.potong_tamat(entri, ambil)
		k["simpanan"] = simpanan_k
		_kapal_kotor = true
		# Drop manual dari inventori kapal: beg di tepi luar badan kapal,
		# guna helper selamat yang sama seperti kapal rosak/scrap.
		pos_beg = _pos_drop_beg_kapal(kid, pos_kapal)
		_simpan_kapal()
		_hantar_kapal()
	elif sumber == "beg":
		# Drop manual dari BAG INVENTORY: semak jarak sama seperti beg_ambil.
		var bkey := str(int(data.get("beg", data.get("beg_id", 0))))
		if not _beg.has(bkey):
			_hantar_beg_kepada(id)
			return
		var beg_s: Dictionary = _beg[bkey]
		var pos_beg_s := Vector2(float(beg_s.get("x", 0.0)), float(beg_s.get("y", 0.0)))
		if bool(_klien[id].get("dalam_kapal", false)) or pos_pemain.distance_to(pos_beg_s) > JARAK_BEG:
			_hantar_beg_kepada(id)
			return
		var simpanan_b: Array = beg_s.get("simpanan", [])
		DurabilityRef.pastikan_uid_senarai(simpanan_b)
		var indeks_b := -1
		if uid_req != "":
			indeks_b = DurabilityRef.cari_indeks_uid(simpanan_b, uid_req)
			if indeks_b >= 0 and str((simpanan_b as Array)[indeks_b].get("id", "")) != id_item:
				indeks_b = -1
		else:
			for i in simpanan_b.size():
				if typeof(simpanan_b[i]) != TYPE_DICTIONARY or str(simpanan_b[i].get("id", "")) != id_item:
					continue
				if DurabilityRef.ada(id_item) and dura_req >= 0 and DurabilityRef.nilai(simpanan_b[i]) != dura_req:
					continue
				indeks_b = i
				break
		if indeks_b < 0:
			_hantar_beg_kepada(id)
			return
		var entri_b: Dictionary = simpanan_b[indeks_b]
		var ada_b := int(entri_b.get("kuantiti", 0))
		ambil = ada_b if semua else mini(jumlah_raw, ada_b)
		if ambil <= 0:
			_hantar_beg_kepada(id)
			return
		masa_pindah = StatusPemainRef.salin_tamat(entri_b, ambil)
		salinan = DurabilityRef.salin_dura(entri_b, {
			"id": id_item, "nama": str(entri_b.get("nama", "Item")),
			"ikon_path": _laluan_ikon_item(entri_b),
			"scene_path": str(entri_b.get("scene_path", "")),
		})
		if ambil >= ada_b:
			simpanan_b.remove_at(indeks_b)
		else:
			entri_b["kuantiti"] = ada_b - ambil
			StatusPemainRef.potong_tamat(entri_b, ambil)
		beg_s["simpanan"] = simpanan_b
		_beg[bkey] = beg_s
		_beg_kotor = true
		_simpan_beg()
		_hantar_beg()
		pos_beg = _pos_drop_beg_selamat(pos_beg_s, 6.0, [], pos_pemain)
	elif sumber == "storan":
		var pos_st := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		if pos_pemain.distance_to(pos_st) > 200.0:
			return
		var state := _storage_cari(pos_st)
		if state.is_empty():
			return
		var simpanan: Array = _storage_bersih_simpanan(state.get("simpanan", []))
		var indeks := -1
		if uid_req != "":
			indeks = DurabilityRef.cari_indeks_uid(simpanan, uid_req)
			if indeks >= 0 and str((simpanan as Array)[indeks].get("id", "")) != id_item:
				indeks = -1
		else:
			for i in simpanan.size():
				if typeof(simpanan[i]) != TYPE_DICTIONARY or str(simpanan[i].get("id", "")) != id_item:
					continue
				if DurabilityRef.ada(id_item) and dura_req >= 0 and DurabilityRef.nilai(simpanan[i]) != dura_req:
					continue
				indeks = i
				break
		if indeks < 0:
			_hantar_storage_state(pos_st)
			return
		var entri2: Dictionary = simpanan[indeks]
		var ada_s := int(entri2.get("kuantiti", 0))
		ambil = ada_s if semua else mini(jumlah_raw, ada_s)
		if ambil <= 0:
			_hantar_storage_state(pos_st)
			return
		masa_pindah = StatusPemainRef.salin_tamat(entri2, ambil)
		salinan = DurabilityRef.salin_dura(entri2, {
			"id": id_item, "nama": str(entri2.get("nama", "Item")),
			"ikon_path": _laluan_ikon_item(entri2),
			"scene_path": str(entri2.get("scene_path", "")),
		})
		if ambil >= ada_s:
			simpanan.remove_at(indeks)
		else:
			entri2["kuantiti"] = ada_s - ambil
			StatusPemainRef.potong_tamat(entri2, ambil)
		state["simpanan"] = simpanan
		_simpan_storage()
		_hantar_storage_state(pos_st)
		# Drop dari inventory Storage: tempat kosong terdekat di tepi storage.
		var pos_st_rasmi := Vector2(float(state.get("x", pos_st.x)), float(state.get("y", pos_st.y)))
		pos_beg = _pos_drop_beg_selamat(pos_st_rasmi, 16.0, [], pos_pemain)
	elif sumber == "pemain":
		var senarai: Array = _konteks_inventori_email(email)
		DurabilityRef.pastikan_uid_senarai(senarai)
		var indeks2 := -1
		if uid_req != "":
			indeks2 = DurabilityRef.cari_indeks_uid(senarai, uid_req)
			if indeks2 >= 0 and str((senarai as Array)[indeks2].get("id", "")) != id_item:
				indeks2 = -1
		else:
			for i in senarai.size():
				if typeof(senarai[i]) != TYPE_DICTIONARY or str(senarai[i].get("id", "")) != id_item:
					continue
				if DurabilityRef.ada(id_item) and dura_req >= 0 and DurabilityRef.nilai(senarai[i]) != dura_req:
					continue
				indeks2 = i
				break
		if indeks2 < 0:
			_hantar_inventori(id)
			return
		var sumber_p: Dictionary = senarai[indeks2]
		var ada_p := int(sumber_p.get("kuantiti", 0))
		ambil = ada_p if semua else mini(jumlah_raw, ada_p)
		if ambil <= 0:
			_hantar_inventori(id)
			return
		masa_pindah = StatusPemainRef.salin_tamat(sumber_p, ambil)
		salinan = DurabilityRef.salin_dura(sumber_p, {
			"id": id_item, "nama": str(sumber_p.get("nama", "Item")),
			"ikon_path": _laluan_ikon_item(sumber_p),
			"scene_path": str(sumber_p.get("scene_path", "")),
		})
		if ambil >= ada_p:
			senarai.remove_at(indeks2)
		else:
			sumber_p["kuantiti"] = ada_p - ambil
			StatusPemainRef.potong_tamat(sumber_p, ambil)
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		_hantar_inventori(id)
		# Drop dari Player Inventory: tempat kosong terdekat di tepi pemain.
		pos_beg = _pos_drop_beg_selamat(pos_pemain, 6.0, [], pos_pemain)
	else:
		return
	salinan["kuantiti"] = ambil
	if not masa_pindah.is_empty():
		salinan["masa_tamat"] = masa_pindah
	if sumber == "beg":
		_beg_spawn(pos_beg, [salinan])
	else:
		# Drop inventori pemain ikut lapisan kawasan pemain (0 atas bumbung/1 dalam).
		_beg_spawn_gabung(pos_beg, [salinan], 64.0,
			int(_klien[id].get("id_lapisan_kawasan", 0)) if _klien.has(id) else 0)

func _exit_tree() -> void:
	if not _data_server_dimuat:
		return
	for id in _klien.keys():
		_simpan_lokasi_klien(id)
		_simpan_vital_klien(id)
	_simpan_lokasi()
	_simpan_karakter()
	_simpan_vital()
	_simpan_inventori()
	_simpan_smelter()
	_simpan_smelter_pemain()
	_simpan_smelter_plan()
	_simpan_grid()
	_simpan_inverter()
	_simpan_plan()
	_simpan_diffuser()
	_simpan_diffuser_plan()
	_simpan_solar()
	_simpan_solar_plan()
	_simpan_charging_station()
	_simpan_charging_station_plan()
	_simpan_fabricator_pemain()
	_simpan_fabricator_plan()
	_simpan_upgrade_station_plan()
	_simpan_upgrade_station_pemain()
	_simpan_kitchen_pemain()
	_simpan_kitchen_plan()
	_simpan_storage()
	_simpan_storage_plan()
	_simpan_turret()
	_simpan_turret_plan()
	_simpan_research()
	_simpan_research_plan()
	_simpan_bee_hive()
	_simpan_bee_hive_plan()
	_simpan_factory()
	_simpan_factory_plan()
	_simpan_kapal()
	_simpan_beg()
	_simpan_identiti_server()
	_simpan_biome()
	_simpan_habitat()
	for id in _klien.keys():
		var klien: Dictionary = _klien[id]
		if str(klien.get("jenis_sambungan", "ws")) != "enet":
			var ws = klien.get("ws", null)
			if ws != null:
				ws.close()
	_klien.clear()
	_enet_id_ke_klien.clear()
	_snap_pending.clear()
	_snap_masa_akhir.clear()
	for entri in _klien_tutup:
		if typeof(entri) == TYPE_DICTIONARY and str(entri.get("jenis_sambungan", "ws")) != "enet":
			var wt = entri.get("ws", null)
			if wt != null and wt.get_ready_state() != WebSocketPeer.STATE_CLOSED:
				wt.close()
	_klien_tutup.clear()
	if _enet != null:
		_enet.close()
		_enet = null
	_tcp.stop()

