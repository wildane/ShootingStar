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
	var gate: Node2D = null
	var gs = bot.get("bot_gate_storage")
	if gs != null and is_instance_valid(gs) and gs.has_method("cari_gate"):
		gate = gs.call("cari_gate")
	if gate == null:
		gate = bot._gate
	if gate != null:
		var area = gate.get_node_or_null("Area2D")
		if area != null and area.get_overlapping_bodies().has(bot._pemain):
			gate.set("player_in_range", true)

func _dalam_base_fizik(c: Vector2) -> bool:
	var nav = bot.get("bot_nav_storage")
	if nav != null and is_instance_valid(nav) and nav.has_method("dalam_base_fizikal"):
		return bool(nav.dalam_base_fizikal(c))
	if bot.has_method("_di_base"):
		return bool(bot._di_base())
	return false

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

func _tunggu(saat: float) -> void:
	await bot.get_tree().create_timer(saat).timeout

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
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		bot._log("Pulih: gate/pemain tiada; batal.")
		return false
	var gs = bot.get("bot_gate_storage")
	if gs == null or not is_instance_valid(gs) or not gs.has_method("pergi_dan_guna_gate"):
		bot._log("Pulih: resolver gate tiada; batal.")
		return false
	var pos: Vector2 = bot._pemain.global_position
	bot._log("Pulih: mula keluar-masuk gate (state=%s pos=(%.0f, %.0f))." % [bot._nama_state(), pos.x, pos.y])
	# Jika sudah di dalam base fizikal, keluar dahulu kemudian masuk semula.
	if _dalam_base_fizik(pos):
		var keluar_ok: bool = await gs.call("pergi_dan_guna_gate", true)
		await _tunggu(0.3)
		var nama1: String = bot._nama_state()
		bot._log("Pulih: selepas keluar keluar=%s state=%s pos=(%.0f, %.0f)." % [
			str(keluar_ok), nama1, bot._pemain.global_position.x, bot._pemain.global_position.y])
	var masuk_ok: bool = await gs.call("pergi_dan_guna_gate", false)
	await _tunggu(0.3)
	var nama2: String = bot._nama_state()
	var ok: bool = bool(masuk_ok) and _dalam_base_fizik(bot._pemain.global_position)
	bot._log("Pulih: selepas masuk masuk=%s state=%s pos=(%.0f, %.0f) ok=%s." % [
		str(masuk_ok), nama2, bot._pemain.global_position.x, bot._pemain.global_position.y, str(ok)])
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
