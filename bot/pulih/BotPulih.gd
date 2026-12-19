extends RefCounted

## Modul pemulihan state selepas respawn.
## Kesan: pemain dalam kotak base tetapi state masih AngkasaState.
## Pulih: keluar gate ke angkasa, lalu masuk gate semula ke base (input sebenar).

var bot: Node
var _masa_keluar_kapal := 0

func _init(b: Node) -> void:
	bot = b

func perlu_pulih() -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	# Jika bot sedang dalam kapal, perlu pulih (keluar kapal dulu).
	if bot_dalam_kapal():
		return true
	# Jika mati/menu respawn ada, urus dulu supaya pulih penuh.
	if _perlu_respawn():
		return true
	# Pulih collision layer pemain jika hilang (contoh selepas mati/respawn)
	# tetapi HP masih ada. Tanpa layer 1, Area2D gate tidak kesan pemain.
	_pulih_collision_pemain()
	var nama: String = bot._nama_state()
	var dalam_base := _dalam_kotak_base(bot._pemain.global_position)
	# Jika state angkasa dan dekat gate, anggap bukan dalam base (zon peralihan).
	if dalam_base and nama == "AngkasaState":
		var gate := _cari_gate()
		if gate != null:
			var jarak_gate: float = bot._pemain.global_position.distance_to(gate.global_position)
			if jarak_gate < 100.0:
				dalam_base = false
	# Kes salah: posisi dalam base tetapi state bukan BaseState/AstroBaseState.
	# Jika tenaga kosong, jangan paksa pulih gate (tak boleh jalan). Serah ke energi.
	if dalam_base and nama != "BaseState" and nama != "AstroBaseState":
		if bot.tenaga() > 0.0:
			return true
		return false
	# Kes bot terlalu jauh dari gate di angkasa: perlu pemulihan navigasi.
	# Jika tenaga kosong, biar state energi yang urus tunggu pulih dulu.
	var gate := _cari_gate()
	if gate != null and not bot._di_base() and bot.tenaga() > 0.0:
		var jarak_gate: float = bot._pemain.global_position.distance_to(gate.global_position)
		if jarak_gate > 600.0:
			return true
	return false

func _perlu_respawn() -> bool:
	if _cari_butang_respawn() != null:
		return true
	var hc := _health()
	if hc != null and bool(hc.get("is_dead")):
		return true
	return false

func _health() -> Node:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return null
	return bot._pemain.get_node_or_null("HealthComponent")

func _cari_butang_respawn() -> Button:
	var root := bot.get_tree().root
	if root == null:
		return null
	var tindanan: Array = [root]
	while not tindanan.is_empty():
		var nod = tindanan.pop_back()
		if nod is Button and is_instance_valid(nod):
			var b := nod as Button
			var teks := b.text.strip_edges().to_upper()
			if teks == "RESPAWN" and b.is_visible_in_tree():
				return b
		for anak in nod.get_children():
			tindanan.append(anak)
	return null

func urus_respawn() -> bool:
	if not _perlu_respawn():
		return false
	bot._log("Pulih: kesan mati/menu respawn. Tunggu butang RESPAWN.")
	var akhir := Time.get_ticks_msec() + 15000
	var butang: Button = null
	while Time.get_ticks_msec() < akhir:
		butang = _cari_butang_respawn()
		if butang != null and not butang.disabled:
			break
		await bot.get_tree().process_frame
	if butang == null:
		bot._log("Pulih: butang RESPAWN tidak dijumpai.")
		return false
	if butang.disabled:
		bot._log("Pulih: butang RESPAWN masih disabled; tunggu.")
		var akhir2 := Time.get_ticks_msec() + 8000
		while Time.get_ticks_msec() < akhir2 and is_instance_valid(butang) and butang.disabled:
			await bot.get_tree().process_frame
	if not is_instance_valid(butang) or butang.disabled:
		bot._log("Pulih: butang RESPAWN tidak boleh ditekan.")
		return false
	var pusat := butang.global_position + butang.size * 0.5
	bot._log("Pulih: klik butang RESPAWN di skrin (%.0f, %.0f)." % [pusat.x, pusat.y])
	await bot.bot_input_pulih.klik_skrin(pusat)
	await _tunggu(0.2)
	# Jika klik pertama tidak kena (UI timing), cuba sekali lagi.
	if is_instance_valid(butang) and butang.is_visible_in_tree() and not butang.disabled:
		pusat = butang.global_position + butang.size * 0.5
		bot._log("Pulih: klik butang RESPAWN sekali lagi.")
		await bot.bot_input_pulih.klik_skrin(pusat)
	# Tunggu respawn selesai: health tidak mati, physics aktif.
	var akhir3 := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < akhir3:
		await bot.get_tree().process_frame
		var hc := _health()
		var mati := hc != null and bool(hc.get("is_dead"))
		var aktif: bool = bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.is_physics_processing()
		if not mati and aktif and _cari_butang_respawn() == null:
			break
	await _tunggu(0.3)
	_pulih_collision_pemain()
	var hc2 := _health()
	var ok := hc2 == null or not bool(hc2.get("is_dead"))
	bot._log("Pulih: respawn selesai ok=%s mati=%s state=%s." % [str(ok), str(hc2 != null and bool(hc2.get("is_dead"))), bot._nama_state()])
	return ok

func _pulih_collision_pemain() -> void:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return
	if not (bot._pemain is CollisionObject2D):
		return
	var p := bot._pemain as CollisionObject2D
	# Pulih layer pemain jika hilang (contoh selepas mati/respawn), walaupun
	# HealthComponent masih bertanda mati. Tanpa layer 1, Area2D gate tak kesan.
	if p.collision_layer == 0:
		p.collision_layer = 1
		p.collision_mask = 154
		bot._log("Pulih: collision layer pemain dipulihkan (layer=1 mask=154).")
	# Jika badan sudah bertindih dengan area gate, tandakan in_range supaya
	# klik gate boleh dicetus (signal body_entered kadang tak ulang).
	var gate := _cari_gate()
	if gate != null:
		var area = gate.get_node_or_null("Area2D")
		if area != null and area.get_overlapping_bodies().has(bot._pemain):
			gate.set("player_in_range", true)

func _dalam_kotak_base(c: Vector2) -> bool:
	# Tentukan "dalam base" dengan raycast fizikal, bukan sempadan y.
	# 8 arah (N, NE, E, SE, S, SW, W, NW), jarak 300 px.
	# Jika SEMUA arah kena dinding/halangan base (layer 2), posisi dalam base.
	# Jika ada arah yang tidak kena dinding, posisi di luar base (ruang angkasa terbuka).
	var ruang := _ruang_fizik()
	if ruang == null:
		# Fallback selamat: jangan anggap dalam base jika ruang tiada.
		return false
	var gate := _cari_gate()
	var exclude: Array = []
	if bot._pemain is CollisionObject2D:
		exclude.append((bot._pemain as CollisionObject2D).get_rid())
	# Abaikan gate supaya laluan gate tidak mengelirukan semakan dinding.
	if gate is CollisionObject2D:
		exclude.append((gate as CollisionObject2D).get_rid())
	var arah8: Array = [
		Vector2.UP,
		Vector2(1, -1).normalized(),
		Vector2.RIGHT,
		Vector2(1, 1).normalized(),
		Vector2.DOWN,
		Vector2(-1, 1).normalized(),
		Vector2.LEFT,
		Vector2(-1, -1).normalized(),
	]
	var jarak := 300.0
	for arah in arah8:
		var q := PhysicsRayQueryParameters2D.create(c, c + (arah as Vector2) * jarak, 2)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		q.exclude = exclude
		var hit: Dictionary = ruang.intersect_ray(q)
		if hit.is_empty():
			return false
	return true

func _ruang_fizik() -> PhysicsDirectSpaceState2D:
	if bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.is_inside_tree():
		var w: World2D = bot._pemain.get_world_2d()
		if w != null:
			return w.direct_space_state
	if bot._level != null and is_instance_valid(bot._level) and bot._level.is_inside_tree():
		var w2: World2D = bot._level.get_world_2d()
		if w2 != null:
			return w2.direct_space_state
	return null

func _cari_gate() -> Node2D:
	if bot._gate != null and is_instance_valid(bot._gate):
		return bot._gate
	# cari dalam group Pintu
	for g in bot.get_tree().get_nodes_in_group("Pintu"):
		if g is Node2D and is_instance_valid(g):
			bot._gate = g
			return g
	if bot._level != null:
		var n = bot._level.get_node_or_null("Y_Sort_Container/Doorway")
		if n is Node2D and is_instance_valid(n):
			bot._gate = n
			return n
	return null

func _tunggu(saat: float) -> void:
	await bot.get_tree().create_timer(saat).timeout

func _klik_gate() -> bool:
	var gate := _cari_gate()
	if gate == null or bot._pemain == null:
		return false
	var pusat_klik: Vector2 = gate.global_position + Vector2(0.0, -8.0)
	var pos_sebelum: Vector2 = bot._pemain.global_position
	var akhir: int = Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < akhir:
		await bot.bot_input_pulih.klik_dunia(pusat_klik)
		await _tunggu(0.15)
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if bot._pemain.global_position.distance_to(pos_sebelum) > 40.0:
			return true
		await bot.get_tree().physics_frame
	return bot._pemain != null and bot._pemain.global_position.distance_to(pos_sebelum) > 40.0

func _jalan_ke_titik(sasaran: Vector2, julat: float, maks_saat: float, label: String) -> bool:
	return await bot.bot_nav_pulih.jalan_grid(sasaran, julat, maks_saat, label, true)

func _pastikan_di_julat_gate(sasaran: Vector2, label: String) -> bool:
	var gate := _cari_gate()
	if gate == null or bot._pemain == null:
		return false
	var akhir: int = Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < akhir:
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if bool(gate.get("player_in_range")):
			return true
		await _jalan_ke_titik(sasaran, 4.0, 10.0, label)
		bot.bot_input_pulih.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		await bot.get_tree().physics_frame
		if bool(gate.get("player_in_range")):
			return true
		# Cuba hampiri gate secara terus jika masih belum dalam julat.
		var arah: Vector2 = gate.global_position - bot._pemain.global_position
		if arah.length() > 2.0:
			await bot.bot_nav_pulih.gerak_arah(arah.normalized(), 0.25)
		bot.bot_input_pulih.lepas_semua_wasd()
		await bot.get_tree().physics_frame
	return gate != null and is_instance_valid(gate) and bool(gate.get("player_in_range"))

func pulih_state_base() -> bool:
	if not perlu_pulih():
		return false
	# Urus kes bot dalam kapal dahulu sebelum logik gate base.
	if bot_dalam_kapal():
		return await keluar_kapal()
	# Jika tenaga kosong, jangan cuba gate; serah ke state energi.
	if bot.tenaga() <= 0.0:
		bot._log("Pulih: tenaga kosong; serah kepada state energi.")
		return false
	var gate := _cari_gate()
	if gate == null or bot._pemain == null:
		bot._log("Pulih: gate/pemain tiada; batal.")
		return false
	var pos: Vector2 = bot._pemain.global_position
	var gate0 := _cari_gate()
	if gate0 != null and not bot._di_base():
		var jarak0: float = bot._pemain.global_position.distance_to(gate0.global_position)
		if jarak0 > 600.0:
			bot._log("Pulih: bot terlalu jauh dari gate (%.0f unit, pos=(%.0f, %.0f)); navigasi pulih." % [jarak0, pos.x, pos.y])
			bot.bot_input_pulih.lepas_semua_wasd()
			if bot.tenaga() <= 0.0:
				await bot._tunggu(0.5)
				return false
			var sasaran_jauh := Vector2(141.0, 160.0)
			# Guna navigasi terus (bukan grid tile-by-tile) supaya pemulihan
			# jauh tidak tersekat berpuluh minit. Ulang setiap tick sehingga dekat.
			var tiba: bool = await bot.bot_nav_pulih.jalan_ke(sasaran_jauh, 8.0, 15.0, "pulih jauh")
			bot.bot_input_pulih.lepas_semua_wasd()
			await bot.get_tree().physics_frame
			return false
	bot._log("Pulih: kesan state salah (state=%s pos=(%.0f, %.0f) dalam base). Mula keluar-masuk gate." % [bot._nama_state(), pos.x, pos.y])

	# Jika state sudah angkasa (bukan base), langkau Fasa 1 (keluar); terus masuk base.
	var sudah_angkasa: bool = not bot._di_base()
	if not sudah_angkasa:
		# Fasa 1: keluar ke angkasa dulu (klik gate dari sisi bawah/base).
		var titik_base: Vector2 = Vector2(141.0, 196.0)
		if not _dalam_kotak_base(bot._pemain.global_position):
			bot._log("Pulih: posisi sudah bukan dalam kotak base; batal pemulihan ini.")
			return false
		var sampai := await _pastikan_di_julat_gate(titik_base, "pulih keluar gate")
		if not sampai:
			bot._log("Pulih: gagal capai julat gate untuk keluar (pos=(%.0f, %.0f) state=%s)." % [bot._pemain.global_position.x, bot._pemain.global_position.y, bot._nama_state()])
			return false
		var klik1 := await _klik_gate()
		await _tunggu(0.3)
		var nama1: String = bot._nama_state()
		bot._log("Pulih: selepas klik keluar klik=%s state=%s pos=(%.0f, %.0f)." % [str(klik1), nama1, bot._pemain.global_position.x, bot._pemain.global_position.y])

		# Jika sudah jadi base (kes jarang), selesai.
		if bot._di_base() and _dalam_kotak_base(bot._pemain.global_position):
			bot._log("Pulih: state sudah Base selepas klik pertama.")
			return true

	# Fasa 2: masuk semula ke base (klik gate dari sisi angkasa/atas).
	var titik_angkasa: Vector2 = Vector2(141.0, 160.0)
	var sampai2 := await _pastikan_di_julat_gate(titik_angkasa, "pulih masuk gate")
	if not sampai2:
		bot._log("Pulih: gagal capai julat gate untuk masuk (pos=(%.0f, %.0f) state=%s)." % [bot._pemain.global_position.x, bot._pemain.global_position.y, bot._nama_state()])
		return false
	var klik2 := await _klik_gate()
	await _tunggu(0.3)
	var nama2: String = bot._nama_state()
	var ok: bool = bot._di_base()
	bot._log("Pulih: selepas klik masuk klik=%s state=%s pos=(%.0f, %.0f) ok=%s." % [str(klik2), nama2, bot._pemain.global_position.x, bot._pemain.global_position.y, str(ok)])
	return ok

func reset_fasa() -> void:
	pass

func tick_respawn() -> bool:
	return await urus_respawn()

func tick_pulih() -> bool:
	return await pulih_state_base()


func bot_dalam_kapal() -> bool:
	if Time.get_ticks_msec() - _masa_keluar_kapal < 10000:
		return false
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	if bot._pemain.is_in_group("DalamKapal"):
		return true
	if bool(bot._pemain.get_meta("dalam_kapal", false)):
		return true
	for s in bot.get_tree().get_nodes_in_group("Spaceship"):
		if s is Node2D and is_instance_valid(s):
			if bot._pemain.global_position.distance_to((s as Node2D).global_position) <= 18.0:
				return true
	return false

func keluar_kapal() -> bool:
	if not bot_dalam_kapal():
		return true
	bot._log("Pulih: bot dalam kapal; keluar kapal.")
	bot._hentikan_semua_wasd()
	var nm = bot.get_tree().root.get_node_or_null("NetworkManager")
	if nm != null:
		nm.call("send", {"type": "kapal_keluar"})
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and bot_dalam_kapal():
		await bot.get_tree().process_frame
	# Bersihkan tanda tempatan supaya bot tak dianggap masih dalam kapal.
	if bot._pemain != null and is_instance_valid(bot._pemain):
		if bot._pemain.is_in_group("DalamKapal"):
			bot._pemain.remove_from_group("DalamKapal")
		if bot._pemain.has_meta("dalam_kapal"):
			bot._pemain.set_meta("dalam_kapal", false)
	_pulih_collision_pemain()
	_masa_keluar_kapal = Time.get_ticks_msec()
	var ok := not bot_dalam_kapal()
	bot._log("Pulih: keluar kapal selesai ok=%s pos=(%.0f, %.0f)." % [str(ok), bot._pemain.global_position.x, bot._pemain.global_position.y])
	return true
